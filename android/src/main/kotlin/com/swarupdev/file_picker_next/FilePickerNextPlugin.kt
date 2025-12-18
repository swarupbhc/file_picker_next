package com.swarupdev.file_picker_next

import android.app.Activity
import android.content.ContentValues
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.DocumentsContract
import android.provider.MediaStore
import androidx.annotation.NonNull
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import java.io.File
import java.io.FileOutputStream

/** FilePickerNextPlugin */
class FilePickerNextPlugin : FlutterPlugin, MethodCallHandler, ActivityAware,
    PluginRegistry.ActivityResultListener {
    
    private lateinit var pickerChannel: MethodChannel
    private lateinit var downloadChannel: MethodChannel
    private var activity: Activity? = null
    private var pendingResult: Result? = null
    private var allowMultiple = false
    private var activityBinding: ActivityPluginBinding? = null

    companion object {
        private const val PICKER_CHANNEL = "com.swarupdev.file_picker_next/picker"
        private const val DOWNLOAD_CHANNEL = "com.swarupdev.file_picker_next/download"
        private const val PICK_DOCUMENT_REQUEST = 1001
    }

    override fun onAttachedToEngine(@NonNull flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
        pickerChannel = MethodChannel(flutterPluginBinding.binaryMessenger, PICKER_CHANNEL)
        pickerChannel.setMethodCallHandler(this)
        
        downloadChannel = MethodChannel(flutterPluginBinding.binaryMessenger, DOWNLOAD_CHANNEL)
        downloadChannel.setMethodCallHandler(this)
    }

    override fun onMethodCall(@NonNull call: MethodCall, @NonNull result: Result) {
        when (call.method) {
            "pickDocuments" -> {
                allowMultiple = call.argument<Boolean>("allowMultiple") ?: false
                val allowedExtensions = call.argument<List<String>>("allowedExtensions")
                pickDocuments(result, allowedExtensions)
            }
            "saveToDownloads" -> {
                val fileName = call.argument<String>("fileName") ?: ""
                val bytes = call.argument<ByteArray>("bytes") ?: byteArrayOf()
                val mimeType = call.argument<String>("mimeType") ?: "application/octet-stream"
                saveToDownloads(fileName, bytes, mimeType, result)
            }
            else -> result.notImplemented()
        }
    }

    private fun pickDocuments(result: Result, allowedExtensions: List<String>?) {
        if (activity == null) {
            result.error("NO_ACTIVITY", "Activity not available", null)
            return
        }

        pendingResult = result

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"

            // Set MIME types based on allowed extensions
            if (!allowedExtensions.isNullOrEmpty()) {
                val mimeTypes = allowedExtensions.mapNotNull { ext ->
                    when (ext.lowercase()) {
                        "pdf" -> "application/pdf"
                        "doc" -> "application/msword"
                        "docx" -> "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
                        "xls" -> "application/vnd.ms-excel"
                        "xlsx" -> "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                        "ppt" -> "application/vnd.ms-powerpoint"
                        "pptx" -> "application/vnd.openxmlformats-officedocument.presentationml.presentation"
                        "txt" -> "text/plain"
                        "mp3" -> "audio/mpeg"
                        "mp4" -> "video/mp4"
                        "jpg", "jpeg" -> "image/jpeg"
                        "png" -> "image/png"
                        "gif" -> "image/gif"
                        else -> null
                    }
                }.toTypedArray()

                if (mimeTypes.isNotEmpty()) {
                    putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
                }
            }

            if (allowMultiple) {
                putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
            }
        }

        try {
            activity?.startActivityForResult(intent, PICK_DOCUMENT_REQUEST)
        } catch (e: Exception) {
            result.error("PICKER_ERROR", "Failed to open document picker: ${e.message}", null)
            pendingResult = null
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode == PICK_DOCUMENT_REQUEST) {
            if (resultCode == Activity.RESULT_OK && data != null) {
                val files = mutableListOf<Map<String, Any?>>()

                // Handle multiple files
                val clipData = data.clipData
                if (clipData != null) {
                    for (i in 0 until clipData.itemCount) {
                        val uri = clipData.getItemAt(i).uri
                        processUri(uri)?.let { files.add(it) }
                    }
                } else {
                    // Handle single file
                    data.data?.let { uri ->
                        processUri(uri)?.let { files.add(it) }
                    }
                }

                pendingResult?.success(files)
            } else {
                pendingResult?.success(null)
            }
            pendingResult = null
            return true
        }
        return false
    }

    private fun processUri(uri: Uri): Map<String, Any?>? {
        return try {
            val cursor = activity?.contentResolver?.query(uri, null, null, null, null)
            cursor?.use {
                if (it.moveToFirst()) {
                    val displayNameIndex =
                        it.getColumnIndex(DocumentsContract.Document.COLUMN_DISPLAY_NAME)
                    val sizeIndex = it.getColumnIndex(DocumentsContract.Document.COLUMN_SIZE)

                    val displayName =
                        if (displayNameIndex >= 0) it.getString(displayNameIndex) else "unknown"
                    val size = if (sizeIndex >= 0) it.getLong(sizeIndex) else 0L

                    // Copy file to cache directory
                    val cacheDir = activity?.cacheDir
                    val file = File(cacheDir, displayName)

                    activity?.contentResolver?.openInputStream(uri)?.use { input ->
                        FileOutputStream(file).use { output ->
                            input.copyTo(output)
                        }
                    }

                    // Read file bytes
                    val bytes = file.readBytes()

                    mapOf(
                        "path" to file.absolutePath,
                        "name" to displayName,
                        "size" to size.toInt(),
                        "bytes" to bytes
                    )
                } else null
            }
        } catch (e: Exception) {
            e.printStackTrace()
            null
        }
    }

    /**
     * Save file to Downloads folder using MediaStore API (Android 10+) or legacy method (Android 9-)
     */
    private fun saveToDownloads(
        fileName: String,
        bytes: ByteArray,
        mimeType: String,
        result: Result
    ) {
        try {
            val filePath = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                // Android 10+ - Use MediaStore API (no permission needed)
                saveToDownloadsMediaStore(fileName, bytes, mimeType)
            } else {
                // Android 9 and below - Use legacy method
                saveToDownloadsLegacy(fileName, bytes)
            }

            if (filePath != null) {
                result.success(filePath)
            } else {
                result.error("SAVE_ERROR", "Failed to save file", null)
            }
        } catch (e: Exception) {
            e.printStackTrace()
            result.error("SAVE_ERROR", e.message, null)
        }
    }

    /**
     * Save using MediaStore API for Android 10+ (Scoped Storage)
     */
    private fun saveToDownloadsMediaStore(
        fileName: String,
        bytes: ByteArray,
        mimeType: String
    ): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null

        val contentValues = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
        }

        val resolver = activity?.contentResolver ?: return null
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, contentValues)

        return uri?.let {
            resolver.openOutputStream(it)?.use { outputStream ->
                outputStream.write(bytes)
                outputStream.flush()
            }

            // Get the actual file path for returning to Flutter
            val cursor = resolver.query(it, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)
            cursor?.use { c ->
                if (c.moveToFirst()) {
                    val columnIndex = c.getColumnIndex(MediaStore.MediaColumns.DATA)
                    if (columnIndex >= 0) {
                        c.getString(columnIndex)
                    } else {
                        // If we can't get the path, return a readable path
                        "${Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)}/$fileName"
                    }
                } else {
                    "${Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)}/$fileName"
                }
            }
        }
    }

    /**
     * Save using legacy method for Android 9 and below
     */
    @Suppress("DEPRECATION")
    private fun saveToDownloadsLegacy(fileName: String, bytes: ByteArray): String? {
        val downloadsDir =
            Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS)

        if (!downloadsDir.exists()) {
            downloadsDir.mkdirs()
        }

        val file = File(downloadsDir, fileName)
        FileOutputStream(file).use { outputStream ->
            outputStream.write(bytes)
            outputStream.flush()
        }

        return file.absolutePath
    }

    override fun onDetachedFromEngine(@NonNull binding: FlutterPlugin.FlutterPluginBinding) {
        pickerChannel.setMethodCallHandler(null)
        downloadChannel.setMethodCallHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityBinding?.removeActivityResultListener(this)
        activity = null
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
        activityBinding = binding
        binding.addActivityResultListener(this)
    }

    override fun onDetachedFromActivity() {
        activityBinding?.removeActivityResultListener(this)
        activity = null
        activityBinding = null
    }
}
