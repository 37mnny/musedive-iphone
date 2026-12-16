#if !LAB_PAD
import Foundation

enum SnapshotTrace {
    @TaskLocal static var record: (@MainActor @Sendable (ScreenFeed.Snapshot) -> Void)?
}

extension PhoneController {
    func captureCamera(_ session: PilotSession, params: [String: Any]) async -> [String: Any] {
        guard session.screen.isSharing else { return fail("screen sharing is not active") }
        let quality = CGFloat((params["quality"] as? NSNumber)?.doubleValue ?? 0.65)
        guard let snap = await session.screen.captureSnapshot(maxDimension: 768, quality: quality, includeImage: true, recognize: false) else {
            return fail("could not capture screen frame")
        }
        return [
            "ok": true,
            "payload": [
                "format": "jpeg-base64",
                "data_base64": snap.jpeg.base64EncodedString(),
            ],
        ]
    }

    func captureScreen(_ session: PilotSession, params: [String: Any]) async -> [String: Any] {
        guard session.screen.isSharing else { return fail("screen sharing is not active") }
        let includeImage = (params["include_image"] as? Bool) ?? true
        let upload = (params["upload"] as? Bool) ?? true
        let remotePath = "gadget-data/iphone-screen.jpg"
        let (images, sender) = AsyncStream<Data>.makeStream()
        let transfer = Task { () -> Bool in
            for await jpeg in images {
                let start = HostClock.seconds
                let success = await session.muse.uploadFile(path: remotePath, data: jpeg)
                timing.upload = HostClock.seconds - start
                return success
            }
            return false
        }
        let snapshot = await session.screen.captureSnapshot(maxDimension: 768, quality: 0.62,
                                                            includeImage: includeImage || upload) { jpeg in
            if upload { sender.yield(jpeg) }
        }
        // Closing also rejects late JPEG callbacks after a snapshot timeout.
        sender.finish()
        let uploaded = await transfer.value
        guard let snap = snapshot else { return fail("could not capture screen frame") }
        let size = screenSize(session)
        var payload: [String: Any] = [
            "width": Int(size.width.rounded()),
            "height": Int(size.height.rounded()),
            "texts": formatTexts(snap.texts, screenSize: size),
        ]
        if includeImage, !snap.jpeg.isEmpty {
            payload["format"] = "jpeg-base64"
            payload["data_base64"] = snap.jpeg.base64EncodedString()
        }
        if uploaded { payload["vm_image_path"] = remotePath }
        return ["ok": true, "payload": payload]
    }
}
#endif
