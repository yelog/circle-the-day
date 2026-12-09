package com.yelog.nice_day.widget

import org.json.JSONArray
import org.json.JSONObject

internal enum class WidgetKind(val wireName: String) {
    YEAR("year"),
    EMPTY("empty"),
    COUNTDOWN("countdown"),
    DUE("due"),
    ANNIVERSARY("anniversary"),
    MONTHLY("monthly"),
    LUNAR("lunar"),
    ;

    companion object {
        fun fromWire(value: String): WidgetKind? =
            entries.firstOrNull { it.wireName == value }
    }
}

internal enum class WidgetFormat {
    AUTOMATIC,
    DAYS,
    WEEKS,
    MONTHS,
    ;

    companion object {
        fun fromWire(value: Any?): WidgetFormat =
            when ((value as? String)?.trim()) {
                "days" -> DAYS
                "weeks" -> WEEKS
                "months" -> MONTHS
                else -> AUTOMATIC
            }
    }
}

internal data class WidgetConfig(
    val kind: WidgetKind,
    val title: String,
    val date: CalendarDate?,
    val dates: List<CalendarDate>,
    val format: WidgetFormat = WidgetFormat.AUTOMATIC,
    val id: String? = null,
    val monthly: Boolean = false,
) {
    companion object {
        fun parse(raw: String): WidgetConfig = parseObject(JSONObject(raw))

        fun parseObject(json: JSONObject): WidgetConfig {
            val kind =
                WidgetKind.fromWire(json.optString("kind").trim())
                    ?: throw IllegalArgumentException("Unsupported widget kind")

            if (kind == WidgetKind.YEAR || kind == WidgetKind.EMPTY) {
                return WidgetConfig(kind, "", null, emptyList())
            }

            val id = parseId(json)
            val format = WidgetFormat.fromWire(json.opt("format"))
            val title =
                json.optString("title").trim().ifBlank {
                    when (kind) {
                        WidgetKind.COUNTDOWN -> "倒数日子"
                        WidgetKind.DUE -> "预产期"
                        WidgetKind.ANNIVERSARY -> "纪念日"
                        WidgetKind.MONTHLY -> "每月重复"
                        WidgetKind.LUNAR -> "农历日子"
                        WidgetKind.YEAR -> ""
                        WidgetKind.EMPTY -> ""
                    }
                }

            if (kind == WidgetKind.LUNAR) {
                val array =
                    json.optJSONArray("dates")
                        ?: throw IllegalArgumentException("Lunar widget requires dates")
                val dates =
                    buildList {
                        for (index in 0 until array.length()) {
                            add(CalendarDate.parse(array.getString(index)))
                        }
                    }.sorted().distinct()
                return WidgetConfig(
                    kind,
                    title,
                    null,
                    dates,
                    format,
                    id,
                    monthly = json.optBoolean("monthly", false),
                )
            }

            if (json.isNull("date")) {
                throw IllegalArgumentException("Widget requires a date")
            }
            val date = CalendarDate.parse(json.getString("date"))
            return WidgetConfig(kind, title, date, emptyList(), format, id)
        }

        private fun parseId(json: JSONObject): String? =
            (json.opt("id") as? String)
                ?.trim()
                ?.takeIf { it.isNotEmpty() }
    }
}

internal data class WidgetState(
    val main: WidgetConfig?,
    val agenda: List<WidgetConfig>,
    val background: WidgetBackground? = null,
    val yearFormat: WidgetFormat = WidgetFormat.AUTOMATIC,
) {
    companion object {
        val empty = WidgetState(null, emptyList())

        fun parse(raw: String): WidgetState {
            val json = JSONObject(raw)
            return when (val version = json.optInt("version", 1)) {
                1 -> {
                    val main = WidgetConfig.parseObject(json)
                    WidgetState(
                        main = main,
                        agenda =
                            if (main.kind == WidgetKind.YEAR ||
                                main.kind == WidgetKind.EMPTY
                            ) {
                                emptyList()
                            } else {
                                listOf(main)
                            },
                        yearFormat = WidgetFormat.fromWire(json.opt("yearFormat")),
                    )
                }

                2 -> {
                    val main =
                        json.optJSONObject("main")
                            ?: throw IllegalArgumentException("Version 2 requires a main object")
                    val agenda =
                        json.optJSONArray("agenda")
                            ?: throw IllegalArgumentException("Version 2 requires an agenda array")
                    WidgetState(
                        main = WidgetConfig.parseObject(main),
                        agenda = parseAgenda(agenda),
                        background = parseBackground(json),
                        yearFormat = WidgetFormat.fromWire(json.opt("yearFormat")),
                    )
                }

                else -> throw IllegalArgumentException("Unsupported widget version: $version")
            }
        }

        private fun parseAgenda(array: JSONArray?): List<WidgetConfig> {
            if (array == null) return emptyList()
            return buildList {
                for (index in 0 until array.length()) {
                    val item = array.optJSONObject(index) ?: continue
                    val config =
                        runCatching { WidgetConfig.parseObject(item) }.getOrNull()
                            ?: continue
                    if (config.kind != WidgetKind.YEAR &&
                        config.kind != WidgetKind.EMPTY
                    ) {
                        add(config)
                    }
                }
            }
        }

        private fun parseBackground(json: JSONObject): WidgetBackground? {
            if (!json.has("background") || json.isNull("background")) {
                return null
            }
            val value = json.get("background")
            require(value is JSONObject) { "Widget background must be an object" }
            return WidgetBackground.parse(value)
        }
    }
}
