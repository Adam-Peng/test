@preconcurrency import AVFoundation
import Foundation

enum CameraAccessState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted
    case unavailable
}

final class CameraSessionController: NSObject, @unchecked Sendable {
    var onAccessStateChange: (@MainActor @Sendable (CameraAccessState) -> Void)?
    var onVideoFrame: (@Sendable (CMSampleBuffer) -> Void)?
    var onSessionEvent: (@MainActor @Sendable (String, [String: String]) -> Void)?

    var previewSession: AVCaptureSession { session }

    var accessState: CameraAccessState {
        stateLock.withLock { _accessState }
    }

    var currentPosition: AVCaptureDevice.Position {
        stateLock.withLock { _currentPosition }
    }

    private let sessionQueue = DispatchQueue(label: "com.bo.angela.camera.session")
    private let stateLock = NSLock()
    private let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var inFlightPhotoDelegate: PhotoCaptureDelegate?
    private var _accessState: CameraAccessState = .notDetermined
    private var _currentPosition: AVCaptureDevice.Position = .back

    override init() {
        super.init()
        session.sessionPreset = .photo
        videoOutput.setSampleBufferDelegate(self, queue: sessionQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
    }

    func requestAccessAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            emitSessionEvent("access_authorized", details: [:])
            setAccessState(.authorized)
            sessionQueue.async { [weak self] in
                self?.configureAndStart()
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                guard let self else { return }
                if granted {
                    self.emitSessionEvent("access_authorized", details: [:])
                    self.setAccessState(.authorized)
                    self.sessionQueue.async { [weak self] in
                        self?.configureAndStart()
                    }
                } else {
                    self.emitSessionEvent("access_denied", details: [:])
                    self.setAccessState(.denied)
                }
            }
        case .denied:
            emitSessionEvent("access_denied", details: [:])
            setAccessState(.denied)
        case .restricted:
            emitSessionEvent("access_restricted", details: [:])
            setAccessState(.restricted)
        @unknown default:
            emitSessionEvent("access_unavailable", details: [:])
            setAccessState(.unavailable)
        }
    }

    func switchCamera() {
        let nextPosition: AVCaptureDevice.Position = stateLock.withLock {
            let next: AVCaptureDevice.Position = (_currentPosition == .back) ? .front : .back
            _currentPosition = next
            return next
        }

        sessionQueue.async { [weak self] in
            self?.reconfigureInput(position: nextPosition)
        }
        emitSessionEvent("switch_camera_requested", details: [
            "nextPosition": String(describing: nextPosition)
        ])
    }

    func capturePhoto(completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void) {
        sessionQueue.async { [weak self] in
            guard let self else {
                return
            }

            guard self.inFlightPhotoDelegate == nil else {
                self.emitSessionEvent("capture_rejected", details: ["reason": "inFlightPhotoDelegate"])
                return
            }

            let useHEVC = self.photoOutput.availablePhotoCodecTypes.contains(.hevc)
            let settings: AVCapturePhotoSettings
            let fileExtension: String

            if useHEVC {
                settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.hevc])
                fileExtension = "heic"
            } else {
                settings = AVCapturePhotoSettings()
                fileExtension = "jpg"
            }

            self.emitSessionEvent("capture_started", details: ["fileExtension": fileExtension])
            let delegate = PhotoCaptureDelegate(
                controller: self,
                fileExtension: fileExtension,
                completion: completion
            )
            self.inFlightPhotoDelegate = delegate
            self.photoOutput.capturePhoto(with: settings, delegate: delegate)
        }
    }

    private func configureAndStart() {
        guard accessState == .authorized else {
            return
        }

        sessionQueue.assertIsCurrent()
        emitSessionEvent("configure_started", details: [
            "currentPosition": String(describing: currentPosition)
        ])

        Self.performConfiguration(
            beginConfiguration: { self.session.beginConfiguration() },
            commitConfiguration: { self.session.commitConfiguration() },
            isRunning: session.isRunning,
            startRunning: { self.session.startRunning() }
        ) {
            self.session.sessionPreset = .photo

            if !self.session.outputs.contains(where: { $0 === self.photoOutput }), self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }

            if !self.session.outputs.contains(where: { $0 === self.videoOutput }), self.session.canAddOutput(self.videoOutput) {
                self.session.addOutput(self.videoOutput)
            }

            self.configureInput(position: self.currentPosition)
        }

        let configuredAccessState = accessState
        if configuredAccessState == .unavailable {
            emitSessionEvent("configure_failed", details: [
                "state": String(describing: configuredAccessState),
                "currentPosition": String(describing: currentPosition)
            ])
            return
        }

        emitSessionEvent("configure_completed", details: [
            "state": session.isRunning ? "running" : "configured",
            "isRunning": String(session.isRunning),
            "currentPosition": String(describing: currentPosition)
        ])
    }

    private func reconfigureInput(position: AVCaptureDevice.Position) {
        sessionQueue.assertIsCurrent()

        session.beginConfiguration()
        defer { session.commitConfiguration() }

        configureInput(position: position)
    }

    private func configureInput(position: AVCaptureDevice.Position) {
        session.inputs.compactMap { $0 as? AVCaptureDeviceInput }.forEach { session.removeInput($0) }

        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)

        guard let device,
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input) else {
            setAccessState(.unavailable)
            return
        }

        session.addInput(input)

        stateLock.withLock {
            _currentPosition = device.position
        }
    }

    private func setAccessState(_ newState: CameraAccessState) {
        let shouldNotify = stateLock.withLock { () -> Bool in
            guard _accessState != newState else {
                return false
            }

            _accessState = newState
            return true
        }

        guard shouldNotify else {
            return
        }

        let callback = onAccessStateChange
        Task { @MainActor in
            callback?(newState)
        }
    }

    fileprivate func clearInFlightPhotoDelegate() {
        sessionQueue.async { [weak self] in
            self?.inFlightPhotoDelegate = nil
        }
    }

    fileprivate func emitSessionEvent(_ name: String, details: [String: String]) {
        let callback = onSessionEvent
        guard let callback else {
            return
        }

        Task { @MainActor in
            callback(name, details)
        }
    }

    static func performConfiguration(
        beginConfiguration: () -> Void,
        commitConfiguration: () -> Void,
        isRunning: Bool,
        startRunning: () -> Void,
        configure: () -> Void
    ) {
        beginConfiguration()
        configure()
        commitConfiguration()

        if !isRunning {
            startRunning()
        }
    }
}

