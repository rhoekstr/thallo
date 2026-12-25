import Accessibility
import AVFoundation
import ImageIO
import Photos
import ThalloEngine
import UIKit
import UniformTypeIdentifiers

/// How the last save went. The button glows when it worked and shakes when it did not.
struct Verdict: Equatable { let control: Control, isGood: Bool; let id = UUID() }

/// Saving. Both kinds go straight to Photos, or to a file on a Mac.
extension Studio {
    func save(_ control: Control) {
        guard let sketch, hasDrawing else { judge(control, false, "Draw something first"); return }
        guard saving == nil else { return }
        let look = look, size = layout.size, camera = camera
        saving = (control, 0)
        Task {
            defer { saving = nil }
            #if !targetEnvironment(macCatalyst)
            guard await canAdd() else { judge(control, false, "Thallo needs permission to add to Photos"); return }
            #endif
            // Photos makes its own copy, so the file is only needed until then. On a Mac, the dialog needs it for longer.
            let folder = URL.temporaryDirectory.appending(path: UUID().uuidString), file = folder.appending(path: control == .saveMovie ? "Thallo.mp4" : "Thallo.jpg")
            #if targetEnvironment(macCatalyst)
            exporter.clear()
            #else
            defer { try? FileManager.default.removeItem(at: folder) }
            #endif
            do {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                if control == .saveMovie {
                    say("Making the video")
                    try await writeMovie(sketch, looped(sketch, look, size), size, camera, to: file)
                } else {
                    let picture = try await photo(sketch, look, size, camera)
                    try await Self.write(picture.pixels, width: picture.width, to: file)
                }
                #if targetEnvironment(macCatalyst)
                exporter.offer(file, in: folder, over: view) { [self] in judge(control, true, "Saved") }
                #else
                try await Self.addToPhotos(file, isMovie: control == .saveMovie)
                judge(control, true, "Saved to Photos")
                #endif
            } catch { judge(control, false, control == .saveMovie ? "The video could not be made" : "That could not be saved") }
        }
    }

    /// A drawing too straight for edge of edges blooms instead, so it has to loop like a bloom.
    private func looped(_ sketch: Sketch, _ look: Look, _ size: CGSize) -> Look {
        guard look.style == .edges, case .copies = pictures.scene(sketch, look, growth: 0, width: size.width, height: size.height, bendsLines: false).content else { return look }
        var bloom = look
        bloom.style = .bloom
        (bloom.size, bloom.twist) = (look.size, look.twist)
        return bloom
    }

    /// Asks once. After a no, iOS never asks again, so a later press opens the page in Settings where it can be changed.
    private func canAdd() async -> Bool {
        let before = PHPhotoLibrary.authorizationStatus(for: .addOnly)
        if before == .denied, let settings = URL(string: UIApplication.openSettingsURLString) { await UIApplication.shared.open(settings) }
        return [.authorized, .limited].contains(before == .notDetermined ? await PHPhotoLibrary.requestAuthorization(for: .addOnly) : before)
    }
    @concurrent private static func addToPhotos(_ file: URL, isMovie: Bool) async throws {
        try await PHPhotoLibrary.shared().performChanges { @Sendable in PHAssetCreationRequest.forAsset().addResource(with: isMovie ? .video : .photo, fileURL: file, options: nil) }
    }

    private func judge(_ control: Control, _ isGood: Bool, _ words: String) {
        verdict = Verdict(control: control, isGood: isGood)
        UINotificationFeedbackGenerator().notificationOccurred(isGood ? .success : .error)
        say(words)
    }
    private func say(_ words: String) { AccessibilityNotification.Announcement(words).post() }

    // MARK: Making files

