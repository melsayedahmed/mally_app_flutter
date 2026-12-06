package app.mali.mally

import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import java.io.ByteArrayOutputStream
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Files the app generates (exports, the monthly report's CSV), without a plugin:
 * kept in the app's cache (exports/), then shared (the share sheet), opened (a
 * viewer app) or saved to Downloads — always on the user's tap, never in the
 * background. Shared and opened through [ExportsProvider], so no other app
 * reads anything but the one file it was handed.
 */
class MainActivity : FlutterActivity() {
    /** The picker waiting for the user's choice (one at a time). */
    private var pending: MethodChannel.Result? = null
    private var pendingImage: Pair<Int, Int>? = null

    companion object {
        private const val PICK = 4711
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mally/files").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "stash" -> {
                        val name = safeName(call.argument<String>("name")!!)
                        val bytes = call.argument<ByteArray>("bytes")!!
                        val dir = File(cacheDir, ExportsProvider.DIR).apply { mkdirs() }
                        // Only the latest files: the folder never grows.
                        dir.listFiles()?.sortedByDescending { it.lastModified() }?.drop(8)?.forEach { it.delete() }
                        val file = File(dir, name)
                        file.writeBytes(bytes)
                        result.success(file.name)
                    }
                    "share" -> {
                        val uri = ExportsProvider.uriFor(this, safeName(call.argument<String>("name")!!))
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = call.argument<String>("mime")
                            putExtra(Intent.EXTRA_STREAM, uri)
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        startActivity(Intent.createChooser(send, call.argument<String>("title")).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                        result.success(true)
                    }
                    "open" -> {
                        val uri = ExportsProvider.uriFor(this, safeName(call.argument<String>("name")!!))
                        val view = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, call.argument<String>("mime"))
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        }
                        try {
                            startActivity(view)
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false) // no app on the phone opens this kind of file
                        }
                    }
                    "saveToDownloads" -> {
                        val name = safeName(call.argument<String>("name")!!)
                        val source = File(File(cacheDir, ExportsProvider.DIR), name)
                        result.success(saveToDownloads(source, call.argument<String>("mime")!!))
                    }
                    // A file the user chooses (Android's own document picker — no storage permission):
                    // its name, type and bytes. An image can be scaled down and re-encoded as JPEG
                    // (maxSide px, at most maxBytes) for avatars and proofs. null when cancelled.
                    "pick" -> {
                        if (pending != null) return@setMethodCallHandler result.error("FILES", "busy", null)
                        val types = call.argument<List<String>>("types") ?: listOf("*/*")
                        val maxSide = call.argument<Int>("maxSide")
                        val maxBytes = call.argument<Int>("maxBytes")
                        pendingImage = if (maxSide != null && maxBytes != null) Pair(maxSide, maxBytes) else null
                        pending = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (types.size == 1) types[0] else "*/*"
                            if (types.size > 1) putExtra(Intent.EXTRA_MIME_TYPES, types.toTypedArray())
                        }
                        startActivityForResult(intent, PICK)
                    }
                    // A link the user taps (a payment page, the authenticator app, the help site): the phone's own app for it.
                    "openUrl" -> {
                        try {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.argument<String>("url"))))
                            result.success(true)
                        } catch (e: ActivityNotFoundException) {
                            result.success(false)
                        }
                    }
                    // Text to share (an invitation link): the share sheet.
                    "shareText" -> {
                        val send = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, call.argument<String>("text"))
                        }
                        startActivity(Intent.createChooser(send, call.argument<String>("title")))
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("FILES", e.message, null)
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != PICK) return
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) return result.success(null)
        try {
            val image = pendingImage
            val mime = contentResolver.getType(uri) ?: "application/octet-stream"
            val name = displayName(uri)
            if (image != null && mime.startsWith("image/")) {
                val bytes = shrink(uri, image.first, image.second)
                result.success(mapOf("name" to name.substringBeforeLast('.') + ".jpg", "mime" to "image/jpeg", "bytes" to bytes))
            } else {
                val bytes = contentResolver.openInputStream(uri)!!.use { it.readBytes() }
                result.success(mapOf("name" to name, "mime" to mime, "bytes" to bytes))
            }
        } catch (e: Exception) {
            result.error("FILES", e.message, null)
        }
    }

    private fun displayName(uri: Uri): String {
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { c ->
            if (c.moveToFirst()) return c.getString(0) ?: "file"
        }
        return uri.lastPathSegment?.substringAfterLast('/') ?: "file"
    }

    /** The image at most [maxSide] px on its longer side, as JPEG of at most [maxBytes] (lower quality until it fits). */
    private fun shrink(uri: Uri, maxSide: Int, maxBytes: Int): ByteArray {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, bounds) }
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) sample *= 2
        val decoded = contentResolver.openInputStream(uri)!!.use { BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply { inSampleSize = sample }) }
            ?: throw IllegalStateException("not an image")
        val scale = minOf(1f, maxSide.toFloat() / maxOf(decoded.width, decoded.height))
        val bitmap = if (scale < 1f) Bitmap.createScaledBitmap(decoded, (decoded.width * scale).toInt().coerceAtLeast(1), (decoded.height * scale).toInt().coerceAtLeast(1), true) else decoded
        var quality = 90
        while (true) {
            val out = ByteArrayOutputStream()
            bitmap.compress(Bitmap.CompressFormat.JPEG, quality, out)
            if (out.size() <= maxBytes || quality <= 40) return out.toByteArray()
            quality -= 10
        }
    }

    /** Android 10+: the shared Downloads folder (MediaStore, no permission). Older: the app's own Downloads folder. Returns where it went. */
    private fun saveToDownloads(source: File, mime: String): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, source.name)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }
            val resolver = contentResolver
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values) ?: throw IllegalStateException("MediaStore insert failed")
            resolver.openOutputStream(uri)!!.use { out -> source.inputStream().use { it.copyTo(out) } }
            values.clear()
            values.put(MediaStore.Downloads.IS_PENDING, 0)
            resolver.update(uri, values, null, null)
            return "Download/${source.name}"
        }
        val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: throw IllegalStateException("No external storage")
        val target = File(dir, source.name)
        source.copyTo(target, overwrite = true)
        return target.absolutePath
    }

    /** A file name only: no folders, nothing outside exports/. */
    private fun safeName(name: String): String = name.substringAfterLast('/').substringAfterLast('\\').ifBlank { "mally-export" }
}
