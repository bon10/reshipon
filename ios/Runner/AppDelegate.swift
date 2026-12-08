import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// UIScene ライフサイクル下で、storyboard 由来の FlutterViewController の
  /// エンジンが初期化された時点で呼ばれる。ここで生成済みプラグインと
  /// OCR 用 MethodChannel を登録する（Flutter 3.38 の正式な移行手順）。
  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let registry = engineBridge.pluginRegistry
    GeneratedPluginRegistrant.register(with: registry)

    guard let registrar = registry.registrar(forPlugin: "ReshiponOcrPlugin") else { return }
    let channel = FlutterMethodChannel(
      name: "reshipon/ocr",
      binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { (call, result) in
      guard call.method == "recognize" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let args = call.arguments as? [String: Any],
            let path = args["path"] as? String else {
        result(FlutterError(code: "bad_args", message: "path required", details: nil))
        return
      }
      AppDelegate.recognizeText(path: path, result: result)
    }
  }

  /// Apple Vision framework で画像内の文字を認識し、各観測のテキストと
  /// 正規化座標（原点=左上）を Flutter へ返す。
  static func recognizeText(path: String, result: @escaping FlutterResult) {
    guard let image = UIImage(contentsOfFile: path), let cgImage = image.cgImage else {
      DispatchQueue.main.async {
        result(FlutterError(code: "no_image", message: "cannot load image", details: path))
      }
      return
    }

    let request = VNRecognizeTextRequest { (req, err) in
      if let err = err {
        DispatchQueue.main.async {
          result(FlutterError(code: "vision_error", message: err.localizedDescription, details: nil))
        }
        return
      }
      var lines: [[String: Any]] = []
      if let observations = req.results as? [VNRecognizedTextObservation] {
        for obs in observations {
          guard let top = obs.topCandidates(1).first else { continue }
          let bb = obs.boundingBox // 正規化・原点=左下
          lines.append([
            "text": top.string,
            "x": Double(bb.origin.x),
            "y": Double(1.0 - bb.origin.y - bb.size.height), // 左上原点に変換
            "w": Double(bb.size.width),
            "h": Double(bb.size.height),
          ])
        }
      }
      DispatchQueue.main.async { result(lines) }
    }

    request.recognitionLevel = .accurate
    request.usesLanguageCorrection = true
    // iOS 16 以降は日本語を認識できる（revision3）。
    if #available(iOS 16.0, *) {
      request.revision = VNRecognizeTextRequestRevision3
      request.recognitionLanguages = ["ja-JP", "en-US"]
    } else {
      request.recognitionLanguages = ["en-US"]
    }

    DispatchQueue.global(qos: .userInitiated).async {
      let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
      do {
        try handler.perform([request])
      } catch {
        DispatchQueue.main.async {
          result(FlutterError(code: "perform_error", message: error.localizedDescription, details: nil))
        }
      }
    }
  }
}