    /// The piece as it is now, as close as the camera is, with every round grown and nothing on top. In the all-styles view, the whole sheet.
    private func photo(_ sketch: Sketch, _ look: Look, _ size: CGSize, _ camera: Camera) async throws -> (pixels: [UInt32], width: Int) {
        guard let renderer else { throw ArtRenderer.Trouble.interrupted }
        let pixels = min(4, max(1.5, 2800 / max(size.width, size.height))), width = Int((size.width * pixels).rounded()), palette = design.palette(look), full = size.vector
        func scene(_ look: Look, bolder: Double = 1, zoom: Double = 1) -> Scene { pictures.finished(sketch, look, motion: motion, bolder: bolder, zoom: zoom, width: size.width, height: size.height, bendsLines: false) }
        guard isSeeingAll else { return (try await renderer.pixels(of: Picture(scene: scene(look, zoom: camera.zoom), sketch: sketch, ground: palette[0], size: full, pixels: pixels, camera: camera)), width) }
        let boxes = AllStyles.boxes(size)
        let fresh = design.styles.enumerated().map { i, style in var look = look; look.style = style; return (place: i, scene: scene(look, bolder: 2)) }
        return (try await renderer.pixels(of: Sheet(fresh: fresh, boxes: boxes, corner: 14, tilePixels: boxes[0].width * pixels / size.width, sketch: sketch, ground: palette[1], tileGround: palette[0], size: full, pixels: pixels)), width)
    }

    nonisolated static func image(_ pixels: [UInt32], width: Int) -> UIImage? {
        let data = pixels.withUnsafeBytes { Data($0) }, layout = CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        guard let provider = CGDataProvider(data: data as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        return CGImage(width: width, height: pixels.count / width, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space, bitmapInfo: layout, provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent).map(UIImage.init(cgImage:))
    }

    @concurrent private static func write(_ pixels: [UInt32], width: Int, to file: URL) async throws {
        guard let image = image(pixels, width: width)?.cgImage, let out = CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw ArtRenderer.Trouble.tooLarge }
        CGImageDestinationAddImage(out, image, [kCGImageDestinationLossyCompressionQuality: 0.94] as CFDictionary)
        guard CGImageDestinationFinalize(out) else { throw ArtRenderer.Trouble.interrupted }
    }

    /// The finished piece at one moment of its motion.
    private func still(_ sketch: Sketch, _ look: Look, _ size: CGSize, _ camera: Camera, _ pixels: Double, at z: Double) async throws -> [UInt32] {
        guard let renderer else { throw ArtRenderer.Trouble.interrupted }
        // the chip refuses work while the app is away, so wait, and draw a refused frame again
        for _ in 0 ..< 5 {
            while UIApplication.shared.applicationState == .background { try await Task.sleep(for: .milliseconds(200)) }
            let scene = pictures.scene(sketch, look, growth: 1e6, motion: z, zoom: camera.zoom, width: size.width, height: size.height, bendsLines: false)
            if let still = try? await renderer.pixels(of: Picture(scene: scene, sketch: sketch, ground: design.palette(look)[0], size: size.vector, pixels: pixels, camera: camera)) { return still }
            try await Task.sleep(for: .milliseconds(200))
        }
        throw ArtRenderer.Trouble.interrupted
    }

    /// Frame i of one loop. Overlapping copies swap places over a turn, so in some styles the last frames melt into the start.
    private func frame(_ i: Int, of count: Int, melting fade: Int, _ sketch: Sketch, _ look: Look, _ size: CGSize, _ camera: Camera, _ pixels: Double) async throws -> LoopFrame {
        let at = look.loopLength * Double(i) / Double(count), late = [.kaleido, .shrink, .branches].contains(look.style) ? Double(i - (count - fade)) / Double(fade) : 0
        return LoopFrame(top: try await still(sketch, look, size, camera, pixels, at: at), under: late > 0 ? try await still(sketch, look, size, camera, pixels, at: at - look.loopLength) : nil, amount: late)
    }

