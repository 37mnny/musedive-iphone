import Foundation
import Vision

@main struct MuseSmoke {
    static func main() throws {
        let nativeModes = [MUSE_MODE_BOOT, MUSE_MODE_IDLE, MUSE_MODE_LISTENING, MUSE_MODE_THINKING,
                           MUSE_MODE_SPEAKING, MUSE_MODE_ERROR, MUSE_MODE_OFF]
        precondition(nativeModes.map(\.rawValue) == MusePose.Mode.allCases.map(\.rawValue))
        var frames = Set<Data>()
        var modes = Set<UInt32>()
        var faces = TalkPhase.allCases.filter { $0 != .sending }.map { $0.activityFace(meter: 2) }
        var failed = TalkPhase.idle.activityFace(meter: nil)
        failed.result = false
        faces += [.working, failed, .at(1, phase: .idle, ready: false, speaking: false, level: 0)]
        for face in faces {
            let image = AgentFacePainter.still(face)
            let bytes = image.dataProvider!.data! as Data
            var live = MusePose(.working).native
            live_render(&live)
            let still = AgentFacePainter.bitmap(muse_pixel_cell_rgb565)
            precondition(still.dataProvider!.data! as Data == bytes)
            precondition(bytes.enumerated().contains { $0.offset % 4 != 3 && $0.element != 0 })
            precondition(frames.insert(bytes).inserted)
            modes.insert(MusePose(face).mode.rawValue)
            for side in [240, 60] {
                let context = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: image.colorSpace!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                context.interpolationQuality = .none
                context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
                let request = VNRecognizeTextRequest()
                request.recognitionLanguages = ["en-US", "ja-JP"]
                request.recognitionLevel = .accurate
                try VNImageRequestHandler(cgImage: context.makeImage()!).perform([request])
                precondition(request.results?.isEmpty == true, "OCR hit: \(MusePose(face).mode), \(side)")
            }
        }
        precondition(modes.count == MusePose.Mode.allCases.count)
        print("PASS MuseSmoke (\(frames.count) frames, OCR 0)")
    }
}
