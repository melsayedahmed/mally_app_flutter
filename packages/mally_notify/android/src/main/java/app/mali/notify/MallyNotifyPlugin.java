package app.mali.notify;

import android.app.Activity;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.graphics.Color;
import android.os.Build;

import androidx.annotation.NonNull;

import java.util.HashMap;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * Mally's notices on the phone, the way a messaging app shows them: a
 * high-importance channel (heads-up banner, sound, lock screen), the app's
 * monochrome mark, the full text when expanded, and a tap that opens the app
 * on that notice. Works from the background isolate too (no activity needed).
 */
public class MallyNotifyPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware, PluginRegistry.NewIntentListener {
    private static final String CHANNEL_ID = "mally_alerts";
    private static final String EXTRA_URL = "app.mali.notify.url";
    private static final String EXTRA_ID = "app.mali.notify.id";
    private static final String GROUP = "app.mali.notify.group";

    private MethodChannel channel;
    private Context context;
    private Activity activity;
    private ActivityPluginBinding binding;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        context = b.getApplicationContext();
        channel = new MethodChannel(b.getBinaryMessenger(), "app.mali/notify");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {
        channel.setMethodCallHandler(null);
        channel = null;
    }

    private NotificationManager manager() {
        return (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
    }

    private void ensureChannel(String name, String description) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return;
        NotificationChannel c = new NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_HIGH);
        c.setDescription(description);
        c.enableVibration(true);
        c.enableLights(true);
        c.setLightColor(Color.parseColor("#7C3AED"));
        c.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
        c.setShowBadge(true);
        manager().createNotificationChannel(c); // Creating again only updates the name and description.
    }

    private int smallIcon() {
        int id = context.getResources().getIdentifier("ic_stat_mally", "drawable", context.getPackageName());
        return id != 0 ? id : context.getApplicationInfo().icon;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "show": {
                int id = call.argument("id");
                String title = call.argument("title");
                String body = call.argument("body");
                String url = call.argument("url");
                String channelName = call.argument("channelName");
                String channelDescription = call.argument("channelDescription");
                ensureChannel(channelName, channelDescription);

                Intent open = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
                if (open == null) {
                    result.success(false);
                    return;
                }
                open.setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                open.putExtra(EXTRA_ID, id);
                if (url != null) open.putExtra(EXTRA_URL, url);
                PendingIntent tap = PendingIntent.getActivity(context, id, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);

                Notification.Builder n = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ? new Notification.Builder(context, CHANNEL_ID) : new Notification.Builder(context);
                n.setSmallIcon(smallIcon())
                        .setColor(Color.parseColor("#7C3AED"))
                        .setContentTitle(title)
                        .setContentText(body)
                        .setStyle(new Notification.BigTextStyle().bigText(body))
                        .setContentIntent(tap)
                        .setAutoCancel(true)
                        .setWhen(System.currentTimeMillis())
                        .setShowWhen(true)
                        .setGroup(GROUP)
                        .setVisibility(Notification.VISIBILITY_PRIVATE)
                        .setCategory(Notification.CATEGORY_MESSAGE);
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                    n.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL);
                }
                try {
                    manager().notify(id, n.build());
                    result.success(true);
                } catch (SecurityException e) {
                    result.success(false); // Notifications not allowed on this phone.
                }
                break;
            }
            case "cancelAll":
                manager().cancelAll();
                result.success(null);
                break;
            case "enabled":
                result.success(manager().areNotificationsEnabled());
                break;
            case "takeLaunch":
                result.success(activity == null ? null : take(activity.getIntent()));
                break;
            default:
                result.notImplemented();
        }
    }

    /** The notice a tap opened (once): its id and link. */
    private Map<String, Object> take(Intent intent) {
        if (intent == null || !intent.hasExtra(EXTRA_ID)) return null;
        Map<String, Object> m = new HashMap<>();
        m.put("id", intent.getIntExtra(EXTRA_ID, 0));
        m.put("url", intent.getStringExtra(EXTRA_URL));
        intent.removeExtra(EXTRA_ID);
        intent.removeExtra(EXTRA_URL);
        return m;
    }

    @Override
    public boolean onNewIntent(@NonNull Intent intent) {
        Map<String, Object> opened = take(intent);
        if (opened == null || channel == null) return false;
        channel.invokeMethod("opened", opened);
        return true;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding b) {
        binding = b;
        activity = b.getActivity();
        b.addOnNewIntentListener(this);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        onDetachedFromActivity();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding b) {
        onAttachedToActivity(b);
    }

    @Override
    public void onDetachedFromActivity() {
        if (binding != null) binding.removeOnNewIntentListener(this);
        binding = null;
        activity = null;
    }
}