    /// Whole loops at 60 frames a second, as many as it takes to last eight seconds, since a video plays once in most places.
    private func writeMovie(_ sketch: Sketch, _ look: Look, _ size: CGSize, _ camera: Camera, to file: URL) async throws {
        // video needs even sides, so the picture is stretched by less than a pixel
        func even(_ v: Double) -> Int { Int((v / 2).rounded()) * 2 }
        let scale = 1920 / max(size.width, size.height), width = even(size.width * scale), height = even(size.height * scale), full = CGSize(width: Double(width) / scale, height: Double(height) / scale)
        let seconds = look.loopLength / design.timing.roundsPerSecond, count = max(60, Int((seconds * 60).rounded())), loops = max(1, Int((8 / seconds).rounded(.up)))
        let maker = try MovieMaker(width: width, height: height, file: file)
        for i in 0 ..< count * loops {
            try await maker.add(try await frame(i % count, of: count, melting: 36, sketch, look, full, camera, scale))
            saving = (.saveMovie, Double(i + 1) / Double(count * loops))
        }
        try await maker.finish()
    }
}

#if targetEnvironment(macCatalyst)
/// Asks where a file should go. A Mac does not say when the person cancels, so nothing waits for an answer.
final class Exporter: NSObject, UIDocumentPickerDelegate {
    private var folder: URL?
    private var saved: (() -> Void)?

    func offer(_ file: URL, in folder: URL, over view: UIView?, saved: @escaping () -> Void) {
        (self.folder, self.saved) = (folder, saved)
        let picker = UIDocumentPickerViewController(forExporting: [file], asCopy: true)
        picker.delegate = self
        view?.window?.rootViewController?.present(picker, animated: true)
    }
    /// Lets go of the last file.
    func clear() {
        if let folder { try? FileManager.default.removeItem(at: folder) }
        (folder, saved) = (nil, nil)
    }
    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) { saved?(); clear() }
    func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) { clear() }
}
#endif

/// A moment of a loop, and near the end the start showing through it.
private struct LoopFrame: Sendable {
    let top: [UInt32], under: [UInt32]?, amount: Double
    nonisolated var pixels: [UInt32] {
        guard let under else { return top }
        let a = UInt32((amount * 256).rounded()), b = 256 - a
        return zip(top, under).map { t, u in // two channels at a time
            ((t & 0xFF00FF) * b + (u & 0xFF00FF) * a) >> 8 & 0xFF00FF | ((t >> 8 & 0xFF) * b + (u >> 8 & 0xFF) * a) & 0xFF00
        }
    }
}

/// Puts an MP4 together, in H.264 because it plays everywhere.
private actor MovieMaker {
    private let writer: AVAssetWriter, frames: AVAssetWriterInput.PixelBufferReceiver, width, height: Int
    private var next: Int64 = 0

    init(width: Int, height: Int, file: URL) throws {
        (self.width, self.height) = (width, height)
        writer = try AVAssetWriter(outputURL: file, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: width, AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: width * height * 5, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel],
            AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
        ])
        frames = writer.inputPixelBufferReceiver(for: input, pixelBufferAttributes: .init(pixelFormatType: .init(rawValue: kCVPixelFormatType_32BGRA), size: .init(width: width, height: height)))
        try writer.start()
        writer.startSession(atSourceTime: .zero)
    }

    func add(_ frame: LoopFrame) async throws {
        guard let buffer = try frames.pixelBufferPool?.makeMutablePixelBuffer() else { throw ArtRenderer.Trouble.tooLarge }
        buffer.withUnsafeBuffer { buffer in
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            let row = CVPixelBufferGetBytesPerRow(buffer)
            guard let base = CVPixelBufferGetBaseAddress(buffer) else { return }
            frame.pixels.withUnsafeBytes { from in for y in 0 ..< height { (base + y * row).copyMemory(from: from.baseAddress! + y * width * 4, byteCount: width * 4) } }
        }
        try await frames.append(CVReadOnlyPixelBuffer(buffer), with: CMTime(value: next, timescale: 60))
        next += 1
    }

    func finish() async throws {
        frames.finish()
        writer.endSession(atSourceTime: CMTime(value: next, timescale: 60))
        await writer.finishWriting()
        guard writer.status == .completed else { throw writer.error ?? ArtRenderer.Trouble.interrupted }
    }
}
