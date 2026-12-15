package app.mali.widgets;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;

import androidx.annotation.NonNull;

import java.util.Map;

import org.json.JSONObject;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * The home-screen widgets (Android's own AppWidget, no library). The app sends what to show (`update`), whether
 * amounts are hidden (`setHidden`, the app lock), and clears it on sign-out (`clear`); a tap on a widget opens the
 * app with mally-widget://… , read once at start (`launchAction`) or sent while it runs (`action`). Works from the
 * background notification isolate too (no activity needed to update).
 */
public class MallyWidgetsPlugin implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, PluginRegistry.NewIntentListener {
    private MethodChannel channel;
    private Context context;
    private ActivityPluginBinding binding;
    private String launch;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        context = b.getApplicationContext();
        channel = new MethodChannel(b.getBinaryMessenger(), "app.mali/widgets");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {
        channel.setMethodCallHandler(null);
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding b) {
        binding = b;
        b.addOnNewIntentListener(this);
        Activity a = b.getActivity();
        launch = actionOf(a.getIntent());
        if (launch != null) a.setIntent(new Intent(a.getIntent()).setData(null));
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding b) {
        binding = b;
        b.addOnNewIntentListener(this);
    }

    @Override
    public void onDetachedFromActivity() {
        if (binding != null) binding.removeOnNewIntentListener(this);
        binding = null;
    }

    @Override
    public boolean onNewIntent(@NonNull Intent intent) {
        String action = actionOf(intent);
        if (action == null) return false;
        channel.invokeMethod("action", action);
        return true;
    }

    private static String actionOf(Intent intent) {
        if (intent == null) return null;
        Uri data = intent.getData();
        if (data == null || !Store.SCHEME.equals(data.getScheme())) return null;
        String s = data.toString();
        return s.substring((Store.SCHEME + "://").length());
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "update": {
                String kind = call.argument("kind");
                Map<String, Object> data = call.argument("data");
                if (!"spend".equals(kind) && !"uncle".equals(kind)) {
                    result.error("bad_kind", "spend or uncle", null);
                    return;
                }
                Store.prefs(context).edit().putString(kind, new JSONObject(data).toString()).apply();
                Store.refreshAll(context);
                result.success(null);
                return;
            }
            case "setHidden": {
                Boolean hidden = call.argument("hidden");
                Store.prefs(context).edit().putBoolean("hidden", Boolean.TRUE.equals(hidden)).apply();
                Store.refreshAll(context);
                result.success(null);
                return;
            }
            case "clear":
                Store.prefs(context).edit().clear().apply();
                Store.refreshAll(context);
                result.success(null);
                return;
            case "placed":
                result.success(Store.placed(context));
                return;
            case "launchAction": {
                String a = launch;
                launch = null;
                result.success(a);
                return;
            }
            default:
                result.notImplemented();
        }
    }
}
