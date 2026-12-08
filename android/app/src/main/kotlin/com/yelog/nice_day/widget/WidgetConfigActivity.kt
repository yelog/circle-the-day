package com.yelog.nice_day.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Typeface
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.CheckBox
import android.widget.LinearLayout
import android.widget.RadioButton
import android.widget.RadioGroup
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.yelog.nice_day.R
import kotlin.math.roundToInt

class WidgetConfigActivity : Activity() {
    private var type: WidgetType? = null
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var mainChoices: RadioGroup? = null
    private var agendaAll: CheckBox? = null
    private var agendaChoices: List<Pair<CheckBox, String>> = emptyList()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        appWidgetId =
            intent.getIntExtra(
                AppWidgetManager.EXTRA_APPWIDGET_ID,
                AppWidgetManager.INVALID_APPWIDGET_ID,
            )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        val manager = AppWidgetManager.getInstance(this)
        val provider = manager.getAppWidgetInfo(appWidgetId)?.provider
        type =
            when (provider?.className) {
                NiceDayWidgetProvider::class.java.name -> WidgetType.MAIN
                AgendaWidgetProvider::class.java.name -> WidgetType.AGENDA
                else -> null
            }
        if (type == null) {
            finish()
            return
        }

        val state = WidgetStore.load(this)
        val instanceConfig = WidgetInstanceStore.load(this, appWidgetId)
        setContentView(buildContent(requireNotNull(type), state, instanceConfig))
    }

    private fun buildContent(
        type: WidgetType,
        state: WidgetState,
        instanceConfig: WidgetInstanceConfig,
    ): View {
        val content =
            LinearLayout(this).apply {
                orientation = LinearLayout.VERTICAL
                setPadding(24.dp(), 20.dp(), 24.dp(), 24.dp())
            }

        content.addView(
            textView(
                text =
                    getString(
                        if (type == WidgetType.MAIN) {
                            R.string.widget_config_main_title
                        } else {
                            R.string.widget_config_agenda_title
                        },
                    ),
                sizeSp = 22f,
                bold = true,
            ),
        )
        content.addView(
            textView(
                text =
                    getString(
                        if (type == WidgetType.MAIN) {
                            R.string.widget_config_main_help
                        } else {
                            R.string.widget_config_agenda_help
                        },
                    ),
                topMarginDp = 8,
            ),
        )

        val events = state.agenda.filter { !it.id.isNullOrBlank() }
        if (type == WidgetType.MAIN) {
            addMainChoices(content, events, instanceConfig.mainItemId)
        } else {
            addAgendaChoices(content, events, instanceConfig.agendaItemIds)
        }

        val buttons =
            LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.END
                setPadding(0, 20.dp(), 0, 0)
            }
        buttons.addView(
            Button(this).apply {
                text = getString(R.string.widget_config_cancel)
                setOnClickListener { finish() }
            },
        )
        buttons.addView(
            Button(this).apply {
                text = getString(R.string.widget_config_save)
                setOnClickListener { save() }
            },
            LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.WRAP_CONTENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                marginStart = 8.dp()
            },
        )
        content.addView(buttons)

        return ScrollView(this).apply {
            isFillViewport = true
            addView(
                content,
                ViewGroup.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
    }

    private fun addMainChoices(
        container: LinearLayout,
        events: List<WidgetConfig>,
        selectedId: String?,
    ) {
        val group =
            RadioGroup(this).apply {
                orientation = RadioGroup.VERTICAL
                setPadding(0, 12.dp(), 0, 0)
            }
        val selectedExists = events.any { it.id == selectedId }
        group.addView(
            radioButton(
                text = getString(R.string.widget_config_follow_home),
                checked = selectedId == null || !selectedExists,
                tag = null,
            ),
        )
        for (event in events) {
            group.addView(
                radioButton(
                    text = eventLabel(event),
                    checked = event.id == selectedId,
                    tag = event.id,
                ),
            )
        }
        mainChoices = group
        container.addView(group)

        if (events.isEmpty()) {
            container.addView(
                textView(
                    text = getString(R.string.widget_config_no_dates),
                    topMarginDp = 12,
                ),
            )
        }
    }

    private fun addAgendaChoices(
        container: LinearLayout,
        events: List<WidgetConfig>,
        selectedIds: List<String>?,
    ) {
        val all =
            CheckBox(this).apply {
                text = getString(R.string.widget_config_all_dates)
                isChecked = selectedIds == null
                setPadding(0, 12.dp(), 0, 4.dp())
            }
        agendaAll = all
        container.addView(all)
        container.addView(
            textView(
                text = getString(R.string.widget_config_all_dates_help),
                sizeSp = 13f,
            ),
        )

        val selected = selectedIds?.toSet().orEmpty()
        val choices =
            events.map { event ->
                CheckBox(this).apply {
                    text = eventLabel(event)
                    tag = event.id
                    isChecked = all.isChecked || event.id in selected
                    isEnabled = !all.isChecked
                    setPadding(0, 4.dp(), 0, 4.dp())
                }
            }
        agendaChoices = choices.map { it to requireNotNull(it.tag as String) }
        choices.forEach(container::addView)
        all.setOnCheckedChangeListener { _, checked ->
            choices.forEach { choice ->
                choice.isEnabled = !checked
                choice.isChecked = checked
            }
        }

        if (events.isEmpty()) {
            container.addView(
                textView(
                    text = getString(R.string.widget_config_no_dates),
                    topMarginDp = 12,
                ),
            )
        }
    }

    private fun save() {
        val widgetType = type ?: return
        val config =
            when (widgetType) {
                WidgetType.MAIN ->
                    WidgetInstanceConfig(
                        mainItemId =
                            mainChoices
                                ?.checkedRadioButtonId
                                ?.takeIf { it != View.NO_ID }
                                ?.let { findViewById<RadioButton>(it)?.tag as? String },
                    )

                WidgetType.AGENDA ->
                    WidgetInstanceConfig(
                        agendaItemIds =
                            if (agendaAll?.isChecked == true) {
                                null
                            } else {
                                agendaChoices
                                    .filter { (choice, _) -> choice.isChecked }
                                    .map { (_, id) -> id }
                                    .takeIf { it.isNotEmpty() }
                            },
                    )
            }

        if (!WidgetInstanceStore.save(this, appWidgetId, config)) {
            Toast.makeText(
                this,
                getString(R.string.widget_config_save_failed),
                Toast.LENGTH_SHORT,
            ).show()
            return
        }

        WidgetRefresh.updateWidget(this, appWidgetId)
        WidgetRefresh.syncSchedule(this)
        setResult(
            RESULT_OK,
            Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId),
        )
        finish()
    }

    private fun radioButton(
        text: String,
        checked: Boolean,
        tag: String?,
    ): RadioButton =
        RadioButton(this).apply {
            id = View.generateViewId()
            this.text = text
            this.tag = tag
            isChecked = checked
            setPadding(0, 4.dp(), 0, 4.dp())
        }

    private fun textView(
        text: String,
        sizeSp: Float = 15f,
        bold: Boolean = false,
        topMarginDp: Int = 0,
    ): TextView =
        TextView(this).apply {
            this.text = text
            textSize = sizeSp
            if (bold) {
                setTypeface(typeface, Typeface.BOLD)
            }
            if (topMarginDp > 0) {
                setPadding(0, topMarginDp.dp(), 0, 0)
            }
        }

    private fun eventLabel(event: WidgetConfig): String {
        val title = event.title.ifBlank { event.kind.wireName }
        val date =
            event.date?.chineseLabel()
                ?: event.dates.firstOrNull()?.chineseLabel()
        return if (date == null) title else "$title · $date"
    }

    private fun Int.dp(): Int = (this * resources.displayMetrics.density).roundToInt()

    private enum class WidgetType {
        MAIN,
        AGENDA,
    }
}
