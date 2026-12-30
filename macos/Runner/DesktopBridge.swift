import AVFoundation
import Cocoa
import FlutterMacOS
import Vision

/// Native side of lib/services/desktop_bridge.dart: reads the text of a photo
/// with macOS' own OCR (Vision) opens macOS'
/// dictation and asks for the microphone of the offline one.
enum DesktopBridge {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "notelink/desktop", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "startDictation":
        // Same action as Edit > Start Dictation.
        result(NSApp.sendAction(Selector(("startDictation:")), to: nil, from: nil))
      case "askMicrophone":
        AVCaptureDevice.requestAccess(for: .audio) { granted in
          DispatchQueue.main.async { result(granted) }
        }
      case "supportFolder":
        result(FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.path)
      case "recognizeText":
        guard let args = call.arguments as? [String: Any], let path = args["path"] as? String else {
          result(FlutterError(code: "failed", message: nil, details: nil))
          return
        }
        DispatchQueue.global(qos: .userInitiated).async {
          let reply: Any
          do {
            reply = try recognizeText(path: path)
          } catch {
            reply = FlutterError(code: "failed", message: error.localizedDescription, details: nil)
          }
          DispatchQueue.main.async { result(reply) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func recognizeText(path: String) throws -> [[String: Any]] {
    guard
      let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(source, 0, nil)
    else { throw CocoaError(.fileReadCorruptFile) }

    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    let exif = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
    let orientation = CGImagePropertyOrientation(rawValue: exif) ?? .up

    let request = VNRecognizeTextRequest()
    request.recognitionLevel = .accurate
    let wanted = ["es-ES", "en-US"]
    let supported = (try? request.supportedRecognitionLanguages()) ?? []
    request.recognitionLanguages = wanted.filter(supported.contains)
    try VNImageRequestHandler(cgImage: image, orientation: orientation).perform([request])

    // Vision answers in 0...1 from the bottom-left corner of the upright photo.
    let turned = exif >= 5
    let width = Double(turned ? image.height : image.width)
    let height = Double(turned ? image.width : image.height)
    return (request.results ?? []).compactMap { observation in
      guard let text = observation.topCandidates(1).first?.string else { return nil }
      let box = observation.boundingBox
      return [
        "text": text,
        "left": Double(box.minX) * width,
        "top": (1 - Double(box.maxY)) * height,
        "right": Double(box.maxX) * width,
        "bottom": (1 - Double(box.minY)) * height,
      ]
    }
  }
}