extension CameraSessionController: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        onVideoFrame?(sampleBuffer)
    }
}

private final class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    private weak var controller: CameraSessionController?
    private let fileExtension: String
    private let completion: @Sendable (Result<CapturedPhoto, Error>) -> Void

    init(
        controller: CameraSessionController,
        fileExtension: String,
        completion: @escaping @Sendable (Result<CapturedPhoto, Error>) -> Void
    ) {
        self.controller = controller
        self.fileExtension = fileExtension
        self.completion = completion
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        defer {
            controller?.clearInFlightPhotoDelegate()
        }

        if let error {
            completion(.failure(error))
            return
        }

        guard let data = photo.fileDataRepresentation() else {
            completion(.failure(PhotoCaptureError.missingPhotoData))
            return
        }

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension(fileExtension)

        do {
            try data.write(to: url, options: [.atomic])
            controller?.emitSessionEvent("capture_completed", details: [
                "photoURL": url.path,
                "fileExtension": fileExtension
            ])
            completion(.success(CapturedPhoto(fileURL: url, createdAt: Date())))
        } catch {
            controller?.emitSessionEvent("capture_failed", details: [
                "error": error.localizedDescription,
                "fileExtension": fileExtension
            ])
            completion(.failure(error))
        }
    }
}

private enum PhotoCaptureError: Error {
    case missingPhotoData
}

private extension NSLock {
    func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock()
        defer { unlock() }
        return try body()
    }
}

private extension DispatchQueue {
    func assertIsCurrent() {
        dispatchPrecondition(condition: .onQueue(self))
    }
}
