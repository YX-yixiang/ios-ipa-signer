import AppKit
import Foundation

let size = 1024
let outputDirectory = "IPASigner/Assets.xcassets/AppIcon.appiconset"
let outputURL = URL(fileURLWithPath: outputDirectory).appendingPathComponent("AppIcon.png")
try FileManager.default.createDirectory(atPath: outputDirectory, withIntermediateDirectories: true)

let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: size,
    pixelsHigh: size,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
let context = NSGraphicsContext(bitmapImageRep: bitmap)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = context
context.imageInterpolation = .high

let bounds = NSRect(x: 0, y: 0, width: size, height: size)
let background = NSGradient(colors: [
    NSColor(calibratedRed: 0.02, green: 0.10, blue: 0.58, alpha: 1),
    NSColor(calibratedRed: 0.02, green: 0.38, blue: 0.98, alpha: 1),
    NSColor(calibratedRed: 0.02, green: 0.72, blue: 0.98, alpha: 1)
])!
background.draw(in: bounds, angle: 35)

// Subtle flowing light bands.
let band = NSBezierPath()
band.move(to: NSPoint(x: -80, y: 210))
band.curve(to: NSPoint(x: 1110, y: 600), controlPoint1: NSPoint(x: 280, y: 520), controlPoint2: NSPoint(x: 720, y: 300))
band.line(to: NSPoint(x: 1110, y: 700))
band.curve(to: NSPoint(x: -80, y: 310), controlPoint1: NSPoint(x: 720, y: 420), controlPoint2: NSPoint(x: 280, y: 650))
band.close()
NSColor.white.withAlphaComponent(0.10).setFill()
band.fill()

// Document sheet.
let paper = NSBezierPath(roundedRect: NSRect(x: 230, y: 145, width: 565, height: 735), xRadius: 82, yRadius: 82)
NSColor(calibratedWhite: 1, alpha: 0.98).setFill()
paper.fill()

// Folded upper-right corner.
let fold = NSBezierPath()
fold.move(to: NSPoint(x: 630, y: 880))
fold.line(to: NSPoint(x: 795, y: 715))
fold.line(to: NSPoint(x: 690, y: 715))
fold.curve(to: NSPoint(x: 630, y: 780), controlPoint1: NSPoint(x: 690, y: 715), controlPoint2: NSPoint(x: 630, y: 740))
fold.close()
NSColor(calibratedRed: 0.82, green: 0.89, blue: 1, alpha: 1).setFill()
fold.fill()

// Check mark.
let check = NSBezierPath()
check.move(to: NSPoint(x: 335, y: 500))
check.line(to: NSPoint(x: 470, y: 365))
check.line(to: NSPoint(x: 700, y: 610))
check.lineWidth = 68
check.lineCapStyle = .round
check.lineJoinStyle = .round
NSColor(calibratedRed: 0.02, green: 0.20, blue: 0.78, alpha: 1).setStroke()
check.stroke()

// Pen nib accent.
let nib = NSBezierPath()
nib.move(to: NSPoint(x: 610, y: 240))
nib.line(to: NSPoint(x: 760, y: 390))
nib.line(to: NSPoint(x: 705, y: 445))
nib.line(to: NSPoint(x: 555, y: 295))
nib.close()
NSColor(calibratedRed: 0.02, green: 0.28, blue: 0.84, alpha: 1).setFill()
nib.fill()
let nibLine = NSBezierPath()
nibLine.move(to: NSPoint(x: 585, y: 270))
nibLine.line(to: NSPoint(x: 730, y: 415))
nibLine.lineWidth = 9
NSColor.white.withAlphaComponent(0.9).setStroke()
nibLine.stroke()
let nibDot = NSBezierPath(ovalIn: NSRect(x: 640, y: 335, width: 24, height: 24))
NSColor.white.setFill()
nibDot.fill()

NSGraphicsContext.restoreGraphicsState()
let png = bitmap.representation(using: .png, properties: [:])!
try png.write(to: outputURL)
print("Generated \(outputURL.path)")
