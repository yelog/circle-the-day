package com.yelog.nice_day.widget

import android.content.Context
import android.graphics.Bitmap
import android.system.ErrnoException
import android.system.Os
import java.io.File
import java.io.FileOutputStream
import java.util.UUID
import org.json.JSONArray
import org.json.JSONObject

internal sealed interface WidgetInstanceBackground {
    data object Paper : WidgetInstanceBackground

    data class Image(
        val background: WidgetBackground,
    ) : WidgetInstanceBackground
}

internal data class WidgetInstanceConfig(
    val mainItemId: String? = null,
    val agendaItemIds: List<String>? = null,
    val background: WidgetInstanceBackground? = null,
) {
    fun toJson(): String =
        JSONObject()
            .put("version", VERSION)
            .apply {
                mainItemId?.let { put("mainItemId", it) }
                agendaItemIds?.let { ids ->
                    put(
                        "agendaItemIds",
                        JSONArray(ids),
                    )
                }
                when (background) {
                    null -> Unit
                    WidgetInstanceBackground.Paper -> put("background", "paper")
                    is WidgetInstanceBackground.Image ->
                        put("background", background.background.toJson())
                }
            }.toString()

    companion object {
        val default = WidgetInstanceConfig()
        private const val VERSION = 1

        fun parse(raw: String): WidgetInstanceConfig {
            val json = JSONObject(raw)
            val mainItemId =
                (json.opt("mainItemId") as? String)
                    ?.trim()
                    ?.takeIf { it.isNotEmpty() }
            val parsedAgendaItemIds =
                if (!json.has("agendaItemIds") || json.isNull("agendaItemIds")) {
                    null
                } else {
                    val array =
                        json.optJSONArray("agendaItemIds")
                            ?: throw IllegalArgumentException(
                                "Widget agenda selection must be an array",
                            )
                    buildList {
                        for (index in 0 until array.length()) {
                            val id =
                                (array.opt(index) as? String)
                                    ?.trim()
                                    ?.takeIf { it.isNotEmpty() }
                                    ?: continue
                            add(id)
                        }
                    }.distinct()
                }
            val agendaItemIds = parsedAgendaItemIds?.takeIf { it.isNotEmpty() }
            return WidgetInstanceConfig(
                mainItemId = mainItemId,
                agendaItemIds = agendaItemIds,
                background = parseBackground(json),
            )
        }

        private fun parseBackground(json: JSONObject): WidgetInstanceBackground? {
            if (!json.has("background") || json.isNull("background")) return null
            return when (val value = json.get("background")) {
                is String ->
                    when (value.trim()) {
                        "follow" -> null
                        "paper" -> WidgetInstanceBackground.Paper
                        else ->
                            throw IllegalArgumentException(
                                "Unsupported widget instance background",
                            )
                    }

                is JSONObject ->
                    WidgetInstanceBackground.Image(WidgetBackground.parse(value))

                else ->
                    throw IllegalArgumentException(
                        "Widget instance background must be paper or an object",
                    )
            }
        }
    }
}

internal object WidgetInstanceStore {
    private const val PREFERENCES_NAME = "nice_day_widget_instances"
    private const val IMAGE_DIRECTORY = "widget-instance-backgrounds"
    private const val IMAGE_SUFFIX = ".img"

    fun load(
        context: Context,
        appWidgetId: Int,
    ): WidgetInstanceConfig {
        if (appWidgetId <= 0) return WidgetInstanceConfig.default
        val raw =
            preferences(context)
                .getString(key(appWidgetId), null)
                ?: return WidgetInstanceConfig.default
        return runCatching { WidgetInstanceConfig.parse(raw) }
            .getOrDefault(WidgetInstanceConfig.default)
    }

