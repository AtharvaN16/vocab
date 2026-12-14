#!/bin/sh
# Frames raw/*.mp4 in Xcode's iPhone 18 Pro chrome (bezel, screen mask, island) into video/*.mp4.
set -e
cd "$(dirname "$0")"
T=$(mktemp -d)
C=/Library/Developer/DeviceKit/Chrome/phone11.devicechrome/Contents/Resources
P="/Library/Developer/CoreSimulator/Profiles/DeviceTypes/iPhone 18 Pro.simdevicetype/Contents/Resources"
cat > $T/pdf.swift <<'SWIFT'
import AppKit
let a = CommandLine.arguments
let doc = CGPDFDocument(URL(fileURLWithPath: a[1]) as CFURL)!, page = doc.page(at: 1)!, s = CGFloat(Double(a[2])!)
let box = page.getBoxRect(.mediaBox)
let ctx = CGContext(data: nil, width: Int(box.width * s), height: Int(box.height * s), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.scaleBy(x: s, y: s); ctx.translateBy(x: -box.minX, y: -box.minY); ctx.drawPDFPage(page)
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
SWIFT
cat > $T/pill.swift <<'SWIFT'
import AppKit
let ctx = CGContext(data: nil, width: 378, height: 111, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.setFillColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
ctx.addPath(CGPath(roundedRect: CGRect(x: 0, y: 0, width: 378, height: 111), cornerWidth: 55.5, cornerHeight: 55.5, transform: nil)); ctx.fillPath()
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
SWIFT
swiftc $T/pdf.swift -o $T/pdf && swiftc $T/pill.swift -o $T/pill
$T/pdf "$C/PhoneComposite.pdf" 3 $T/bezel.png
$T/pdf "$P/4E5532ED-1470-47D1-BDF4-7AA90C26957A.pdf" 1 $T/mask.png
$T/pill $T/pill.png
mkdir -p video
for f in raw/*.mp4; do
  g=$(basename $f .mp4)
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 $f)
  ffmpeg -v error -y -loop 1 -i $T/bezel.png -i $f -loop 1 -i $T/mask.png -loop 1 -i $T/pill.png -filter_complex \
    "[1:v]fps=60,format=rgba[v];[2:v]alphaextract[m];[v][m]alphamerge[vm];[0:v][vm]overlay=51:51:shortest=1[a];[a][3:v]overlay=465:84:shortest=1[b];color=c=0x1c1c1c:s=1308x2724:r=60[bg];[bg][b]overlay=0:0:shortest=1,scale=720:-2,format=yuv420p" \
    -t $d -c:v libx264 -crf 24 -preset medium -movflags +faststart -an video/$g.mp4
  echo "$g framed"
done
rm -rf $T
