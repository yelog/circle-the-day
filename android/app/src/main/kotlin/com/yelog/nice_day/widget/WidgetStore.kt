package com.yelog.nice_day.widget

import android.content.Context
import android.graphics.Bitmap
import android.system.ErrnoException
import android.system.Os
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.UUID

internal object WidgetStore {
    private const val PREFERENCES_NAME = "nice_day_widget"
    private const val CONFIG_KEY = "config"
    private const val IMAGE_DIRECTORY = "widget-backgrounds"
    private const val IMAGE_SUFFIX = ".img"

    fun save(
        context: Context,
        raw: String,
        image: ByteArray? = null,
    ): Boolean {
        val state = WidgetState.parse(raw)
        val background = state.background
        require(image == null || background != null) {
            "Widget image requires a background"
        }

        val preparedImage = image?.let(WidgetBackgroundImage::prepareForStorage)
        val preferences =
            context.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
        val stagedImage = preparedImage?.let { writeStagedImage(context, it) }
        var installedImage: File? = null
        var backupImage: File? = null
        var imageInstalled = false
        var preferencesCommitted = false
        var rollbackAttempted = false
        var keepBackup = false

        try {
            if (preparedImage != null && stagedImage != null) {
                val target = imageFile(context, requireNotNull(background).id)
                installedImage = target
                if (target.exists()) {
                    backupImage = backupImage(target)
                }
                if (!replaceFile(stagedImage, target)) {
                    return false
                }
                imageInstalled = true
            }

            if (!preferences.edit().putString(CONFIG_KEY, raw).commit()) {
                if (imageInstalled) {
                    rollbackAttempted = true
                    keepBackup =
                        !restoreInstalledImage(requireNotNull(installedImage), backupImage)
                }
                return false
            }
            preferencesCommitted = true

            cleanupImages(
                context = context,
                activeId = background?.id?.takeIf { imageFile(context, it).isFile },
            )
            return true
        } catch (error: Exception) {
            if (
                imageInstalled &&
                    !preferencesCommitted &&
                    !rollbackAttempted
            ) {
                keepBackup =
                    !restoreInstalledImage(requireNotNull(installedImage), backupImage)
            }
            throw error
        } finally {
            stagedImage?.takeIf { it.exists() }?.delete()
            if (!keepBackup) {
                backupImage?.takeIf { it.exists() }?.delete()
            }
        }
    }

    fun load(context: Context): WidgetState {
        val raw =
            context
                .getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
                .getString(CONFIG_KEY, null)
                ?: return WidgetState.empty
        return runCatching { WidgetState.parse(raw) }.getOrDefault(WidgetState.empty)
    }

    fun loadBackgroundBitmap(context: Context, id: String): Bitmap? {
        if (!WidgetBackground.isValidId(id)) return null
        return WidgetBackgroundImage.loadForWidget(imageFile(context, id))
    }

    private fun writeStagedImage(context: Context, bytes: ByteArray): File {
        val directory = imageDirectory(context)
        check(directory.isDirectory || directory.mkdirs()) {
            "Unable to create widget image directory"
        }
        val file = File(directory, ".tmp-${UUID.randomUUID()}")
        FileOutputStream(file).use { output ->
            output.write(bytes)
            output.fd.sync()
        }
        return file
    }

    private fun backupImage(target: File): File {
        val backup = File(target.parentFile, ".bak-${UUID.randomUUID()}")
        try {
            FileInputStream(target).use { input ->
                FileOutputStream(backup).use { output ->
                    input.copyTo(output)
                    output.fd.sync()
                }
            }
            return backup
        } catch (error: Exception) {
            backup.delete()
            throw error
        }
    }

    private fun replaceFile(source: File, target: File): Boolean =
        try {
            Os.rename(source.absolutePath, target.absolutePath)
            true
        } catch (_: ErrnoException) {
            false
        }

    private fun cleanupImages(context: Context, activeId: String?) {
        val activeName = activeId?.let { "$it$IMAGE_SUFFIX" }
        runCatching {
            imageDirectory(context)
                .listFiles()
                .orEmpty()
                .filter { it.isFile }
                .filter { file ->
                    file.name.startsWith(".tmp-") ||
                        file.name.startsWith(".bak-") ||
                        (file.name.endsWith(IMAGE_SUFFIX) && file.name != activeName)
                }.forEach { it.delete() }
        }
    }

    private fun restoreInstalledImage(target: File, backup: File?): Boolean =
        if (backup == null) {
            !target.exists() || target.delete()
        } else {
            replaceFile(backup, target)
        }

    private fun imageDirectory(context: Context): File =
        File(context.filesDir, IMAGE_DIRECTORY)

    private fun imageFile(context: Context, id: String): File =
        File(imageDirectory(context), "$id$IMAGE_SUFFIX")
}
