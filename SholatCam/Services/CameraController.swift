import AVFoundation
import Foundation
import Observation
import UIKit

@Observable
@MainActor
final class CameraController: NSObject {
    nonisolated let session = AVCaptureSession()

    enum FlashOption: String, CaseIterable {
        case off, on, auto

        var avFlashMode: AVCaptureDevice.FlashMode {
            switch self {
            case .off: return .off
            case .on: return .on
            case .auto: return .auto
            }
        }

        var symbolName: String {
            switch self {
            case .off: return "bolt.slash.fill"
            case .on: return "bolt.fill"
            case .auto: return "bolt.badge.automatic.fill"
            }
        }
    }

    private(set) var isRunning = false
    private(set) var isSimulatorFallback = false
    private(set) var errorMessage: String?
    private(set) var position: AVCaptureDevice.Position = .back
    private(set) var zoomFactor: CGFloat = 1.0
    private(set) var hasUltraWide = false
    private(set) var focusIndicatorPoint: CGPoint?
    var flashOption: FlashOption = .off

    private nonisolated let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "id.my.naan.sholatcam.camera.queue")
    private nonisolated(unsafe) var currentDevice: AVCaptureDevice?
    private var captureContinuation: CheckedContinuation<UIImage?, Never>?
    private var sessionGeneration: Int = 0
    private var focusClearTask: Task<Void, Never>?

    func start() {
        #if targetEnvironment(simulator)
        isSimulatorFallback = true
        errorMessage = nil
        isRunning = false
        return
        #else
        sessionGeneration += 1
        let gen = sessionGeneration
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            configureAndRun(position: position, generation: gen)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    guard self.sessionGeneration == gen else { return }
                    if granted {
                        self.configureAndRun(position: self.position, generation: gen)
                    } else {
                        self.errorMessage = "Izin kamera ditolak. Aktifkan di Pengaturan iPhone."
                    }
                }
            }
        case .denied, .restricted:
            errorMessage = "Izin kamera ditolak. Aktifkan di Pengaturan iPhone."
        @unknown default:
            errorMessage = "Kamera tidak tersedia."
        }
        #endif
    }

    func stop() {
        sessionGeneration += 1
        focusClearTask?.cancel()
        resumeCapture(with: nil)

        #if !targetEnvironment(simulator)
        let capSession = session
        sessionQueue.async {
            if capSession.isRunning {
                capSession.stopRunning()
            }
        }
        isRunning = false
        #endif
    }

    func cycleFlash() {
        let all = FlashOption.allCases
        guard let idx = all.firstIndex(of: flashOption) else { return }
        flashOption = all[(idx + 1) % all.count]
    }

    func switchCamera() {
        position = position == .back ? .front : .back
        zoomFactor = 1.0
        #if !targetEnvironment(simulator)
        sessionGeneration += 1
        configureAndRun(position: position, generation: sessionGeneration)
        #endif
    }

    func setZoom(_ factor: CGFloat) {
        let clamped = max(hasUltraWide && position == .back ? 0.5 : 1.0, min(4.0, factor))
        zoomFactor = clamped
        #if !targetEnvironment(simulator)
        let ultraWideOffset: CGFloat = (hasUltraWide && position == .back) ? 2.0 : 1.0
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                let hardwareFactor = max(
                    device.minAvailableVideoZoomFactor,
                    min(clamped * ultraWideOffset, min(device.maxAvailableVideoZoomFactor, 8.0))
                )
                device.videoZoomFactor = hardwareFactor
                device.unlockForConfiguration()
            } catch {
                // ignore zoom lock error
            }
        }
        #endif
    }

    func focus(at devicePoint: CGPoint, viewPoint: CGPoint) {
        focusIndicatorPoint = viewPoint
        focusClearTask?.cancel()
        focusClearTask = Task {
            try? await Task.sleep(nanoseconds: 900_000_000)
            if !Task.isCancelled && self.focusIndicatorPoint == viewPoint {
                self.focusIndicatorPoint = nil
            }
        }

        #if !targetEnvironment(simulator)
        sessionQueue.async { [weak self] in
            guard let device = self?.currentDevice else { return }
            do {
                try device.lockForConfiguration()
                if device.isFocusPointOfInterestSupported {
                    device.focusPointOfInterest = devicePoint
                    device.focusMode = .autoFocus
                }
                if device.isExposurePointOfInterestSupported {
                    device.exposurePointOfInterest = devicePoint
                    device.exposureMode = .continuousAutoExposure
                }
                device.unlockForConfiguration()
            } catch {
                // ignore focus error
            }
        }
        #endif
    }

    func capturePhoto() async -> UIImage? {
        #if targetEnvironment(simulator)
        return renderSimulatorSamplePhoto()
        #else
        guard isRunning, captureContinuation == nil else { return nil }
        let requestedFlash = flashOption.avFlashMode
        return await withCheckedContinuation { continuation in
            self.captureContinuation = continuation
            let output = self.photoOutput
            let capSession = self.session
            self.sessionQueue.async { [weak self] in
                guard let self,
                      capSession.isRunning,
                      let conn = output.connection(with: .video),
                      conn.isActive,
                      conn.isEnabled else {
                    Task { @MainActor in
                        self?.resumeCapture(with: nil)
                    }
                    return
                }
                let settings = AVCapturePhotoSettings()
                if output.supportedFlashModes.contains(requestedFlash) {
                    settings.flashMode = requestedFlash
                } else {
                    settings.flashMode = .off
                }
                output.capturePhoto(with: settings, delegate: self)
            }
        }
        #endif
    }

    private func resumeCapture(with image: UIImage?) {
        guard let cont = captureContinuation else { return }
        captureContinuation = nil
        cont.resume(returning: image)
    }

    private func configureAndRun(position: AVCaptureDevice.Position, generation: Int) {
        let capSession = session
        let output = photoOutput
        sessionQueue.async { [weak self] in
            guard let self else { return }
            capSession.beginConfiguration()
            capSession.sessionPreset = .photo

            for input in capSession.inputs {
                capSession.removeInput(input)
            }

            let discoveryTypes: [AVCaptureDevice.DeviceType] = position == .back
                ? [.builtInTripleCamera, .builtInDualWideCamera, .builtInDualCamera, .builtInWideAngleCamera]
                : [.builtInTrueDepthCamera, .builtInWideAngleCamera]

            let discovery = AVCaptureDevice.DiscoverySession(
                deviceTypes: discoveryTypes,
                mediaType: .video,
                position: position
            )

            guard let device = discovery.devices.first ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
                  let input = try? AVCaptureDeviceInput(device: device),
                  capSession.canAddInput(input) else {
                capSession.commitConfiguration()
                Task { @MainActor in
                    guard self.sessionGeneration == generation else { return }
                    self.errorMessage = "Perangkat kamera tidak ditemukan."
                    self.isRunning = false
                }
                return
            }

            capSession.addInput(input)
            if capSession.outputs.isEmpty && capSession.canAddOutput(output) {
                capSession.addOutput(output)
            }

            let supportsUltraWide = device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera
            if supportsUltraWide {
                try? device.lockForConfiguration()
                device.videoZoomFactor = min(2.0, device.maxAvailableVideoZoomFactor)
                device.unlockForConfiguration()
            }

            self.currentDevice = device
            capSession.commitConfiguration()

            if !capSession.isRunning {
                capSession.startRunning()
            }

            Task { @MainActor in
                guard self.sessionGeneration == generation else {
                    self.sessionQueue.async {
                        if capSession.isRunning { capSession.stopRunning() }
                    }
                    return
                }
                self.hasUltraWide = supportsUltraWide
                self.errorMessage = nil
                self.isRunning = true
            }
        }
    }

    private func renderSimulatorSamplePhoto() -> UIImage {
        let size = CGSize(width: 1080, height: 1080)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { ctx in
            let colors = [
                UIColor(red: 0.08, green: 0.13, blue: 0.22, alpha: 1).cgColor,
                UIColor(red: 0.04, green: 0.06, blue: 0.11, alpha: 1).cgColor
            ] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                ctx.cgContext.drawLinearGradient(
                    grad,
                    start: .zero,
                    end: CGPoint(x: size.width, y: size.height),
                    options: []
                )
            }
            let title = "Simulator SholatCam Preview"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .bold),
                .foregroundColor: UIColor.white.withAlphaComponent(0.75)
            ]
            let s = (title as NSString).size(withAttributes: attrs)
            (title as NSString).draw(
                at: CGPoint(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2 - 80),
                withAttributes: attrs
            )
        }
    }
}

extension CameraController: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let image: UIImage?
        if error == nil, let data = photo.fileDataRepresentation() {
            image = UIImage(data: data)
        } else {
            image = nil
        }

        Task { @MainActor in
            self.resumeCapture(with: image)
        }
    }

    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
        error: Error?
    ) {
        // Safety net if didFinishProcessingPhoto was skipped on hardware error
        if error != nil {
            Task { @MainActor in
                self.resumeCapture(with: nil)
            }
        }
    }
}
