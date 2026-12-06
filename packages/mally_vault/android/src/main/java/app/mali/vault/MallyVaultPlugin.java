package app.mali.vault;

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;

import androidx.annotation.NonNull;

import java.io.File;
import java.io.FileOutputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.security.KeyStore;
import java.util.Arrays;
import java.util.Comparator;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

/**
 * The offline copy's files, sealed on the phone: AES-256-GCM under a key
 * generated inside the Android Keystore (it never leaves it; other apps and
 * a copied file are useless without it), each file bound to its own name
 * (associated data), kept in noBackupFilesDir (never in a cloud or adb
 * backup). A file that fails to open (tampered, or the key is gone) is
 * deleted and reported as missing. All file and crypto work runs off the UI
 * thread, one operation at a time.
 */
public class MallyVaultPlugin implements FlutterPlugin, MethodChannel.MethodCallHandler {
    private static final String ALIAS = "app.mali.vault.offline.v1";
    private static final byte VERSION = 1;
    private static final int IV_BYTES = 12;

    private MethodChannel channel;
    private Context context;
    private final ExecutorService worker = Executors.newSingleThreadExecutor();
    private final Handler main = new Handler(Looper.getMainLooper());

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding b) {
        context = b.getApplicationContext();
        channel = new MethodChannel(b.getBinaryMessenger(), "app.mali/vault");
        channel.setMethodCallHandler(this);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding b) {
        channel.setMethodCallHandler(null);
    }

    private File dir() {
        File d = new File(context.getNoBackupFilesDir(), "offline");
        if (!d.exists()) d.mkdirs();
        return d;
    }

    private static boolean validName(String name) {
        return name != null && name.matches("[a-z0-9]{1,64}");
    }

    private SecretKey key() throws Exception {
        KeyStore ks = KeyStore.getInstance("AndroidKeyStore");
        ks.load(null);
        if (ks.containsAlias(ALIAS)) return ((KeyStore.SecretKeyEntry) ks.getEntry(ALIAS, null)).getSecretKey();
        KeyGenerator g = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build());
        return g.generateKey();
    }

    /** version (1) | iv (12) | ciphertext + tag. */
    private byte[] seal(String name, byte[] plain) throws Exception {
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.ENCRYPT_MODE, key());
        c.updateAAD(name.getBytes(StandardCharsets.UTF_8));
        byte[] body = c.doFinal(plain);
        byte[] iv = c.getIV();
        byte[] out = new byte[1 + iv.length + body.length];
        out[0] = VERSION;
        System.arraycopy(iv, 0, out, 1, iv.length);
        System.arraycopy(body, 0, out, 1 + iv.length, body.length);
        return out;
    }

    private byte[] open(String name, byte[] sealed) throws Exception {
        if (sealed.length < 1 + IV_BYTES + 16 || sealed[0] != VERSION) throw new IllegalStateException("bad file");
        Cipher c = Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, sealed, 1, IV_BYTES));
        c.updateAAD(name.getBytes(StandardCharsets.UTF_8));
        return c.doFinal(sealed, 1 + IV_BYTES, sealed.length - 1 - IV_BYTES);
    }

    private interface Job {
        Object run() throws Exception;
    }

    private void background(MethodChannel.Result result, Job job) {
        worker.execute(() -> {
            try {
                Object value = job.run();
                main.post(() -> result.success(value));
            } catch (Exception e) {
                main.post(() -> result.error("VAULT", e.getClass().getSimpleName(), null));
            }
        });
    }

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        switch (call.method) {
            case "write": {
                String name = call.argument("name");
                byte[] data = call.argument("data");
                Integer keep = call.argument("keep");
                if (!validName(name) || data == null) {
                    result.error("VAULT", "bad arguments", null);
                    return;
                }
                background(result, () -> {
                    File d = dir();
                    File tmp = new File(d, name + ".tmp");
                    try (FileOutputStream out = new FileOutputStream(tmp)) {
                        out.write(seal(name, data));
                        out.getFD().sync();
                    }
                    if (!tmp.renameTo(new File(d, name))) throw new IllegalStateException("rename");
                    prune(d, keep == null ? 400 : keep);
                    return null;
                });
                break;
            }
            case "read": {
                String name = call.argument("name");
                if (!validName(name)) {
                    result.error("VAULT", "bad arguments", null);
                    return;
                }
                background(result, () -> {
                    File f = new File(dir(), name);
                    if (!f.exists()) return null;
                    try {
                        return open(name, Files.readAllBytes(f.toPath()));
                    } catch (Exception e) {
                        f.delete(); // Tampered, or sealed under a key that no longer exists.
                        return null;
                    }
                });
                break;
            }
            case "clear":
                background(result, () -> {
                    File[] files = dir().listFiles();
                    if (files != null) for (File f : files) f.delete();
                    return null;
                });
                break;
            default:
                result.notImplemented();
        }
    }

    /** At most [keep] files: the least recently written go first. */
    private static void prune(File d, int keep) {
        File[] files = d.listFiles((x, n) -> !n.endsWith(".tmp"));
        if (files == null || files.length <= keep) return;
        Arrays.sort(files, Comparator.comparingLong(File::lastModified));
        for (int i = 0; i < files.length - keep; i++) files[i].delete();
    }
}
