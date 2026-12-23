import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "com.cuan.app/share",
                                         binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { [weak controller] call, result in
        guard call.method == "shareFile" else { result(FlutterMethodNotImplemented); return }
        guard let host = controller, host.presentedViewController == nil,
              let args = call.arguments as? [String: Any], let path = args["path"] as? String,
              let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
        else { result(FlutterError(code: "SHARE_FAILED", message: nil, details: nil)); return }
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard file.deletingLastPathComponent().path == cache.appendingPathComponent("backups").resolvingSymlinksInPath().path,
              file.pathExtension == "json", FileManager.default.fileExists(atPath: file.path)
        else { result(FlutterError(code: "INVALID_FILE", message: nil, details: nil)); return }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = host.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: host.view.bounds.midX,
            y: host.view.bounds.midY, width: 1, height: 1)
        sheet.completionWithItemsHandler = { _, _, _, _ in try? FileManager.default.removeItem(at: file) }
        host.present(sheet, animated: true) { result(nil) }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
