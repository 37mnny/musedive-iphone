// Draws the three app icons from the shared face and checks with Vision that no text is read in them.
//   bash Scripts/fetch-muse-pixel.sh && mkdir -p build
//   xcrun clang -O2 -c Sources/App/MuseStill.c -o build/still.o
//   xcrun swiftc -import-objc-header Sources/App/MuseBridge.h Sources/Core/{AgentFace,MusePose}.swift Sources/App/AgentFacePainter.swift Scripts/make-icon.swift build/still.o -o build/make-icon
//   build/make-icon Sources/App/Assets.xcassets/AppIcon.appiconset
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Vision

@main struct MakeIcon {
    static let space = CGColorSpace(name: CGColorSpace.sRGB)!
    static func bitmap(_ size: Int, opaque: Bool = false) -> CGContext {
        let alpha: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
        return CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
                         space: space, bitmapInfo: alpha.rawValue)!
    }

    static func draw(_ variant: String) -> CGImage {
        let ctx = bitmap(1024, opaque: true)
        ctx.interpolationQuality = .none
        ctx.draw(AgentFacePainter.still(TalkPhase.idle.activityFace(meter: nil)),
                 in: CGRect(x: 0, y: 0, width: 1024, height: 1024))
        if variant == "-Tinted" {
            let bytes = ctx.data!.assumingMemoryBound(to: UInt8.self)
            for i in stride(from: 0, to: ctx.bytesPerRow * 1024, by: 4) {
                let luma = 0.2126 * Double(bytes[i]) + 0.7152 * Double(bytes[i+1]) + 0.0722 * Double(bytes[i+2])
                for j in 0...2 { bytes[i+j] = UInt8(luma.rounded()) }
            }
        }
        return ctx.makeImage()!
    }

    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1])
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var hits = 0
        for variant in ["", "-Dark", "-Tinted"] {
            let image = draw(variant)
            let file = folder.appendingPathComponent("AppIcon\(variant).png")
            let output = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)!
            CGImageDestinationAddImage(output, image, nil)
            guard CGImageDestinationFinalize(output) else { exit(1) }
            for size in [60, 120, 180] {
                let ctx = bitmap(size)
                ctx.interpolationQuality = .high
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
                let request = VNRecognizeTextRequest()
                request.recognitionLevel = .accurate
                request.recognitionLanguages = ["en-US", "ja-JP"]
                request.automaticallyDetectsLanguage = true
                request.usesLanguageCorrection = true
                try VNImageRequestHandler(cgImage: ctx.makeImage()!).perform([request])
                for result in request.results ?? [] {
                    guard let text = result.topCandidates(1).first?.string else { continue }
                    print(file.lastPathComponent, size, text)
                    let letters = text.lowercased().filter { $0.isLetter || $0.isNumber }
                    if letters.count >= 2 || ["musedive", "agentflick", "advpilot"].contains(letters) { hits += 1 }
                }
            }
        }
        print("OCR \(hits) 件")
        if hits > 0 { exit(1) }
    }
}
