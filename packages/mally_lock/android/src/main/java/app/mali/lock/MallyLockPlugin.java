package app.mali.lock;

import android.app.Activity;
import android.app.KeyguardManager;
import android.content.Context;
import android.content.Intent;
import android.hardware.biometrics.BiometricManager;
import android.hardware.biometrics.BiometricPrompt;
import android.os.Build;
import android.os.CancellationSignal;

import androidx.annotation.NonNull;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.PluginRegistry;

/**
 * The app lock's prompt, with the platform's own API only (no AndroidX):
 *   Android 11+  BiometricPrompt, fingerprint / face or the screen lock (PIN, pattern, password);
 *   Android 10   BiometricPrompt with the screen lock allowed;
 *   Android 7–9  the screen lock's own confirmation (KeyguardManager), which phones show with their fingerprint.
 * Nothing is stored: the answer is only whether the phone's owner unlocked. One prompt at a time.
 */
public class MallyLockPlugin implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, PluginRegistry.ActivityResultListener {
    private static final int CONFIRM = 4712;

    private MethodChannel channel;
    private Context context;
    private Activity activity;
    private ActivityPluginBinding binding;
    private MethodChannel.Result pending;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        context = b.getApplicationContext();
        channel = new MethodChannel(b.getBinaryMessenger(), "app.mali/lock");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {
        channel.setMethodCallHandler(null);
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding b) {
        binding = b;
        activity = b.getActivity();
        b.addActivityResultListener(this);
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
        if (binding != null) binding.removeActivityResultListener(this);
        binding = null;
        activity = null;
    }

    private KeyguardManager keyguard() {
        return (KeyguardManager) context.getSystemService(Context.KEYGUARD_SERVICE);
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "available": {
                KeyguardManager km = keyguard();
                result.success(km != null && km.isDeviceSecure());
                break;
            }
            case "authenticate": {
                if (pending != null) {
                    result.error("LOCK", "busy", null);
                    return;
                }
                if (activity == null) {
                    result.success(false);
                    return;
                }
                String title = call.argument("title");
                String subtitle = call.argument("subtitle");
                pending = result;
                try {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) prompt(title, subtitle);
                    else confirmScreenLock(title, subtitle);
                } catch (Exception e) {
                    finish(false);
                }
                break;
            }
            default:
                result.notImplemented();
        }
    }

    @SuppressWarnings("deprecation")
    private void prompt(String title, String subtitle) {
        BiometricPrompt.Builder builder = new BiometricPrompt.Builder(activity).setTitle(title).setSubtitle(subtitle);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            builder.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_WEAK | BiometricManager.Authenticators.DEVICE_CREDENTIAL);
        } else {
            builder.setDeviceCredentialAllowed(true);
        }
        builder.build().authenticate(new CancellationSignal(), activity.getMainExecutor(), new BiometricPrompt.AuthenticationCallback() {
            @Override
            public void onAuthenticationSucceeded(BiometricPrompt.AuthenticationResult r) {
                finish(true);
            }

            @Override
            public void onAuthenticationError(int code, CharSequence message) {
                finish(false);
            }
            // onAuthenticationFailed (a finger not recognised): the prompt stays and lets the user try again.
        });
    }

    @SuppressWarnings("deprecation")
    private void confirmScreenLock(String title, String subtitle) {
        KeyguardManager km = keyguard();
        Intent intent = km == null ? null : km.createConfirmDeviceCredentialIntent(title, subtitle);
        if (intent == null) {
            finish(false);
            return;
        }
        activity.startActivityForResult(intent, CONFIRM);
    }

    @Override
    public boolean onActivityResult(int requestCode, int resultCode, Intent data) {
        if (requestCode != CONFIRM) return false;
        finish(resultCode == Activity.RESULT_OK);
        return true;
    }

    private void finish(boolean unlocked) {
        MethodChannel.Result r = pending;
        pending = null;
        if (r != null) r.success(unlocked);
    }
}
