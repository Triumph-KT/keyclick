import AppKit

// Draws KeyClick's icon (a keycap with sound waves) into the .iconset folder given as argument.
guard CommandLine.arguments.count == 2 else {
  fatalError("usage: make-icon.swift <folder.iconset>")
}
let folder = URL(fileURLWithPath: CommandLine.arguments[1])

/// Draws on a 1024-point canvas, scaled to `pixels`.
func draw(pixels: Int) -> Data? {
  guard
    let image = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0),
    let context = NSGraphicsContext(bitmapImageRep: image)
  else { return nil }
  NSGraphicsContext.current = context
  context.cgContext.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)

  let background = NSBezierPath(
    roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
  NSGradient(
    starting: NSColor(red: 0.36, green: 0.30, blue: 0.85, alpha: 1),
    ending: NSColor(red: 0.55, green: 0.45, blue: 0.98, alpha: 1))?.draw(in: background, angle: 90)

  NSColor(white: 0.82, alpha: 1).setFill()
  NSBezierPath(
    roundedRect: NSRect(x: 220, y: 270, width: 420, height: 420), xRadius: 80, yRadius: 80
  ).fill()
  NSColor.white.setFill()
  NSBezierPath(
    roundedRect: NSRect(x: 250, y: 330, width: 360, height: 340), xRadius: 60, yRadius: 60
  ).fill()

  NSColor.white.setStroke()
  for radius in [90.0, 170.0] {
    let wave = NSBezierPath()
    wave.appendArc(
      withCenter: NSPoint(x: 650, y: 480), radius: radius, startAngle: -45, endAngle: 45)
    wave.lineWidth = 42
    wave.lineCapStyle = .round
    wave.stroke()
  }
  context.flushGraphics()
  return image.representation(using: .png, properties: [:])
}

for side in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let suffix = scale == 1 ? "" : "@2x"
    guard let data = draw(pixels: side * scale) else { fatalError("could not draw the icon") }
    try data.write(to: folder.appendingPathComponent("icon_\(side)x\(side)\(suffix).png"))
  }
}
