import AppKit
for (name, symbol, size) in [("sliders", "slider.horizontal.3", 20.0), ("cards", "square.stack.fill", 19.0), ("wand", "wand.and.sparkles", 20.0), ("plus", "plus", 20.0)] {
    let c = NSImage.SymbolConfiguration(pointSize: size, weight: .heavy).applying(.init(paletteColors: [NSColor(white: 0.88, alpha: 1)]))
    let i = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)!.withSymbolConfiguration(c)!
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 108, pixelsHigh: 108, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    r.size = NSSize(width: 36, height: 36); NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    i.draw(in: NSRect(x: 18 - i.size.width / 2, y: 18 - i.size.height / 2, width: i.size.width, height: i.size.height)); NSGraphicsContext.restoreGraphicsState()
    try! r.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/g-\(name).png")); print(name, i.size)
}
