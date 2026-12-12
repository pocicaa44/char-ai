package com.example.char_ai

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_NAME = "com.example.char_ai/character_files"
        private const val METHOD_PICK_JSON_FILE = "pickJsonFile"
        private const val METHOD_SAVE_TEMPLATE = "saveTemplateToDownloads"

        private const val REQUEST_PICK_JSON_FILE = 4101
        private const val REQUEST_WRITE_STORAGE = 4102

        private const val MAX_JSON_FILE_BYTES = 1024 * 1024 // 1 MB
    }

    private data class PendingSaveRequest(
        val fileName: String,
        val bytes: ByteArray,
        val result: MethodChannel.Result,
    )

    private val ioExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private var pendingPickResult: MethodChannel.Result? = null
    private var pendingPermissionSave: PendingSaveRequest? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NAME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                METHOD_PICK_JSON_FILE -> handlePickJsonFile(result)
                METHOD_SAVE_TEMPLATE -> handleSaveTemplateToDownloads(call, result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        pendingPickResult = null
        pendingPermissionSave = null
        ioExecutor.shutdown()
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    private fun handlePickJsonFile(result: MethodChannel.Result) {
        if (pendingPickResult != null) {
            result.error("BUSY", "File picker is already open.", null)
            return
        }

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, false)
        }

        pendingPickResult = result
        try {
            startActivityForResult(intent, REQUEST_PICK_JSON_FILE)
        } catch (_: ActivityNotFoundException) {
            pendingPickResult = null
            result.error(
                "PICKER_UNAVAILABLE",
                "No file picker is available on this device.",
                null,
            )
        } catch (e: Exception) {
            pendingPickResult = null
            result.error(
                "READ_FAILED",
                e.message ?: "Could not open file picker.",
                null,
            )
        }
    }

    private fun handleSaveTemplateToDownloads(
        call: MethodCall,
        result: MethodChannel.Result,
    ) {
        val rawFileName = call.argument<String>("fileName")?.trim().orEmpty()
        val bytes = call.argument<ByteArray>("bytes")
        val safeFileName = File(rawFileName).name.trim()

        if (safeFileName.isEmpty() || bytes == null || bytes.isEmpty()) {
            result.error("SAVE_FAILED", "Template data is empty.", null)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            saveWithMediaStore(safeFileName, bytes, result)
            return
        }

        // Legacy Android 7-9 (API 24-28) requires runtime WRITE_EXTERNAL_STORAGE.
        if (checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            saveToLegacyDownloads(safeFileName, bytes, result)
        } else {
            if (pendingPermissionSave != null) {
                result.error("BUSY", "A download permission request is already in progress.", null)
                return
            }
            pendingPermissionSave = PendingSaveRequest(safeFileName, bytes, result)
            requestPermissions(
                arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                REQUEST_WRITE_STORAGE,
            )
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_PICK_JSON_FILE) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }

        val callback = pendingPickResult ?: return
        pendingPickResult = null

        if (resultCode != Activity.RESULT_OK) {
            callback.success(null)
            return
        }

        val uri = data?.data
        if (uri == null) {
            callback.success(null)
            return
        }

        ioExecutor.execute {
            try {
                val fileName = queryDisplayName(uri)
                    ?: uri.lastPathSegment?.substringAfterLast('/')?.takeIf { it.isNotBlank() }
                    ?: "character.json"
                val bytes = readBytesWithLimit(uri, MAX_JSON_FILE_BYTES)
                runOnUiThread {
                    callback.success(
                        mapOf(
                            "fileName" to fileName,
                            "bytes" to bytes,
                        ),
                    )
                }
            } catch (_: FileTooLargeException) {
                runOnUiThread {
                    callback.error(
                        "FILE_TOO_LARGE",
                        "File is too large. Maximum size is 1 MB.",
                        null,
                    )
                }
            } catch (e: Exception) {
                runOnUiThread {
                    callback.error(
                        "READ_FAILED",
                        e.message ?: "Unable to read the selected file.",
                        null,
                    )
                }
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode != REQUEST_WRITE_STORAGE) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }

        val pending = pendingPermissionSave ?: return
        pendingPermissionSave = null

        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            saveToLegacyDownloads(pending.fileName, pending.bytes, pending.result)
        } else {
            pending.result.error(
                "PERMISSION_DENIED",
                "Storage permission is required to save to Downloads.",
                null,
            )
        }
    }

    private fun saveWithMediaStore(
        fileName: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        ioExecutor.execute {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                runOnUiThread {
                    result.error("SAVE_FAILED", "MediaStore Downloads requires Android 10+.", null)
                }
                return@execute
            }

            val resolver = contentResolver
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, fileName)
                put(MediaStore.Downloads.MIME_TYPE, "application/json")
                put(MediaStore.Downloads.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
                put(MediaStore.Downloads.IS_PENDING, 1)
            }

            var insertedUri: Uri? = null
            try {
                insertedUri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                    ?: throw IOException("Could not create file in Downloads.")

                resolver.openOutputStream(insertedUri)?.use { output ->
                    output.write(bytes)
                    output.flush()
                } ?: throw IOException("Could not write file to Downloads.")

                val publishValues = ContentValues().apply {
                    put(MediaStore.Downloads.IS_PENDING, 0)
                }
                resolver.update(insertedUri, publishValues, null, null)

                val savedName = queryDisplayName(insertedUri) ?: fileName
                runOnUiThread {
                    result.success(
                        mapOf(
                            "fileName" to savedName,
                            "location" to "Downloads/$savedName",
                        ),
                    )
                }
            } catch (e: Exception) {
                insertedUri?.let { uri ->
                    runCatching { resolver.delete(uri, null, null) }
                }
                runOnUiThread {
                    result.error(
                        "SAVE_FAILED",
                        e.message ?: "Could not save template to Downloads.",
                        null,
                    )
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun saveToLegacyDownloads(
        fileName: String,
        bytes: ByteArray,
        result: MethodChannel.Result,
    ) {
        ioExecutor.execute {
            try {
                val downloadsDir = Environment.getExternalStoragePublicDirectory(
                    Environment.DIRECTORY_DOWNLOADS,
                )
                if (!downloadsDir.exists() && !downloadsDir.mkdirs()) {
                    throw IOException("Could not access Downloads directory.")
                }

                val outFile = File(downloadsDir, fileName)
                FileOutputStream(outFile).use { output ->
                    output.write(bytes)
                    output.flush()
                }

                MediaScannerConnection.scanFile(
                    applicationContext,
                    arrayOf(outFile.absolutePath),
                    arrayOf("application/json"),
                    null,
                )

                runOnUiThread {
                    result.success(
                        mapOf(
                            "fileName" to outFile.name,
                            "location" to "Downloads/${outFile.name}",
                        ),
                    )
                }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error(
                        "SAVE_FAILED",
                        e.message ?: "Could not save template to Downloads.",
                        null,
                    )
                }
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return runCatching {
            contentResolver.query(
                uri,
                arrayOf(OpenableColumns.DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    if (idx >= 0) cursor.getString(idx)?.takeIf { it.isNotBlank() } else null
                } else {
                    null
                }
            }
        }.getOrNull()
    }

    private fun readBytesWithLimit(uri: Uri, maxBytes: Int): ByteArray {
        val inputStream = contentResolver.openInputStream(uri)
            ?: throw IOException("Unable to open the selected file.")
        return inputStream.use { input ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8192)
            var total = 0
            while (true) {
                val read = input.read(buffer)
                if (read == -1) break
                total += read
                if (total > maxBytes) {
                    throw FileTooLargeException()
                }
                output.write(buffer, 0, read)
            }
            output.toByteArray()
        }
    }

    private class FileTooLargeException : IOException()
}
