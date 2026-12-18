package com.example.flutter_application_mobile

import android.content.Context
import android.util.Log
import org.vosk.Model
import java.io.File
import java.io.FileOutputStream
import java.io.IOException

object VoskModelManager {

    private const val TAG = "VoskModelManager"

    fun loadModel(context: Context, isEnglish: Boolean): Model? {
        val assetFolderName = if (isEnglish) "vosk-model-small-en-us-0.15" else "vosk-model-small-vn-0.4"
        val targetFolderName = if (isEnglish) "model-en" else "model-vn"

        val destDir = File(context.getExternalFilesDir(null), targetFolderName)

        if (!destDir.exists() || destDir.listFiles().isNullOrEmpty()) {
            destDir.mkdirs()
            try {
                copyAssetFolder(context, assetFolderName, destDir)
                Log.d(TAG, "Successfully copied Vosk model $assetFolderName -> ${destDir.absolutePath}")
            } catch (e: Exception) {
                Log.e(TAG, "Failed to copy Vosk asset folder $assetFolderName: ${e.message}")
                return null
            }
        }

        return try {
            Model(destDir.absolutePath)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to initialize Vosk Model from ${destDir.absolutePath}: ${e.message}")
            null
        }
    }

    private fun copyAssetFolder(context: Context, srcAssetPath: String, destDir: File) {
        val assetManager = context.assets
        val files = assetManager.list(srcAssetPath) ?: return

        if (files.isEmpty()) {
            // It's a file
            copyAssetFile(context, srcAssetPath, destDir)
        } else {
            // It's a directory
            if (!destDir.exists()) destDir.mkdirs()
            for (file in files) {
                val srcFile = "$srcAssetPath/$file"
                val destFile = File(destDir, file)
                copyAssetFolder(context, srcFile, destFile)
            }
        }
    }

    private fun copyAssetFile(context: Context, srcAssetPath: String, destFile: File) {
        context.assets.open(srcAssetPath).use { input ->
            FileOutputStream(destFile).use { output ->
                input.copyTo(output)
            }
        }
    }
}
