package com.yelog.nice_day.widget

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Typeface
import android.net.Uri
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
import java.io.ByteArrayOutputStream
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import kotlin.math.roundToInt

class WidgetConfigActivity : Activity() {
    private var type: WidgetType? = null
    private var appWidgetId = AppWidgetManager.INVALID_APPWIDGET_ID
    private var mainChoices: RadioGroup? = null
    private var agendaAll: CheckBox? = null
    private var agendaChoices: List<Pair<CheckBox, String>> = emptyList()
    private var backgroundChoices: RadioGroup? = null
    private var backgroundPhotoButton: Button? = null
    private var backgroundPhotoStatus: TextView? = null
    private var originalBackground: WidgetInstanceBackground? = null
    private var pendingPhoto: PreparedWidgetPhoto? = null
    private var processingPhoto = false
    private val photoExecutor: ExecutorService = Executors.newSingleThreadExecutor()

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
        originalBackground = instanceConfig.background
        setContentView(buildContent(requireNotNull(type), state, instanceConfig))
    }

    override fun onDestroy() {
        photoExecutor.shutdownNow()
        super.onDestroy()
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
        addBackgroundChoices(content, instanceConfig.background)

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

    private fun addBackgroundChoices(
        container: LinearLayout,
        selected: WidgetInstanceBackground?,
    ) {
        container.addView(
            textView(
                text = getString(R.string.widget_background_title),
                sizeSp = 18f,
                bold = true,
                topMarginDp = 20,
            ),
        )
        container.addView(
            textView(
                text = getString(R.string.widget_background_help),
                sizeSp = 13f,
                topMarginDp = 4,
            ),
        )

        val selectedTag = backgroundTag(selected)
        val group =
            RadioGroup(this).apply {
                orientation = RadioGroup.VERTICAL
                setPadding(0, 8.dp(), 0, 0)
            }
        for (option in BackgroundOption.entries) {
            group.addView(
                radioButton(
                    text = getString(option.label),
                    checked = option.tag == selectedTag,
                    tag = option.tag,
                ),
            )
        }
        backgroundChoices = group
        container.addView(group)

        backgroundPhotoButton =
            Button(this).apply {
                text = getString(R.string.widget_background_choose_photo)
                setOnClickListener { choosePhoto() }
            }
        container.addView(backgroundPhotoButton)

        backgroundPhotoStatus =
            textView(
                text = photoStatus(selectedTag),
                sizeSp = 13f,
                topMarginDp = 4,
            )
        container.addView(backgroundPhotoStatus)

        group.setOnCheckedChangeListener { _, checkedId ->
            val tag =
                findViewById<RadioButton>(checkedId)
                    ?.tag as? String
            updatePhotoControls(tag)
        }
        updatePhotoControls(selectedTag)
    }

    private fun updatePhotoControls(tag: String?) {
        if (processingPhoto) {
            backgroundPhotoButton?.isEnabled = false
            backgroundPhotoButton?.text =
                getString(R.string.widget_background_photo_processing)
            backgroundPhotoStatus?.text =
                getString(R.string.widget_background_photo_processing)
            return
        }
        val photoSelected = tag == BackgroundOption.PHOTO.tag
        backgroundPhotoButton?.isEnabled = photoSelected
        backgroundPhotoButton?.text =
            getString(
                if (
                    pendingPhoto != null ||
                        (originalBackground as? WidgetInstanceBackground.Image)
                            ?.background
                            ?.let { WidgetBackground.isPhotoId(it.id) } == true
                ) {
                    R.string.widget_background_change_photo
                } else {
                    R.string.widget_background_choose_photo
                },
            )
        backgroundPhotoStatus?.text =
            if (photoSelected) {
                photoStatus(BackgroundOption.PHOTO.tag)
            } else {
                getString(R.string.widget_background_photo_hint)
            }
    }

    private fun photoStatus(tag: String?): String =
        when {
            tag != BackgroundOption.PHOTO.tag ->
                getString(R.string.widget_background_photo_hint)

            pendingPhoto != null ->
                getString(R.string.widget_background_photo_pending)

            (originalBackground as? WidgetInstanceBackground.Image)
                ?.background
                ?.let { WidgetBackground.isPhotoId(it.id) } == true ->
                getString(R.string.widget_background_photo_saved)

            else -> getString(R.string.widget_background_photo_required)
        }

    private fun choosePhoto() {
        val intent =
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        try {
            startActivityForResult(intent, REQUEST_PICK_PHOTO)
        } catch (_: ActivityNotFoundException) {
            Toast.makeText(
                this,
                getString(R.string.widget_background_photo_unavailable),
                Toast.LENGTH_SHORT,
            ).show()
        }
    }

    @Deprecated("Widget configuration targets older launchers")
    override fun onActivityResult(
        requestCode: Int,
        resultCode: Int,
        data: Intent?,
    ) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQUEST_PICK_PHOTO || resultCode != RESULT_OK) return
        val uri = data?.data ?: return
        processingPhoto = true
        updatePhotoControls(checkedBackgroundTag())
        photoExecutor.execute {
            val result =
                runCatching {
                    WidgetInstancePhoto.prepareForPicker(readPickedImage(uri))
                }
            runOnUiThread {
                if (isFinishing || isDestroyed) return@runOnUiThread
                processingPhoto = false
                result
                    .onSuccess { photo ->
                        pendingPhoto = photo
                        selectBackground(BackgroundOption.PHOTO.tag)
                        updatePhotoControls(BackgroundOption.PHOTO.tag)
                    }.onFailure {
                        Toast.makeText(
                            this,
                            getString(R.string.widget_background_photo_invalid),
                            Toast.LENGTH_SHORT,
                        ).show()
                        updatePhotoControls(checkedBackgroundTag())
                    }
            }
        }
    }

    private fun readPickedImage(uri: Uri): ByteArray {
        val declaredLength =
            runCatching {
                contentResolver.openAssetFileDescriptor(uri, "r")?.use { it.length }
            }.getOrNull()
        require(declaredLength == null || declaredLength <= WidgetBackgroundImage.MAX_PICK_BYTES) {
            "Widget photo is too large"
        }
        val input =
            contentResolver.openInputStream(uri)
                ?: throw IllegalArgumentException("Unable to read widget photo")
        input.use { stream ->
            val output = ByteArrayOutputStream()
            val buffer = ByteArray(8 * 1024)
            var total = 0
            while (true) {
                val read = stream.read(buffer)
                if (read < 0) break
                total += read
                require(total <= WidgetBackgroundImage.MAX_PICK_BYTES) {
                    "Widget photo is too large"
                }
                output.write(buffer, 0, read)
            }
            return output.toByteArray()
        }
    }

    private fun selectBackground(tag: String) {
        val group = backgroundChoices ?: return
        for (index in 0 until group.childCount) {
            val choice = group.getChildAt(index) as? RadioButton ?: continue
            if (choice.tag == tag) {
                choice.isChecked = true
                return
            }
        }
    }

    private fun backgroundTag(background: WidgetInstanceBackground?): String =
        when (background) {
            null -> BackgroundOption.FOLLOW.tag
            WidgetInstanceBackground.Paper -> BackgroundOption.PAPER.tag
            is WidgetInstanceBackground.Image ->
                if (WidgetBackground.isPresetId(background.background.id)) {
                    background.background.id
                } else {
                    BackgroundOption.PHOTO.tag
                }
        }

    private fun checkedBackgroundTag(): String? {
        val group = backgroundChoices ?: return null
        val checkedId = group.checkedRadioButtonId
        if (checkedId == View.NO_ID) return null
        return findViewById<RadioButton>(checkedId)?.tag as? String
    }

    private fun selectedBackground(): WidgetInstanceBackground? =
        when (val tag = checkedBackgroundTag()) {
            null, BackgroundOption.FOLLOW.tag -> null
            BackgroundOption.PAPER.tag -> WidgetInstanceBackground.Paper
            BackgroundOption.PHOTO.tag -> {
                val photo =
                    pendingPhoto?.let(WidgetInstancePhoto::background)
                        ?: (originalBackground as? WidgetInstanceBackground.Image)
                            ?.background
                            ?.takeIf {
                                WidgetBackground.isPhotoId(it.id) &&
                                    WidgetInstanceStore.hasBackgroundImage(
                                        this,
                                        appWidgetId,
                                        it.id,
                                    )
                            }
                photo?.let(WidgetInstanceBackground::Image)
            }

            else ->
                WidgetBackgroundPreset
                    .fromId(tag)
                    ?.let { WidgetBackground.fromPreset(it) }
                    ?.let(WidgetInstanceBackground::Image)
        }

    private fun save() {
        val widgetType = type ?: return
        if (
            checkedBackgroundTag() == BackgroundOption.PHOTO.tag &&
                selectedBackground() == null
        ) {
            Toast.makeText(
                this,
                getString(R.string.widget_background_photo_required),
                Toast.LENGTH_SHORT,
            ).show()
            return
        }
        val background = selectedBackground()
        val config =
            when (widgetType) {
                WidgetType.MAIN ->
                    WidgetInstanceConfig(
                        mainItemId =
                            mainChoices
                                ?.checkedRadioButtonId
                                ?.takeIf { it != View.NO_ID }
                                ?.let { findViewById<RadioButton>(it)?.tag as? String },
                        background = background,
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
                        background = background,
                    )
            }

        val photo =
            pendingPhoto?.takeIf { prepared ->
                (background as? WidgetInstanceBackground.Image)
                    ?.background
                    ?.id == prepared.id
            }
        val saved =
            runCatching {
                WidgetInstanceStore.save(this, appWidgetId, config, photo)
            }.getOrDefault(false)
        if (!saved) {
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

    private enum class BackgroundOption(
        val tag: String,
        val label: Int,
    ) {
        FOLLOW("follow", R.string.widget_background_follow_main),
        PAPER("paper", R.string.widget_background_paper),
        MIST(WidgetBackgroundPreset.MIST.id, R.string.widget_background_mist),
        COAST(WidgetBackgroundPreset.COAST.id, R.string.widget_background_coast),
        DUNE(WidgetBackgroundPreset.DUNE.id, R.string.widget_background_dune),
        MOON(WidgetBackgroundPreset.MOON.id, R.string.widget_background_moon),
        PHOTO("photo", R.string.widget_background_photo),
    }

    private enum class WidgetType {
        MAIN,
        AGENDA,
    }

    private companion object {
        const val REQUEST_PICK_PHOTO = 4201
    }
}
