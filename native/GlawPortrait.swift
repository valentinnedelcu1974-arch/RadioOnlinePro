import StoreKit
import CryptoKit
import AudioToolbox
import CoreHaptics
import AVFoundation
import Flutter
import UIKit
import Vision
import CoreImage
import CoreVideo

// Local-only Vision processing. Results and face landmarks are never uploaded or persisted.
final class GlawPortraitPlugin: NSObject, FlutterPlugin {
  private let premiumIDs: Set<String> = ["com.radioonlinepro.player.glow43.pro.monthly", "com.radioonlinepro.player.glow43.pro.annual"]
  private var transactionTask: Task<Void, Never>?
  private var engine: CHHapticEngine?
  private var pulsePlayer: CHHapticPatternPlayer?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "glaw/portrait", binaryMessenger: registrar.messenger())
    let plugin = GlawPortraitPlugin()
    registrar.addMethodCallDelegate(plugin, channel: channel)
    plugin.transactionTask = Task { [weak plugin] in
      for await update in StoreKit.Transaction.updates {
        guard let plugin = plugin else { return }
        if case .verified(let transaction) = update, plugin.premiumIDs.contains(transaction.productID) {
          await transaction.finish()
        }
      }
    }
  }
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    // Offline owner license unlocks only local editor features; no remote privileges.
    if call.method == "premiumOwnerUnlock" {
      guard let credentials = call.arguments as? [String], credentials.count == 2,
            credentials[0] == "glaw-owner", credentials[1].utf8.count == 64 else { result(false); return }
      let input = Data((credentials[0] + ":" + credentials[1]).utf8)
      let actual = SHA256.hash(data: input).map { String(format: "%02x", $0) }.joined()
      let expected = "d1564d23a7c5bed37b982fbe87785e41f50693c6e673ec309264dde08af233d3"
      let difference = zip(actual.utf8, expected.utf8).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) }
      result(difference == 0)
      return
    }
    if ["premiumProducts", "premiumStatus", "premiumBuy", "premiumRestore"].contains(call.method) {
      Task { @MainActor in
        do {
          if call.method == "premiumProducts" {
            let products = try await Product.products(for: premiumIDs)
            result(products.map { ["id": $0.id, "price": $0.displayPrice] })
            return
          }
          if call.method == "premiumRestore" { try await AppStore.sync() }
          if call.method == "premiumBuy" {
            guard let id = call.arguments as? String, premiumIDs.contains(id),
              let product = try await Product.products(for: [id]).first else {
              result(FlutterError(code: "PRODUCT", message: "Product unavailable", details: nil)); return
            }
            switch try await product.purchase() {
            case .success(let verification):
              guard case .verified(let transaction) = verification,
                    premiumIDs.contains(transaction.productID) else {
                result(FlutterError(code: "VERIFY", message: "Unable to verify purchase", details: nil)); return
              }
              await transaction.finish()
            case .pending, .userCancelled: break
            @unknown default: break
            }
          }
          var active = false
          for await verification in StoreKit.Transaction.currentEntitlements {
            if case .verified(let transaction) = verification,
               premiumIDs.contains(transaction.productID), transaction.revocationDate == nil,
               !transaction.isUpgraded { active = true }
          }
          result(active)
        } catch {
          result(FlutterError(code: "STOREKIT", message: "Store temporarily unavailable", details: nil))
        }
      }
      return
    }
    if call.method == "cameraClick" {
      AudioServicesPlaySystemSound(1108)
      result(nil)
      return
    }
    if call.method == "stopSearchPulse" {
      try? pulsePlayer?.stop(atTime: CHHapticTimeImmediate)
      result(nil)
      return
    }
    if call.method == "searchPulse", let args = call.arguments as? [String: Any], let level = args["level"] as? Int {
      do {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
          result(FlutterError(code: "HAPTICS", message: "Vibrațiile nu sunt disponibile.", details: nil)); return
        }
        if engine == nil {
          try AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
          let device = try CHHapticEngine()
          device.playsHapticsOnly = true
          device.isAutoShutdownEnabled = true
          engine = device
        }
        guard let device = engine else { return }
        try device.start()
        // Use the documented amplitude limit; longer presets change rhythm, not motor power.
        try? pulsePlayer?.stop(atTime: CHHapticTimeImmediate)
        let intensity = max(0, min(1, Float(level) / 100))
        let duration = min(0.9, 0.035 + Double(max(0, level)) * 0.00025)
        let rhythm = args["rhythm"] as? String ?? "Continuu"
        let beats: [Double]
        switch rhythm {
        case "Șoc dublu": beats = [0, 0.38]
        case "Rafală": beats = [0, 0.2, 0.4, 0.6, 0.8]
        case "Bătăi de inimă": beats = [0, 0.22, 0.7]
        case "Șoc triplu": beats = [0, 0.18, 0.42]
        case "Alternant": beats = [0, 0.12, 0.43, 0.55, 0.85]
        case "Accelerat": beats = [0, 0.36, 0.62, 0.8, 0.9]
        case "Staccato": beats = [0, 0.25, 0.5, 0.75]
        case "Undă": beats = [0, 0.25, 0.5, 0.75]
        case "Impuls asimetric": beats = [0, 0.14, 0.62]
        case "Pro Max": beats = [0, 0.32, 0.68]
        default: beats = []
        }
        let custom = ["Undă", "Impuls asimetric", "Pro Max"].contains(rhythm)
        let span = custom ? max(duration, 0.72) : duration
        var events = [CHHapticEvent]()
        if beats.isEmpty {
          events.append(CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.9)
          ], relativeTime: 0, duration: duration))
        }
        for (index, beat) in beats.enumerated() {
          let start = beat * span
          let waveGain: Float = rhythm == "Undă" ? [0.65, 0.85, 1, 0.75][index] : 1
          events.append(CHHapticEvent(eventType: .hapticTransient, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity * waveGain),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 1)
          ], relativeTime: start))
          let hold = custom ? (rhythm == "Impuls asimetric" && index == 0 ? 0.20 : 0.12) : min(0.16, span * 0.14)
          events.append(CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity * waveGain),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.85)
          ], relativeTime: start, duration: min(hold, 0.95 - start)))
        }
        let pattern = try CHHapticPattern(events: events, parameters: [])
        pulsePlayer = try device.makePlayer(with: pattern)
        try pulsePlayer?.start(atTime: CHHapticTimeImmediate)
        result(nil)
      } catch {
        engine = nil
        result(FlutterError(code: "HAPTICS", message: error.localizedDescription, details: nil))
      }
      return
    }
    if call.method == "locatePeople" {
      guard let args = call.arguments as? [String: Any],
            let pixels = args["gray"] as? FlutterStandardTypedData,
            let width = args["width"] as? Int, let height = args["height"] as? Int,
            width > 0, height > 0, width <= 384, height <= 384,
            pixels.data.count == width * height else {
        result(FlutterError(code: "FRAME", message: "Invalid tracking frame", details: nil)); return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        do {
          guard let provider = CGDataProvider(data: pixels.data as CFData),
                let image = CGImage(width: width, height: height, bitsPerComponent: 8,
                  bitsPerPixel: 8, bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.none.rawValue),
                  provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
          else { throw NSError(domain: "GlawTracking", code: 1) }
          let detection = VNDetectHumanRectanglesRequest()
          detection.upperBodyOnly = false
          try VNImageRequestHandler(cgImage: image, orientation: width > height ? .right : .up).perform([detection])
          let boxes = (detection.results ?? []).filter { $0.confidence >= 0.55 }.map { item -> [Double] in
            let b = item.boundingBox
            return [Double(b.midX), Double(1-b.midY), Double(b.width * b.height)]
          }
          DispatchQueue.main.async { result(boxes) }
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "TRACKING", message: "Person detection failed", details: nil)) }
        }
      }
      return
    }
    guard call.method == "analyze", let args = call.arguments as? [String: Any],
          let path = args["path"] as? String else { result(FlutterMethodNotImplemented); return }
    DispatchQueue.global(qos: .userInitiated).async {
      autoreleasepool {
        do {
          guard let input = UIImage(contentsOfFile: path) else { throw NSError(domain: "Photo", code: 1) }
          let scale = min(1, 1200 / max(input.size.width, input.size.height))
          let size = CGSize(width: max(1, input.size.width * scale), height: max(1, input.size.height * scale))
          let format = UIGraphicsImageRendererFormat(); format.scale = 1
          let upright = UIGraphicsImageRenderer(size: size, format: format).image { _ in input.draw(in: CGRect(origin: .zero, size: size)) }
          guard let cg = upright.cgImage, let png = upright.pngData() else { throw NSError(domain: "Photo", code: 2) }
          let request = VNDetectFaceLandmarksRequest()
          try VNImageRequestHandler(cgImage: cg, orientation: .up).perform([request])
          var faces = [[String: Any]]()
          for face in request.results ?? [] {
            let b = face.boundingBox
            func points(_ region: VNFaceLandmarkRegion2D?) -> [[Double]] {
              guard let r = region else { return [] }
              return (0..<r.pointCount).map { i in
                let p = r.normalizedPoints[i]
                return [Double(b.minX + CGFloat(p.x) * b.width), Double(1 - b.minY - CGFloat(p.y) * b.height)]
              }
            }
            faces.append(["box": [Double(b.minX),Double(1-b.maxY),Double(b.width),Double(b.height)],
              "lips": points(face.landmarks?.outerLips), "inner": points(face.landmarks?.innerLips),
              "leftEye": points(face.landmarks?.leftEye), "rightEye": points(face.landmarks?.rightEye),
              "leftBrow": points(face.landmarks?.leftEyebrow), "rightBrow": points(face.landmarks?.rightEyebrow)])
          }
          var output: [String: Any] = ["photo": FlutterStandardTypedData(bytes: png), "faces": faces]
          if #available(iOS 15.0, *) {
            do {
              let segmentation = VNGeneratePersonSegmentationRequest()
              segmentation.qualityLevel = .accurate
              segmentation.outputPixelFormat = kCVPixelFormatType_OneComponent8
              try VNImageRequestHandler(cgImage: cg, orientation: .up).perform([segmentation])
              if let buffer = segmentation.results?.first?.pixelBuffer {
                CVPixelBufferLockBaseAddress(buffer, .readOnly)
                let base = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self)
                let stride = CVPixelBufferGetBytesPerRow(buffer)
                let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
                var total: Double = 0
                if let base = base {
                  for y in 0..<height { for x in 0..<width { total += Double(base[y*stride+x]) } }
                }
                CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
                guard total / Double(max(1,width*height)) > 1 else { throw NSError(domain: "NoPerson", code: 3) }
                let source = CIImage(cgImage: cg)
                let small = CIImage(cvPixelBuffer: buffer)
                let mask = small.transformed(by: CGAffineTransform(scaleX: source.extent.width/small.extent.width, y: source.extent.height/small.extent.height))
                let clear = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 0)).cropped(to: source.extent)
                let cut = source.applyingFilter("CIBlendWithMask", parameters: [kCIInputBackgroundImageKey: clear, kCIInputMaskImageKey: mask])
                let context = CIContext()
                if let image = context.createCGImage(cut, from: source.extent), let bytes = UIImage(cgImage: image).pngData() {
                  output["person"] = FlutterStandardTypedData(bytes: bytes)
                }
              }
            } catch { output["segmentationError"] = true }
          }
          DispatchQueue.main.async { result(output) }
        } catch {
          DispatchQueue.main.async { result(FlutterError(code: "PHOTO_ANALYSIS", message: "Could not analyze this photo locally.", details: nil)) }
        }
      }
    }
  }
}
