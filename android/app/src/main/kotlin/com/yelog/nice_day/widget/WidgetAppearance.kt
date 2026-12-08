package com.yelog.nice_day.widget

import android.content.Context
import android.graphics.Bitmap
import android.view.View
import android.widget.RemoteViews
import com.yelog.nice_day.R

internal data class WidgetPalette(
    val primary: Int,
    val secondary: Int,
    val faint: Int,
    val accent: Int,
    val rule: Int,
) {
    companion object {
        fun forPaper(context: Context): WidgetPalette =
            WidgetPalette(
                primary = context.getColor(R.color.widget_ink),
                secondary = context.getColor(R.color.widget_muted_ink),
                faint = context.getColor(R.color.widget_faint_ink),
                accent = context.getColor(R.color.widget_accent),
                rule = context.getColor(R.color.widget_rule),
            )

        fun forImage(tone: WidgetBackgroundTone): WidgetPalette =
            when (tone) {
                WidgetBackgroundTone.LIGHT ->
                    WidgetPalette(
                        primary = 0xFF20241F.toInt(),
                        secondary = 0xFF343A32.toInt(),
                        faint = 0xFF343A32.toInt(),
                        accent = 0xFF772F23.toInt(),
                        rule = 0xFF343A32.toInt().withAlpha(58),
                    )

                WidgetBackgroundTone.DARK ->
                    WidgetPalette(
                        primary = 0xFFFFFCF3.toInt(),
                        secondary = 0xFFF5F0E5.toInt(),
                        faint = 0xFFF5F0E5.toInt(),
                        accent = 0xFFFFEBCB.toInt(),
                        rule = 0xFFF5F0E5.toInt().withAlpha(58),
                    )
            }
    }
}

internal class WidgetAppearance private constructor(
    val image: Bitmap?,
    val palette: WidgetPalette,
    val tone: WidgetBackgroundTone?,
    val scrim: Int,
) {
    fun scrimColor(): Int =
        tone?.let { backgroundScrimColor(it, scrim) } ?: 0

    companion object {
        fun resolve(
            context: Context,
            state: WidgetState,
            background: WidgetInstanceBackground? = null,
            appWidgetId: Int = 0,
        ): WidgetAppearance =
            when (background) {
                null -> resolveFollowMain(context, state)
                WidgetInstanceBackground.Paper -> forPaper(context)
                is WidgetInstanceBackground.Image ->
                    resolveImage(
                        context = context,
                        background = background.background,
                        appWidgetId = appWidgetId,
                    )
            }

        private fun resolveFollowMain(
            context: Context,
            state: WidgetState,
        ): WidgetAppearance {
            val background = state.background
            if (background != null) {
                val image =
                    runCatching {
                        WidgetStore.loadBackgroundBitmap(context, background.id)
                    }.getOrNull()
                if (image != null) {
                    return WidgetAppearance(
                        image = image,
                        palette = WidgetPalette.forImage(background.tone),
                        tone = background.tone,
                        scrim = background.scrim,
                    )
                }
            }

            if (state.main == null) {
                val moon = WidgetBackground.fromPreset(WidgetBackgroundPreset.MOON)
                val image =
                    runCatching {
                        WidgetBackgroundImage.loadPresetForWidget(context, moon.id)
                    }.getOrNull()
                if (image != null) {
                    return WidgetAppearance(
                        image = image,
                        palette = WidgetPalette.forImage(moon.tone),
                        tone = moon.tone,
                        scrim = moon.scrim,
                    )
                }
            }

            return forPaper(context)
        }

        private fun resolveImage(
            context: Context,
            background: WidgetBackground,
            appWidgetId: Int,
        ): WidgetAppearance {
            val image =
                runCatching {
                    if (WidgetBackground.isPresetId(background.id)) {
                        WidgetBackgroundImage.loadPresetForWidget(
                            context,
                            background.id,
                        )
                    } else {
                        WidgetInstanceStore.loadBackgroundBitmap(
                            context = context,
                            appWidgetId = appWidgetId,
                            id = background.id,
                        )
                    }
                }.getOrNull()
            if (image != null) {
                return WidgetAppearance(
                    image = image,
                    palette = WidgetPalette.forImage(background.tone),
                    tone = background.tone,
                    scrim = background.scrim,
                )
            }
            return forPaper(context)
        }

        private fun forPaper(context: Context): WidgetAppearance =
            WidgetAppearance(
                image = null,
                palette = WidgetPalette.forPaper(context),
                tone = null,
                scrim = 0,
            )
    }
}

internal fun RemoteViews.applyWidgetBackground(
    appearance: WidgetAppearance,
    imageViewId: Int,
    scrimViewId: Int,
) {
    if (appearance.image == null) {
        setViewVisibility(imageViewId, View.GONE)
        setViewVisibility(scrimViewId, View.GONE)
        setInt(scrimViewId, "setBackgroundColor", 0)
    } else {
        setImageViewBitmap(imageViewId, appearance.image)
        setViewVisibility(imageViewId, View.VISIBLE)
        setInt(scrimViewId, "setBackgroundColor", appearance.scrimColor())
        setViewVisibility(scrimViewId, View.VISIBLE)
    }
}

private fun Int.withAlpha(alpha: Int): Int =
    (alpha.coerceIn(0, 255) shl 24) or (this and 0x00FFFFFF)

internal fun backgroundScrimColor(
    tone: WidgetBackgroundTone,
    scrim: Int,
): Int {
    val rgb =
        if (tone == WidgetBackgroundTone.LIGHT) {
            0x00FFFFFF
        } else {
            0x00000000
        }
    return (scrim.coerceIn(0, 255) shl 24) or rgb
}
