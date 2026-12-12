let chosen = Tweak(runeWidth: 1.3, lift: true, depth: true, grow: 1.0, style: "white")

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    let r = ImageRenderer(content: TunedIcon(light: false, t: chosen)); r.scale = 1; r.isOpaque = true
    let cg = r.cgImage!
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/AppIcon.png"))
    let gray = CIImage(cgImage: cg).applyingFilter("CIPhotoEffectMono")
    let g = CIContext().createCGImage(gray, from: gray.extent, format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!)!
    try! NSBitmapImageRep(cgImage: g).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/AppIcon-tinted.png"))
}
print("ok")
