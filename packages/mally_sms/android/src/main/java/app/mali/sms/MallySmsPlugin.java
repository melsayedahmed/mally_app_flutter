package app.mali.sms;

import android.Manifest;
import android.app.Activity;
import android.content.Context;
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
        try {
            PackageInfo info = context.getPackageManager().getPackageInfo(context.getPackageName(), PackageManager.GET_PERMISSIONS);
            if (info.requestedPermissions == null) return false;
            for (String p : info.requestedPermissions) if (Manifest.permission.READ_SMS.equals(p)) return true;
        } catch (PackageManager.NameNotFoundException ignored) {
        }
        return false;
    }

    private boolean granted() {
        return supported() && context.checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED;
    }

    /** «NBE», «Banque Misr», «VF-Cash» → «nbe», «banquemisr», «vfcash». */
    private static String fold(String s) {
        return s == null ? "" : s.toLowerCase(Locale.ROOT).replaceAll("[^\\p{L}\\p{N}]", "");
    }

    private List<Map<String, Object>> inbox(long since, List<String> senders, int limit) {
        List<String> wanted = new ArrayList<>();
        for (String s : senders) {
            String f = fold(s);
            if (!f.isEmpty()) wanted.add(f);
        }
        List<Map<String, Object>> out = new ArrayList<>();
        if (wanted.isEmpty() || !granted()) return out;
        Uri uri = Telephony.Sms.Inbox.CONTENT_URI;
        String[] columns = {Telephony.Sms._ID, Telephony.Sms.ADDRESS, Telephony.Sms.BODY, Telephony.Sms.DATE};
        try (Cursor c = context.getContentResolver().query(uri, columns, Telephony.Sms.DATE + " > ?", new String[]{Long.toString(since)}, Telephony.Sms.DATE + " ASC")) {
            if (c == null) return out;
            while (c.moveToNext() && out.size() < limit) {
                String address = c.getString(1);
                String folded = fold(address);
                boolean known = false;
                for (String w : wanted) {
                    if (folded.equals(w) || (w.length() >= 3 && folded.contains(w))) {
                        known = true;
                        break;
                    }
                }
                if (!known) continue; // Never read further: the message is not a bank's.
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
                } else if (granted()) {
                    result.success(true);
                } else if (activity == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
                    result.success(false);
                } else if (pending != null) {
                    result.error("busy", "A permission request is already open", null);
                } else {
                    pending = result;
                    activity.requestPermissions(new String[]{Manifest.permission.READ_SMS}, REQUEST);
                }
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
        boolean ok = grantResults.length > 0 && grantResults[0] == PackageManager.PERMISSION_GRANTED;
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
