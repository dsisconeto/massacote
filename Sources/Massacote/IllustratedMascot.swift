import AppKit
import ImageIO
import SwiftUI

@MainActor
final class IllustratedMascot {
    private struct Mouth {
        let x: CGFloat
        let y: CGFloat
        let width: CGFloat
        let height: CGFloat

        init(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat,
             sourceWidth: CGFloat = 1254, sourceHeight: CGFloat = 1254) {
            let side = max(sourceWidth, sourceHeight)
            self.x = (x + (side - sourceWidth) / 2) / side
            self.y = (y + (side - sourceHeight) / 2) / side
            self.width = width / side
            self.height = height / side
        }
    }

    private static var cached: [Mascot: IllustratedMascot] = [:]
    private static let levels = 8
    private let frames: [CGImage]
    private let robot: Mascot?

    static func artwork(for mascot: Mascot) -> IllustratedMascot? {
        if let current = cached[mascot] { return current }
        guard let url = Bundle.main.url(forResource: mascot.rawValue, withExtension: "png", subdirectory: "Mascots"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let artwork = IllustratedMascot(image: image, mascot: mascot)
        cached[mascot] = artwork
        return artwork
    }

    private init(image: CGImage, mascot: Mascot) {
        let mouth: Mouth? = switch mascot {
        case .vesper: Mouth(614, 321, 69, 22)
        case .brasa: Mouth(634, 325, 93, 70)
        case .vento: Mouth(509, 344, 89, 73)
        case .lira: Mouth(631, 426, 68, 34)
        case .sol: Mouth(629, 514, 62, 29)
        case .brisa: Mouth(570, 464, 58, 39)
        case .caio: Mouth(520, 346, 95, 17, sourceWidth: 1054, sourceHeight: 1492)
        case .luna: Mouth(545, 406, 52, 25, sourceWidth: 1054, sourceHeight: 1492)
        case .faia: Mouth(550, 378, 29, 17, sourceWidth: 1112, sourceHeight: 1414)
        case .pipo: Mouth(591, 542, 62, 27, sourceWidth: 1199, sourceHeight: 1312)
        default: nil
        }
        robot = mascot == .nucleo || mascot == .iris ? mascot : nil
        frames = mouth.flatMap { Self.makeFrames(image, mouth: $0) } ?? [image]
    }

    func view(openness: Double) -> some View {
        let index = Int((openness * Double(frames.count - 1)).rounded())
        return Image(decorative: frames[index], scale: 2)
            .resizable()
            .scaledToFit()
            .overlay {
                if let robot {
                    GeometryReader { geometry in
                        let width = geometry.size.width
                        let position = robot == .iris ? CGPoint(x: 0.526, y: 0.351) : CGPoint(x: 0.553, y: 0.265)
                        Capsule()
                            .fill(Color(red: 1, green: 0.2 + 0.42 * openness, blue: 0.18))
                            .frame(width: width * (0.029 + 0.024 * openness),
                                   height: width * (0.004 + 0.018 * openness))
                            .shadow(color: .red.opacity(openness), radius: 3)
                            .position(x: width * position.x, y: geometry.size.height * position.y)
                    }
                }
            }
    }

    private static func makeFrames(_ image: CGImage, mouth: Mouth) -> [CGImage]? {
        let side = 384
        let rowBytes = side * 4
        let format = CGImageAlphaInfo.premultipliedLast
        guard let color = CGColorSpace(name: CGColorSpace.sRGB),
              let canvas = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8,
                                     bytesPerRow: rowBytes, space: color, bitmapInfo: format.rawValue),
              let data = canvas.data else { return nil }
        canvas.interpolationQuality = .high
        let scale = CGFloat(side) / CGFloat(max(image.width, image.height))
        let width = CGFloat(image.width) * scale
        let height = CGFloat(image.height) * scale
        canvas.draw(image, in: CGRect(x: (CGFloat(side) - width) / 2, y: (CGFloat(side) - height) / 2,
                                     width: width, height: height))
        let original = Array(UnsafeBufferPointer(start: data.assumingMemoryBound(to: UInt8.self),
                                                 count: side * rowBytes))
        let x = mouth.x * CGFloat(side)
        let y = mouth.y * CGFloat(side)
        let halfWidth = mouth.width * CGFloat(side) * 0.5
        let halfHeight = mouth.height * CGFloat(side) * 0.5
        let xRadius = halfWidth + 8
        let yRadius = halfHeight + 11
        return (0...levels).compactMap { level in
            var pixels = original
            let open = CGFloat(level) / CGFloat(levels)
            let openRadius = max(halfHeight, min(7, halfHeight * 1.85))
            for column in Int(x - xRadius)...Int(x + xRadius) {
                let feather = min(1, max(0, (xRadius - abs(CGFloat(column) - x)) / 8))
                let target = halfHeight + (1 + (openRadius - 1) * open - halfHeight) * feather
                for row in Int(y - yRadius)...Int(y + yRadius) {
                    let distance = abs(CGFloat(row) - y)
                    guard distance < yRadius else { continue }
                    let sourceDistance = distance < target
                        ? distance * halfHeight / target
                        : halfHeight + (distance - target) * (yRadius - halfHeight) / (yRadius - target)
                    let sourceY = y + (CGFloat(row) < y ? -sourceDistance : sourceDistance)
                    let top = Int(sourceY)
                    let weight = sourceY - CGFloat(top)
                    let first = top * rowBytes + column * 4
                    let output = row * rowBytes + column * 4
                    for channel in 0..<4 {
                        pixels[output + channel] = UInt8(
                            CGFloat(original[first + channel]) * (1 - weight)
                                + CGFloat(original[first + rowBytes + channel]) * weight
                        )
                    }
                }
            }
            guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
            return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                           bytesPerRow: rowBytes, space: color, bitmapInfo: CGBitmapInfo(rawValue: format.rawValue),
                           provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        }
    }
}
