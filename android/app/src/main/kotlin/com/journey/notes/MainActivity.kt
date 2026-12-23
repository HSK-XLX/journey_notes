package com.journey.notes

import android.content.ContentValues
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val channelName = "journey_notes/media_export"
    private val exporter = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            if (call.method != "saveToGallery") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val source = call.argument<String>("path")?.let(::File)
            val displayName = call.argument<String>("name")
            val relativePath = call.argument<String>("relativePath")
            val mimeType = call.argument<String>("mimeType")
            if (source == null || !source.exists() || displayName == null || relativePath == null || mimeType == null) {
                result.error("INVALID_MEDIA", "The selected local media file is unavailable", null)
                return@setMethodCallHandler
            }
            exporter.execute {
                try {
                    val exportedUri = copyToMediaStore(source, displayName, relativePath, mimeType).toString()
                    runOnUiThread { result.success(exportedUri) }
                } catch (error: Exception) {
                    runOnUiThread { result.error("EXPORT_FAILED", error.localizedMessage ?: "Could not export media", null) }
                }
            }
        }
    }

    override fun onDestroy() {
        exporter.shutdown()
        super.onDestroy()
    }

    private fun copyToMediaStore(source: File, displayName: String, relativePath: String, mimeType: String): Uri {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IllegalStateException("Gallery export requires Android 10 or later")
        }
        val isVideo = mimeType.startsWith("video/")
        val collection = if (isVideo) MediaStore.Video.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        else MediaStore.Images.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relativePath)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val resolver = contentResolver
        val destination = resolver.insert(collection, values) ?: throw IllegalStateException("Could not create gallery media entry")
        try {
            resolver.openOutputStream(destination)?.use { output -> source.inputStream().use { input -> input.copyTo(output) } }
                ?: throw IllegalStateException("Could not open gallery media stream")
            values.clear()
            values.put(MediaStore.MediaColumns.IS_PENDING, 0)
            resolver.update(destination, values, null, null)
            return destination
        } catch (error: Exception) {
            resolver.delete(destination, null, null)
            throw error
        }
    }
}
