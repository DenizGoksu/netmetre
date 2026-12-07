#!/usr/bin/env swift
// Uygulama ikonunu çizer: 3×3 optik form cevap ızgarası, üç işaretli daire ve ortadaki satırın altından geçen fosforlu kalem.
// Kullanım:  swift tools/make-icon.swift ios/App/Assets.xcassets/AppIcon.appiconset
// Açık, koyu ve renklendirilmiş (tinted) üç 1024 px PNG üretir.
import AppKit
import UniformTypeIdentifiers

struct Palette {
    var background: NSColor?   // nil: saydam (koyu ve tinted ikonlarda sistem zemini)
    var ring: NSColor
    var fill: NSColor
    var marker: NSColor
}

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let variants: [(String, Palette)] = [
    ("icon-light", Palette(background: rgb(0xF4F5F9), ring: rgb(0xC9295F), fill: rgb(0x23252B), marker: rgb(0xFFE066))),
    ("icon-dark", Palette(background: nil, ring: rgb(0xF0628F), fill: rgb(0xF2F3F7), marker: rgb(0xFFE066, 0.85))),
    ("icon-tinted", Palette(background: nil, ring: NSColor(white: 0.62, alpha: 1), fill: .white, marker: NSColor(white: 0.32, alpha: 1))),
]

func draw(_ p: Palette, size: CGFloat = 1024) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                               bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    let s = size / 1024

    if let bg = p.background {
        ctx.setFillColor(bg.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))
    }

    // Her satırda bir cevap işaretli: B, C, A. (Koordinatlar alttan yukarı.)
    let answers = [1, 2, 0]
    let pitch: CGFloat = 236 * s, outer: CGFloat = 92 * s, ringWidth: CGFloat = 26 * s, inner: CGFloat = 52 * s

    for (row, answer) in answers.enumerated() {
        let y = 512 * s + CGFloat(1 - row) * pitch
        if row == 1 {
            // Fosforlu kalem: ortadaki satırın altından hafif eğik geçen şerit.
            ctx.saveGState()
            ctx.translateBy(x: 512 * s, y: y - 18 * s)
            ctx.rotate(by: 3 * .pi / 180)
            ctx.setFillColor(p.marker.cgColor)
            let w = 3 * pitch + 40 * s
            ctx.addPath(CGPath(roundedRect: CGRect(x: -w / 2, y: -62 * s, width: w, height: 124 * s),
                               cornerWidth: 20 * s, cornerHeight: 20 * s, transform: nil))
            ctx.fillPath()
            ctx.restoreGState()
        }
        for column in 0..<3 {
            let x = 512 * s + CGFloat(column - 1) * pitch
            let r = outer - ringWidth / 2
            ctx.setStrokeColor(p.ring.cgColor)
            ctx.setLineWidth(ringWidth)
            ctx.strokeEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            if column == answer {
                ctx.setFillColor(p.fill.cgColor)
                ctx.fillEllipse(in: CGRect(x: x - inner, y: y - inner, width: inner * 2, height: inner * 2))
            }
        }
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let args = CommandLine.arguments
let out = URL(fileURLWithPath: args.count > 1 ? args[1] : ".")
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for (name, palette) in variants {
    let image = draw(palette).cgImage!
    let url = out.appendingPathComponent("\(name).png") as CFURL
    let dest = CGImageDestinationCreateWithURL(url, UTType.png.identifier as CFString, 1, nil)!
    if palette.background != nil {
        // App Store, açık ikonda saydamlık katmanı istemiyor: zemini olan ikon alfasız yazılır.
        let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    } else {
        CGImageDestinationAddImage(dest, image, nil)
    }
    guard CGImageDestinationFinalize(dest) else { fatalError("\(name).png yazılamadı") }
}
print("İkonlar yazıldı: \(out.path)")
