import Flutter
import Foundation
import LocalAuthentication

/// The app lock's prompt on the iPhone — the same contract as the Android plugin: Face ID or Touch ID with the
/// passcode as the fallback (deviceOwnerAuthentication). Nothing is stored: the answer is only whether the phone's
/// owner unlocked. Face ID needs NSFaceIDUsageDescription in the app's Info.plist.
public class MallyLockPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "app.mali/lock", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(MallyLockPlugin(), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "available":
      var error: NSError?
      result(LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error))
    case "authenticate":
      let args = call.arguments as? [String: Any] ?? [:]
      let reason = (args["subtitle"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Mally"
      let context = LAContext()
      context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
        DispatchQueue.main.async { result(ok) }
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
