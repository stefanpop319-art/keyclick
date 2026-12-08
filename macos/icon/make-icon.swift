// Build-time tool: draws the KeyClick app icon into an .iconset folder.
// Usage: make-icon <out.iconset>. Run by macos/build.sh, never shipped in the app.
import AppKit

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

func roundedRect(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func fillGradient(_ ctx: CGContext, _ path: CGPath, top: CGColor, bottom: CGColor, rect: CGRect) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    ctx.restoreGState()
}

// 1px-style top inner highlight: a stroke clipped to the upper part of the shape.
func topHighlight(_ ctx: CGContext, _ path: CGPath, rect: CGRect, width: CGFloat, color: CGColor) {
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    ctx.clip(to: CGRect(x: rect.minX, y: rect.maxY - rect.height * 0.18, width: rect.width, height: rect.height * 0.18))
    ctx.addPath(path)
    ctx.setStrokeColor(color)
    ctx.setLineWidth(width * 2)
    ctx.strokePath()
    ctx.restoreGState()
}

// Draws on a 1024 x 1024 canvas (origin bottom-left), scaled to the pixel size.
// DESIGN.md: Sky Blue aluminium tile, lighter keycap, ink-blue serif K, one small sky-blue LED.
func drawIcon(_ ctx: CGContext) {
    let ink: UInt32 = 0x1C3450  // DESIGN.md hairline/shadow ink, used for edges and the legend

    // Body: anodised tile on the macOS icon grid (824pt square, 100pt margin), soft vertical sheen.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let bodyPath = roundedRect(body, 186)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: rgb(0x000000, 0.30))
    ctx.addPath(bodyPath)
    ctx.setFillColor(rgb(0xB9CADA))
    ctx.fillPath()
    ctx.restoreGState()
    fillGradient(ctx, bodyPath, top: rgb(0xDCE6EF), bottom: rgb(0xB9CADA), rect: body)
    topHighlight(ctx, bodyPath, rect: body, width: 4, color: rgb(0xFFFFFF, 0.75))
    ctx.addPath(bodyPath)
    ctx.setStrokeColor(rgb(ink, 0.14))
    ctx.setLineWidth(4)
    ctx.strokePath()

    // Keycap skirt, lighter than the tile, sitting a little low like a key in a plate.
    let skirt = CGRect(x: 232, y: 178, width: 560, height: 540)
    let skirtPath = roundedRect(skirt, 92)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 22, color: rgb(ink, 0.35))
    ctx.addPath(skirtPath)
    ctx.setFillColor(rgb(0xE6ECF2))
    ctx.fillPath()
    ctx.restoreGState()
    fillGradient(ctx, skirtPath, top: rgb(0xF1F5F9), bottom: rgb(0xCBD7E3), rect: skirt)
    ctx.addPath(skirtPath)
    ctx.setStrokeColor(rgb(ink, 0.14))
    ctx.setLineWidth(4)
    ctx.strokePath()

    // Top face (the dish), offset up: reads as the cap's top in slight perspective.
    let face = CGRect(x: 290, y: 262, width: 444, height: 420)
    let facePath = roundedRect(face, 64)
    fillGradient(ctx, facePath, top: rgb(0xFBFCFE), bottom: rgb(0xE3EAF1), rect: face)
    topHighlight(ctx, facePath, rect: face, width: 4, color: rgb(0xFFFFFF, 0.95))
    ctx.addPath(facePath)
    ctx.setStrokeColor(rgb(ink, 0.12))
    ctx.setLineWidth(3)
    ctx.strokePath()

    // Legend: a serif K (New York) in ink blue.
    let base = NSFont.systemFont(ofSize: 300, weight: .semibold)
    let serif = base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor: $0, size: 300) } ?? base
    let attrs: [NSAttributedString.Key: Any] = [
        .font: serif,
        .foregroundColor: NSColor(srgbRed: 0x1C / 255, green: 0x34 / 255, blue: 0x50 / 255, alpha: 1),
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: "K", attributes: attrs))
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.textPosition = CGPoint(x: face.midX - bounds.midX, y: face.midY - bounds.midY - 4)
    CTLineDraw(line, ctx)

    // The one sky-blue LED, set in a small recessed bezel, top-right of the tile.
    let led = CGPoint(x: 784, y: 794)
    ctx.addEllipse(in: CGRect(x: led.x - 30, y: led.y - 30, width: 60, height: 60))
    ctx.setFillColor(rgb(0xA9BCCE))
    ctx.fillPath()
    ctx.addEllipse(in: CGRect(x: led.x - 30, y: led.y - 30, width: 60, height: 60))
    ctx.setStrokeColor(rgb(ink, 0.18))
    ctx.setLineWidth(3)
    ctx.strokePath()
    ctx.addEllipse(in: CGRect(x: led.x - 19, y: led.y - 19, width: 38, height: 38))
    ctx.setFillColor(rgb(0x2F7FC6))
    ctx.fillPath()
    ctx.addEllipse(in: CGRect(x: led.x - 10, y: led.y + 2, width: 14, height: 11))
    ctx.setFillColor(rgb(0xFFFFFF, 0.45))
    ctx.fillPath()
}

func writePNG(pixels: Int, to url: URL) throws {
    guard let ctx = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { throw NSError(domain: "make-icon", code: 1) }
    ctx.scaleBy(x: CGFloat(pixels) / 1024, y: CGFloat(pixels) / 1024)
    drawIcon(ctx)
    guard let image = ctx.makeImage(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw NSError(domain: "make-icon", code: 2) }
    try data.write(to: url)
}

let args = CommandLine.arguments
guard args.count == 2 else {
    FileHandle.standardError.write("usage: make-icon <out.iconset>\n".data(using: .utf8)!)
    exit(2)
}
let out = URL(fileURLWithPath: args[1])
do {
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    for points in [16, 32, 128, 256, 512] {
        try writePNG(pixels: points, to: out.appendingPathComponent("icon_\(points)x\(points).png"))
        try writePNG(pixels: points * 2, to: out.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
    }
} catch {
    FileHandle.standardError.write("make-icon failed: \(error)\n".data(using: .utf8)!)
    exit(1)
}
