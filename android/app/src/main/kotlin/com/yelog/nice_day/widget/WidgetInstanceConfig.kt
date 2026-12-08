package com.yelog.nice_day.widget

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

internal data class WidgetInstanceConfig(
    val mainItemId: String? = null,
    val agendaItemIds: List<String>? = null,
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
            )
        }
    }
}

internal object WidgetInstanceStore {
    private const val PREFERENCES_NAME = "nice_day_widget_instances"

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
    ): Boolean {
        if (appWidgetId <= 0) return false
        return preferences(context)
            .edit()
            .putString(key(appWidgetId), config.toJson())
            .commit()
    }

    fun delete(
        context: Context,
        appWidgetId: Int,
    ): Boolean {
        if (appWidgetId <= 0) return false
        return preferences(context)
            .edit()
            .remove(key(appWidgetId))
            .commit()
    }

    private fun preferences(context: Context) =
        context.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)

    private fun key(appWidgetId: Int): String = "widget_$appWidgetId"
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