    fun save(
        context: Context,
        appWidgetId: Int,
        config: WidgetInstanceConfig,
        photo: PreparedWidgetPhoto? = null,
    ): Boolean {
        if (appWidgetId <= 0) return false
        val photoBackground =
            (config.background as? WidgetInstanceBackground.Image)
                ?.background
                ?.takeIf { WidgetBackground.isPhotoId(it.id) }
        if (photo != null) {
            require(
                photoBackground != null &&
                    photoBackground.id == photo.id &&
                    photoBackground.tone == photo.tone &&
                    photoBackground.scrim == photo.scrim,
            ) {
                "Widget instance photo does not match its background"
            }
        }
        if (
            photoBackground != null &&
                photo == null &&
                !imageFile(context, appWidgetId, photoBackground.id).isFile
        ) {
            return false
        }

        val target =
            photoBackground?.let {
                imageFile(context, appWidgetId, it.id)
            }
        var installedNewImage = false
        var preferencesCommitted = false
        try {
            if (photo != null && target != null && !target.exists()) {
                val staged = writeStagedImage(context, appWidgetId, photo.bytes)
                try {
                    if (!replaceFile(staged, target)) {
                        return false
                    }
                } finally {
                    staged.takeIf { it.exists() }?.delete()
                }
                installedNewImage = true
            }

            if (
                !preferences(context)
                    .edit()
                    .putString(key(appWidgetId), config.toJson())
                    .commit()
            ) {
                if (installedNewImage) {
                    target?.delete()
                }
                return false
            }
            preferencesCommitted = true

            cleanupImages(
                context = context,
                appWidgetId = appWidgetId,
                activeId =
                    photoBackground
                        ?.id
                        ?.takeIf {
                            imageFile(context, appWidgetId, it).isFile
                        },
            )
            return true
        } catch (error: Exception) {
            if (installedNewImage && !preferencesCommitted) {
                target?.delete()
            }
            throw error
        }
    }

    fun delete(
        context: Context,
        appWidgetId: Int,
    ): Boolean {
        if (appWidgetId <= 0) return false
        val removed =
            preferences(context)
                .edit()
                .remove(key(appWidgetId))
                .commit()
        if (removed) {
            imageDirectory(context, appWidgetId).deleteRecursively()
        }
        return removed
    }

    fun loadBackgroundBitmap(
        context: Context,
        appWidgetId: Int,
        id: String,
    ): Bitmap? {
        if (appWidgetId <= 0 || !WidgetBackground.isPhotoId(id)) return null
        return WidgetBackgroundImage.loadForWidget(
            imageFile(context, appWidgetId, id),
        )
    }

    fun hasBackgroundImage(
        context: Context,
        appWidgetId: Int,
        id: String,
    ): Boolean {
        if (appWidgetId <= 0 || !WidgetBackground.isPhotoId(id)) return false
        return imageFile(context, appWidgetId, id).isFile
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)

    private fun key(appWidgetId: Int): String = "widget_$appWidgetId"

    private fun writeStagedImage(
        context: Context,
        appWidgetId: Int,
        bytes: ByteArray,
    ): File {
        val directory = imageDirectory(context, appWidgetId)
        check(directory.isDirectory || directory.mkdirs()) {
            "Unable to create widget instance image directory"
        }
        val file = File(directory, ".tmp-${UUID.randomUUID()}")
        try {
            FileOutputStream(file).use { output ->
                output.write(bytes)
                output.fd.sync()
            }
            return file
        } catch (error: Exception) {
            file.delete()
            throw error
        }
    }

    private fun replaceFile(
        source: File,
        target: File,
    ): Boolean =
        try {
            Os.rename(source.absolutePath, target.absolutePath)
            true
        } catch (_: ErrnoException) {
            false
        }

    private fun cleanupImages(
        context: Context,
        appWidgetId: Int,
        activeId: String?,
    ) {
        val directory = imageDirectory(context, appWidgetId)
        if (!directory.isDirectory) return
        val activeName = activeId?.let { "$it$IMAGE_SUFFIX" }
        runCatching {
            directory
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

    private fun imageDirectory(
        context: Context,
        appWidgetId: Int,
    ): File = File(File(context.filesDir, IMAGE_DIRECTORY), appWidgetId.toString())

    private fun imageFile(
        context: Context,
        appWidgetId: Int,
        id: String,
    ): File = File(imageDirectory(context, appWidgetId), "$id$IMAGE_SUFFIX")
}

internal fun resolveMainConfig(
    state: WidgetState,
    instanceConfig: WidgetInstanceConfig,
): WidgetConfig? {
    val selectedId = instanceConfig.mainItemId ?: return state.main
    return state.agenda.firstOrNull { it.id == selectedId }
        ?: state.main?.takeIf { it.id == selectedId }
        ?: state.main
}

internal fun resolveAgendaConfigs(
    state: WidgetState,
    instanceConfig: WidgetInstanceConfig,
): List<WidgetConfig> {
    val selectedIds =
        instanceConfig.agendaItemIds?.takeIf { it.isNotEmpty() }
            ?: return state.agenda
    val selected = selectedIds.toSet()
    return state.agenda.filter { it.id != null && it.id in selected }
}
