import Foundation
import AVFoundation
import AppKit

class PhotoCaptureDelegate: NSObject, AVCapturePhotoCaptureDelegate {
    let outputPath: String
    let semaphore: DispatchSemaphore

    init(outputPath: String, semaphore: DispatchSemaphore) {
        self.outputPath = outputPath
        self.semaphore = semaphore
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        defer { semaphore.signal() }
        if let error = error {
            print("ERROR: \(error.localizedDescription)")
            return
        }
        guard let data = photo.fileDataRepresentation() else {
            print("ERROR: Failed to get image data")
            return
        }
        do {
            try data.write(to: URL(fileURLWithPath: outputPath))
            print("SUCCESS: \(outputPath)")
        } catch {
            print("ERROR: \(error.localizedDescription)")
        }
    }
}

func capturePhoto(outputPath: String) {
    let session = AVCaptureSession()
    session.sessionPreset = .photo

    guard let device = AVCaptureDevice.default(for: .video) else {
        print("ERROR: No camera device found")
        exit(1)
    }

    do {
        let input = try AVCaptureDeviceInput(device: device)
        if session.canAddInput(input) {
            session.addInput(input)
        } else {
            print("ERROR: Cannot add camera input")
            exit(1)
        }
    } catch {
        print("ERROR: \(error.localizedDescription)")
        exit(1)
    }

    let photoOutput = AVCapturePhotoOutput()
    if session.canAddOutput(photoOutput) {
        session.addOutput(photoOutput)
    } else {
        print("ERROR: Cannot add photo output")
        exit(1)
    }

    session.startRunning()

    // Allow camera auto-exposure and white-balance to stabilize
    Thread.sleep(forTimeInterval: 0.8)

    let semaphore = DispatchSemaphore(value: 0)
    let delegate = PhotoCaptureDelegate(outputPath: outputPath, semaphore: semaphore)

    let settings = AVCapturePhotoSettings()
    photoOutput.capturePhoto(with: settings, delegate: delegate)

    _ = semaphore.wait(timeout: .now() + 5.0)
    session.stopRunning()
}

let args = CommandLine.arguments
let output = args.count > 1 ? args[1] : (FileManager.default.homeDirectoryForCurrentUser.path + "/Desktop/Photo.jpg")
capturePhoto(outputPath: output)
