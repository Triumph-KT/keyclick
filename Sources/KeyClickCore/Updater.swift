import Foundation
import Security

/// Installs a newer release over an installed app, but only one signed by the same key.
public struct Updater {
  public enum Failure: LocalizedError {
    case badResponse, noDownload, unpack, signature
    case notWritable

    public var errorDescription: String? {
      switch self {
      case .badResponse: return "The update server could not be read."
      case .noDownload: return "The latest release has no download."
      case .unpack: return "The download could not be unpacked."
      case .signature: return "The download is not signed like this app, so it was not installed."
      case .notWritable: return "Move KeyClick into the Applications folder, then try again."
      }
    }
  }

  struct Release: Decodable {
    struct Asset: Decodable {
      let name: String
      let url: URL
      enum CodingKeys: String, CodingKey {
        case name
        case url = "browser_download_url"
      }
    }

    let tag: String
    let assets: [Asset]
    enum CodingKeys: String, CodingKey {
      case tag = "tag_name"
      case assets
    }

    var version: String { tag.hasPrefix("v") ? String(tag.dropFirst()) : tag }

    func isNewer(than current: String) -> Bool {
      version.compare(current, options: .numeric) == .orderedDescending
    }
  }

  private let app: URL
  private let feed: URL

  /// - Parameters:
  ///   - app: the installed bundle to replace.
  ///   - feed: the "latest release" address of the GitHub releases API.
  public init(app: URL, feed: URL) {
    self.app = app
    self.feed = feed
  }

  /// Replaces the app when a newer release exists and returns its version, else `nil`.
  public func update() async throws -> String? {
    // The version on disk, so an already replaced app is not downloaded twice.
    let info = NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
    let current = info?["CFBundleShortVersionString"] as? String ?? "0"
    let release = try JSONDecoder().decode(Release.self, from: try await fetch(feed))
    guard release.isNewer(than: current) else { return nil }
    let name = app.deletingPathExtension().lastPathComponent + ".zip"
    guard let asset = release.assets.first(where: { $0.name == name }) else {
      throw Failure.noDownload
    }
    try install(zip: try await fetch(asset.url))
    return release.version
  }

  private func fetch(_ url: URL) async throws -> Data {
    let request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData)
    let (data, response) = try await URLSession.shared.data(for: request)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Failure.badResponse }
    return data
  }

  func install(zip: Data) throws {
    let files = FileManager.default
    guard files.isWritableFile(atPath: app.deletingLastPathComponent().path) else {
      throw Failure.notWritable
    }
    let work = try files.url(
      for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
    defer { try? files.removeItem(at: work) }
    let archive = work.appendingPathComponent("update.zip")
    try zip.write(to: archive)
    let unpack = Process()
    unpack.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
    unpack.arguments = ["-x", "-k", archive.path, work.path]
    try unpack.run()
    unpack.waitUntilExit()
    guard unpack.terminationStatus == 0 else { throw Failure.unpack }
    let fresh = work.appendingPathComponent(app.lastPathComponent)
    try verify(fresh)
    _ = try files.replaceItemAt(app, withItemAt: fresh)
  }

  /// Checks `candidate` against the installed app's designated requirement.
  func verify(_ candidate: URL) throws {
    var installed: SecStaticCode?
    var requirement: SecRequirement?
    var fresh: SecStaticCode?
    let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate)
    guard SecStaticCodeCreateWithPath(app as CFURL, [], &installed) == errSecSuccess,
      let installed,
      SecCodeCopyDesignatedRequirement(installed, [], &requirement) == errSecSuccess,
      SecStaticCodeCreateWithPath(candidate as CFURL, [], &fresh) == errSecSuccess,
      let fresh,
      SecStaticCodeCheckValidity(fresh, flags, requirement) == errSecSuccess
    else { throw Failure.signature }
  }
}
