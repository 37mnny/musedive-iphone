import Foundation
import CoreGraphics

extension MusePose {
    var native: muse_pose_t {
        muse_pose_t(mode: muse_mode_t(rawValue: mode.rawValue), t: Float(time), mode_t: Float(modeTime),
                    level: Float(level), happy: Float(happy), working: working ? 1 : 0)
    }

    var lamp: CGColor { mode == .off ? CGColor(gray: 0.46, alpha: 1) : accent }

    var accent: CGColor {
        let rgb = working ? muse_pixel_working_accent() : muse_pixel_accent(native.mode)
        return CGColor(srgbRed: CGFloat(rgb >> 16 & 255) / 255, green: CGFloat(rgb >> 8 & 255) / 255,
                       blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}

enum AgentFacePainter {
    enum Palette {
        static let night = CGColor(gray: 0, alpha: 1)
        static let listening = MusePose(TalkPhase.listening.activityFace(meter: nil)).accent
    }

    private static let lock = NSLock()
    private static var cache = [String: CGImage]()

    static func still(_ face: AgentFace) -> CGImage {
        var pose = MusePose(face, happy: face.result == true ? 1 : 0)
        let key = "\(pose.mode)-\(pose.working)-\(pose.happy)"
        lock.lock()
        defer { lock.unlock() }
        if let image = cache[key] { return image }
        pose.level = pose.mode == .speaking ? 0.7 : 0.5
        // Let the SDK's palette blend settle before freezing a portrait.
        for index in (0...60).reversed() {
            var frame = pose.native
            frame.t -= Float(index) * 0.04
            frame.mode_t -= Float(index) * 0.04
            muse_pixel_render(&frame)
        }
        let image = bitmap(muse_pixel_cell_rgb565)
        cache[key] = image
        return image
    }

    static func bitmap(_ cell: (Int32, Int32) -> UInt16) -> CGImage {
        var bytes = [UInt8](repeating: 255, count: 64 * 64 * 4)
        for y in 0..<64 {
            for x in 0..<64 {
                let c = Int(cell(Int32(x), Int32(y)))
                let i = (y * 64 + x) * 4
                bytes[i] = UInt8((c >> 11) * 255 / 31)
                bytes[i+1] = UInt8((c >> 5 & 63) * 255 / 63)
                bytes[i+2] = UInt8((c & 31) * 255 / 31)
            }
        }
        return CGImage(width: 64, height: 64, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 256,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: CGDataProvider(data: Data(bytes) as CFData)!, decode: nil,
                       shouldInterpolate: false, intent: .defaultIntent)!
    }
}
