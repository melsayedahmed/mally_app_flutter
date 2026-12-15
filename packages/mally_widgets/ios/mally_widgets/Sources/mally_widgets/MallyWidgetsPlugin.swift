import Flutter
import UIKit
import WidgetKit

/// The home-screen widgets on iPhone (WidgetKit, the extension in ios/MallyWidgets). The app sends what to show
/// (`update`), whether amounts are hidden (`setHidden`, the app lock), and clears it on sign-out (`clear`); everything
/// goes through the App Group both share (`group.app.mali.mally`), then the widgets are reloaded. A tap on a widget
/// opens the app with mally-widget://… (the Runner's URL scheme), which this plugin receives as a scene delegate: read
/// once at start (`launchAction`) or sent while it runs (`action`). Same channel and data as Android.
public class MallyWidgetsPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
    public static let appGroup = "group.app.mali.mally"
    static let scheme = "mally-widget"

    private static var channel: FlutterMethodChannel?
    private static var launch: String?

    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(name: "app.mali/widgets", binaryMessenger: registrar.messenger())
        let instance = MallyWidgetsPlugin()
        registrar.addMethodCallDelegate(instance, channel: channel)
        registrar.addSceneDelegate(instance)
        Self.channel = channel
    }

    private static func action(of url: URL) -> String? {
        guard url.scheme == scheme else { return nil }
        return String(url.absoluteString.dropFirst("\(scheme)://".count))
    }

    /// A cold start from a widget: kept until the app asks (`launchAction`).
    public func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
        guard let url = connectionOptions?.urlContexts.first?.url, let action = Self.action(of: url) else { return false }
        Self.launch = action
        return true
    }

    /// A widget tapped while the app runs.
    public func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
        for context in URLContexts {
            if let action = Self.action(of: context.url) {
                Self.channel?.invokeMethod("action", arguments: action)
                return true
            }
        }
        return false
    }

    private var defaults: UserDefaults? { UserDefaults(suiteName: Self.appGroup) }

    private func reload() {
        if #available(iOS 14.0, *) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "update":
            guard let kind = args?["kind"] as? String, kind == "spend" || kind == "uncle",
                  let data = args?["data"] as? [String: Any],
                  let json = try? JSONSerialization.data(withJSONObject: data) else {
                result(FlutterError(code: "bad_kind", message: "spend or uncle", details: nil))
                return
            }
            defaults?.set(json, forKey: "mally_widgets.\(kind)")
            reload()
            result(nil)
        case "setHidden":
            defaults?.set((args?["hidden"] as? Bool) ?? false, forKey: "mally_widgets.hidden")
            reload()
            result(nil)
        case "clear":
            for key in ["spend", "uncle", "hidden"] {
                defaults?.removeObject(forKey: "mally_widgets.\(key)")
            }
            reload()
            result(nil)
        case "placed":
            if #available(iOS 14.0, *) {
                WidgetCenter.shared.getCurrentConfigurations { configs in
                    let n = (try? configs.get().count) ?? 0
                    DispatchQueue.main.async { result(n) }
                }
            } else {
                result(0)
            }
        case "launchAction":
            let a = Self.launch
            Self.launch = nil
            result(a)
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
