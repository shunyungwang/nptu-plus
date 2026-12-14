package tw.edu.nptu.campus.widgets

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.view.View
import android.widget.Button
import android.widget.FrameLayout
import android.widget.LinearLayout
import android.widget.RadioGroup
import android.widget.SeekBar
import android.widget.TextView
import tw.edu.nptu.campus.R

/**
 * 長按小工具後開啟的外觀設定。
 *
 * 每個 widgetId 各自保存主題與透明模式的文字深淺，不影響其他小工具。
 */
class WidgetConfigActivity : Activity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    private lateinit var themeGroup: RadioGroup
    private lateinit var toneSection: LinearLayout
    private lateinit var toneSeek: SeekBar
    private lateinit var toneValue: TextView
    private lateinit var previewBox: FrameLayout
    private lateinit var previewText: TextView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)

        widgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }

        setContentView(R.layout.activity_widget_config)
        themeGroup = findViewById(R.id.config_theme_group)
        toneSection = findViewById(R.id.text_tone_section)
        toneSeek = findViewById(R.id.tone_seek)
        toneValue = findViewById(R.id.tone_value)
        previewBox = findViewById(R.id.preview_box)
        previewText = findViewById(R.id.preview_text)

        when (WidgetStore.theme(this, widgetId)) {
            WidgetStore.THEME_LIGHT -> themeGroup.check(R.id.theme_light)
            WidgetStore.THEME_DARK -> themeGroup.check(R.id.theme_dark)
            WidgetStore.THEME_TRANSPARENT -> themeGroup.check(R.id.theme_transparent)
            else -> themeGroup.check(R.id.theme_system)
        }
        toneSeek.progress = WidgetStore.textTone(this, widgetId)

        themeGroup.setOnCheckedChangeListener { _, _ ->
            updateToneVisibility()
            updatePreview()
        }
        toneSeek.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            override fun onProgressChanged(seekBar: SeekBar?, progress: Int, fromUser: Boolean) {
                updatePreview()
            }

            override fun onStartTrackingTouch(seekBar: SeekBar?) = Unit

            override fun onStopTrackingTouch(seekBar: SeekBar?) = Unit
        })

        findViewById<Button>(R.id.cancel_button).setOnClickListener { finish() }
        findViewById<Button>(R.id.save_button).setOnClickListener { save() }

        updateToneVisibility()
        updatePreview()
    }

    private fun selectedTheme(): String = when (themeGroup.checkedRadioButtonId) {
        R.id.theme_light -> WidgetStore.THEME_LIGHT
        R.id.theme_dark -> WidgetStore.THEME_DARK
        R.id.theme_transparent -> WidgetStore.THEME_TRANSPARENT
        else -> WidgetStore.THEME_SYSTEM
    }

    private fun updateToneVisibility() {
        toneSection.visibility =
            if (selectedTheme() == WidgetStore.THEME_TRANSPARENT) View.VISIBLE else View.GONE
    }

    private fun updatePreview() {
        val theme = selectedTheme()
        val dark = when (theme) {
            WidgetStore.THEME_DARK -> true
            WidgetStore.THEME_LIGHT, WidgetStore.THEME_TRANSPARENT -> false
            else -> WidgetStore.systemDark(this)
        }
        val background = when (theme) {
            WidgetStore.THEME_TRANSPARENT -> Color.parseColor("#FF808080")
            WidgetStore.THEME_DARK -> Color.BLACK
            WidgetStore.THEME_LIGHT -> Color.WHITE
            else -> if (dark) Color.BLACK else Color.WHITE
        }
        val text = when (theme) {
            WidgetStore.THEME_TRANSPARENT -> WidgetPalette.toneColor(toneSeek.progress)
            else -> if (dark) Color.WHITE else Color.parseColor("#FF111111")
        }
        previewBox.setBackgroundColor(background)
        previewText.setTextColor(text)
        toneValue.text = if (theme == WidgetStore.THEME_TRANSPARENT) {
            "${toneSeek.progress}%"
        } else {
            ""
        }
    }

    private fun save() {
        WidgetStore.setTheme(this, widgetId, selectedTheme())
        WidgetStore.setTextTone(this, widgetId, toneSeek.progress)
        WidgetUpdates.updateAll(this)
        setResult(
            RESULT_OK,
            Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId),
        )
        finish()
    }
}
