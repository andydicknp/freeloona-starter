import AVFoundation
import Vision

/// 📷 Sight: the front camera + Apple's Vision face detection.
/// `face` is where the closest face is, from -1 (left/top) to 1 (right/bottom), or nil when nobody is in view.
/// Thread safety: the camera state is only touched on `queue`, and `face` only on the main thread,
/// which is why it's safe to mark the class `@unchecked Sendable`.
final class Sight: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    @Published var face: CGPoint?

    private let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "companion.sight")
    private var configured = false
    private var frame = 0

    /// Asks for camera permission (once) and starts watching.
    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else { return }
        queue.async { [self] in
            if !configured { configure(); configured = true }
            if !session.isRunning { session.startRunning() }
        }
    }

    func stop() {
        queue.async { [self] in session.stopRunning() }
    }

    private func configure() {
        session.beginConfiguration()
        session.sessionPreset = .vga640x480
        if let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
           let input = try? AVCaptureDeviceInput(device: camera),
           session.canAddInput(input) {
            session.addInput(input)
        }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: queue)
        if session.canAddOutput(output) { session.addOutput(output) }
        session.commitConfiguration()
    }

    /// Called for every camera frame (on our background queue).
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        frame += 1
        guard frame % 3 == 0,                                   // ~10 checks per second is plenty
              let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let request = VNDetectFaceRectanglesRequest()
        // Front camera, phone held upright: the image is rotated and mirrored like a selfie.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .leftMirrored)
        try? handler.perform([request])

        // Pick the biggest (closest) face. Vision boxes go from 0 to 1, with y measured from the bottom.
        let box = (request.results ?? []).max { $0.boundingBox.width < $1.boundingBox.width }?.boundingBox
        let point = box.map { CGPoint(x: ($0.midX - 0.5) * 2, y: (0.5 - $0.midY) * 2) }

        DispatchQueue.main.async { self.face = point }
    }
}
