import AppKit

guard CommandLine.arguments.count == 3 else {
    fatalError("Usage: PrepareAppIcon input.png output.png")
}

let inputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])

guard let source = NSImage(contentsOf: inputURL) else {
    fatalError("Could not read source image")
}

let canvasSize = NSSize(width: 1024, height: 1024)
let iconSide: CGFloat = 840
let iconRect = NSRect(
    x: (canvasSize.width - iconSide) / 2,
    y: (canvasSize.height - iconSide) / 2,
    width: iconSide,
    height: iconSide
)

let result = NSImage(size: canvasSize)
result.lockFocus()
NSColor.clear.setFill()
NSRect(origin: .zero, size: canvasSize).fill()

NSGraphicsContext.current?.imageInterpolation = .high
NSGraphicsContext.saveGraphicsState()
NSBezierPath(roundedRect: iconRect, xRadius: 112, yRadius: 112).addClip()
source.draw(
    in: iconRect,
    from: NSRect(origin: .zero, size: source.size),
    operation: .sourceOver,
    fraction: 1
)
NSGraphicsContext.restoreGraphicsState()
result.unlockFocus()

guard
    let tiff = result.tiffRepresentation,
    let bitmap = NSBitmapImageRep(data: tiff),
    let png = bitmap.representation(using: .png, properties: [:])
else {
    fatalError("Could not encode PNG")
}

try png.write(to: outputURL, options: .atomic)
