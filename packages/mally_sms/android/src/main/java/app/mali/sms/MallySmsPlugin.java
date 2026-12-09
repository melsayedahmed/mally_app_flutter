package app.mali.sms;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.database.Cursor;
import android.net.Uri;
import android.os.Build;
import android.provider.Telephony;

import androidx.annotation.NonNull;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * Bank messages on the phone («قراءة رسائل البنك»). Only the direct-download build declares READ_SMS; the Google Play
 * build has no SMS permission at all, and {@code supported} says so. Messages are read on the phone, newest last, and
 * only those whose sender matches one of the given bank / wallet sender names: every other message stays where it
 * is and never reaches the app. Nothing is written, sent or kept here.
 */
public class MallySmsPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler, ActivityAware, PluginRegistry.RequestPermissionsResultListener {
    private static final int REQUEST = 4721;

    private MethodChannel channel;
    private Context context;
    private Activity activity;
    private ActivityPluginBinding binding;
    private MethodChannel.Result pending;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        context = b.getApplicationContext();
        channel = new MethodChannel(b.getBinaryMessenger(), "app.mali/sms");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {
        channel.setMethodCallHandler(null);
        channel = null;
    }

    /** This build declares READ_SMS (the direct-download build). */
    private boolean supported() {
        return declares(Manifest.permission.READ_SMS);
    }

    private boolean declares(String permission) {
        try {
            PackageInfo info = context.getPackageManager().getPackageInfo(context.getPackageName(), PackageManager.GET_PERMISSIONS);
            if (info.requestedPermissions == null) return false;
            for (String p : info.requestedPermissions) if (permission.equals(p)) return true;
        } catch (PackageManager.NameNotFoundException ignored) {
        }
        return false;
    }

    /** A message arriving can be noticed at once (RECEIVE_SMS declared and allowed). */
    private boolean listening() {
        return declares(Manifest.permission.RECEIVE_SMS) && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
                && context.checkSelfPermission(Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED;
    }

    /** The sender is one of [wanted] (folded): the same name, or containing a name of three letters or more. */
    static boolean known(String address, String[] wanted) {
        String folded = fold(address);
        if (folded.isEmpty()) return false;
        for (String s : wanted) {
            String w = fold(s);
            if (w.isEmpty()) continue;
            if (folded.equals(w) || (w.length() >= 3 && folded.contains(w))) return true;
        }
        return false;
    }

    private boolean granted() {
        return supported() && context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED;
    }

    /** «NBE», «Banque Misr», «VF-Cash» → «nbe», «banquemisr», «vfcash». */
    static String fold(String s) {
        return s == null ? "" : s.toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]", "");
    }

    private List<Map<String, Object>> inbox(long since, List<String> senders, int limit) {
        String[] wanted = senders.toArray(new String[0]);
        List<Map<String, Object>> out = new ArrayList<>();
        if (wanted.length == 0 || !granted()) return out;
        Uri uri = Telephony.Sms.Inbox.CONTENT_URI;
        String[] columns = {Telephony.Sms._ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE};
        try (Cursor c = context.getContentResolver().query(uri, columns, Telephony.Sms.DATE + " > ?", new String[]{Long.toString(since)}, Telephony.Sms.DATE + " ASC")) {
            if (c == null) return out;
            while (c.moveToNext() && out.size() < limit) {
                String address = c.getString(1);
                if (!known(address, wanted)) continue; // Never read further: the message is not a bank's.
                Map<String, Object> m = new HashMap<>();
                m.put("id", c.getLong(0));
                m.put("sender", address);
                m.put("body", c.getString(2));
                m.put("date", c.getLong(3));
                out.add(m);
            }
        }
        return out;
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "supported":
                result.success(supported());
                break;
            case "granted":
                result.success(granted());
                break;
            case "request": {
                if (!supported()) {
                    result.success(false);
                } else if (granted() && (listening() || !declares(Manifest.permission.RECEIVE_SMS))) {
                    result.success(true);
                } else if (activity == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                    result.success(false);
                } else if (pending != null) {
                    result.error("busy", "A permission request is already open", null);
                } else {
                    pending = result;
                    // Reading, and noticing a message the moment it arrives (one prompt: the same SMS group).
                    activity.requestPermissions(declares(Manifest.permission.RECEIVE_SMS)
                            ? new String[]{Manifest.permission.READ_SMS, Manifest.permission.RECEIVE_SMS}
                            : new String[]{Manifest.permission.READ_SMS}, REQUEST);
                }
                break;
            }
            case "listening":
                result.success(listening());
                break;
            case "configure": {
                // What the receiver needs while the app is closed: on or off, the senders, the notice's words.
                List<String> senders = call.argument("senders");
                SharedPreferences.Editor e = context.getSharedPreferences(BankSmsReceiver.PREFS, Context.MODE_PRIVATE).edit();
                e.putBoolean("enabled", Boolean.TRUE.equals(call.argument("enabled")));
                e.putString("senders", senders == null ? "" : String.join("\n", senders));
                for (String k : new String[]{"title", "body", "channel", "channelDescription"}) {
                    String v = call.argument(k);
                    if (v != null) e.putString(k, v);
                }
                e.apply();
                result.success(null);
                break;
            }
            case "inbox": {
                Number since = call.argument("since");
                List<String> senders = call.argument("senders");
                Number limit = call.argument("limit");
                try {
                    result.success(inbox(since == null ? 0L : since.longValue(), senders == null ? new ArrayList<>() : senders, limit == null ? 200 : limit.intValue()));
                } catch (SecurityException e) {
                    result.success(new ArrayList<>()); // The permission was taken back in the phone's settings.
                }
                break;
            }
            default:
                result.notImplemented();
        }
    }

    @Override
    public boolean onRequestPermissionsResult(int requestCode, @NonNull String[] permissions, @NonNull int[] grantResults) {
        if (requestCode != REQUEST || pending == null) return false;
        boolean ok = grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED; // READ_SMS first
        pending.success(ok);
        pending = null;
        return true;
    }

    private void attach(ActivityPluginBinding b) {
        binding = b;
        activity = b.getActivity();
        b.addRequestPermissionsResultListener(this);
    }

    private void detach() {
        if (binding != null) binding.removeRequestPermissionsResultListener(this);
        binding = null;
        activity = null;
        if (pending != null) {
            pending.success(false);
            pending = null;
        }
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding b) {
        attach(b);
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        detach();
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding b) {
        attach(b);
    }

    @Override
    public void onDetachedFromActivity() {
        detach();
    }
}
