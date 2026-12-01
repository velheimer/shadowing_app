import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Run from the repository root: swift Scripts/generate_icon.swift
let size = 1024
let context = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8,
    bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!

func roundedRectangle(_ rect: CGRect, radius: CGFloat) {
    context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    context.fillPath()
}

context.setFillColor(CGColor(red: 0.96, green: 0.955, blue: 0.93, alpha: 1))
context.fill(CGRect(x: 0, y: 0, width: size, height: size))
context.setFillColor(CGColor(red: 0.129, green: 0.4, blue: 0.341, alpha: 1))
roundedRectangle(CGRect(x: 112, y: 112, width: 800, height: 800), radius: 260)

context.setFillColor(CGColor(red: 0.91, green: 0.95, blue: 0.9, alpha: 1))
for (x, height) in [(284.0, 170.0), (404.0, 350.0), (524.0, 470.0), (644.0, 270.0)] {
    roundedRectangle(CGRect(x: x, y: (1024 - height) / 2, width: 76, height: height), radius: 38)
}
context.setFillColor(CGColor(red: 0.94, green: 0.65, blue: 0.43, alpha: 1))
context.fillEllipse(in: CGRect(x: 663, y: 739, width: 68, height: 68))

let output = URL(fileURLWithPath: "Shadowing/Assets.xcassets/AppIcon.appiconset/AppIcon.png")
let destination = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("Couldn't write app icon") }
print("Created \(output.lastPathComponent)")
