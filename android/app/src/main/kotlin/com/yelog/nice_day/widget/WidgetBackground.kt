package com.yelog.nice_day.widget

import org.json.JSONObject

internal enum class WidgetBackgroundTone(val wireName: String) {
    LIGHT("light"),
    DARK("dark"),
    ;

    companion object {
        fun fromWire(value: String): WidgetBackgroundTone? =
            entries.firstOrNull { it.wireName == value }
    }
}

internal enum class WidgetBackgroundPreset(
    val id: String,
    val tone: WidgetBackgroundTone,
    val scrim: Int,
) {
    MIST("mist", WidgetBackgroundTone.LIGHT, 104),
    COAST("coast", WidgetBackgroundTone.LIGHT, 74),
    DUNE("dune", WidgetBackgroundTone.LIGHT, 77),
    MOON("moon", WidgetBackgroundTone.DARK, 65),
    ;

    companion object {
        fun fromId(id: String): WidgetBackgroundPreset? =
            entries.firstOrNull { it.id == id }
    }
}

internal data class WidgetBackground(
    val id: String,
    val tone: WidgetBackgroundTone,
    val scrim: Int,
) {
    fun toJson(): JSONObject =
        JSONObject()
            .put("id", id)
            .put("tone", tone.wireName)
            .put("scrim", scrim)

    companion object {
        private val presetIds = WidgetBackgroundPreset.entries.map { it.id }.toSet()
        private val photoIdPattern = Regex("""^photo-[0-9a-f]{64}$""")

        fun parse(json: JSONObject): WidgetBackground {
            val id = json.opt("id") as? String
                ?: throw IllegalArgumentException("Widget background requires an id")
            require(isValidId(id)) { "Unsupported widget background id" }

            val rawTone = json.opt("tone") as? String
                ?: throw IllegalArgumentException(
                    "Widget background requires a tone",
                )
            val tone =
                WidgetBackgroundTone.fromWire(rawTone)
                    ?: throw IllegalArgumentException("Unsupported widget background tone")

            val rawScrim =
                json.opt("scrim")
                    ?: throw IllegalArgumentException(
                        "Widget background requires a scrim",
                    )
            require(rawScrim is Number) {
                "Widget background scrim must be a number"
            }
            val numericScrim = rawScrim.toDouble()
            require(numericScrim % 1.0 == 0.0) {
                "Widget background scrim must be an integer"
            }
            val scrim = numericScrim.toInt()
            require(scrim in 0..255) { "Widget background scrim must be between 0 and 255" }

            return WidgetBackground(id = id, tone = tone, scrim = scrim)
        }

        fun isValidId(id: String): Boolean =
            id in presetIds || photoIdPattern.matches(id)

        fun isPresetId(id: String): Boolean = id in presetIds

        fun isPhotoId(id: String): Boolean = photoIdPattern.matches(id)

        fun fromPreset(preset: WidgetBackgroundPreset): WidgetBackground =
            WidgetBackground(id = preset.id, tone = preset.tone, scrim = preset.scrim)
    }
}

internal data class WidgetUpdateRequest(
    val rawJson: String,
    val image: ByteArray?,
) {
    companion object {
        fun parse(arguments: Any?): WidgetUpdateRequest =
            when (arguments) {
                is String ->
                    WidgetUpdateRequest(
                        rawJson = arguments,
                        image = null,
                    )

                is Map<*, *> -> {
                    val rawJson =
                        arguments["json"] as? String
                            ?: throw IllegalArgumentException(
                                "Widget image update requires a json string",
                            )
                    val image =
                        arguments["image"] as? ByteArray
                            ?: throw IllegalArgumentException(
                                "Widget image update requires image bytes",
                            )
                    require(image.isNotEmpty()) { "Widget image update cannot be empty" }
                    WidgetUpdateRequest(rawJson = rawJson, image = image)
                }

                else ->
                    throw IllegalArgumentException(
                        "Widget update expects a JSON string or a json/image map",
                    )
            }
    }
}
