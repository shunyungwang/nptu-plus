package tw.edu.nptu.campus.widgets

import android.content.Context
import android.content.res.Configuration

/**
 * 小工具的原生資料快取與每個小工具的外觀設定。
 *
 * Flutter 只寫入行事曆與課表資料；外觀由長按小工具開啟的設定畫面處理。
 */
object WidgetStore {
    private const val PREFS = "nptu_widgets"
    private const val KEY_LEGACY_THEME = "theme"
    private const val KEY_CALENDAR_MONTH = "calendar_month"
    private const val KEY_CALENDAR_EVENTS = "calendar_events"
    private const val KEY_TIMETABLE_DAYS = "timetable_days"
    private const val DEFAULT_TEXT_TONE = 80

    const val THEME_SYSTEM = "system"
    const val THEME_LIGHT = "light"
    const val THEME_DARK = "dark"
    const val THEME_TRANSPARENT = "transparent"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    private fun themeKey(widgetId: Int) = "theme_$widgetId"
    private fun textToneKey(widgetId: Int) = "text_tone_$widgetId"

    fun theme(context: Context, widgetId: Int): String {
        val stored = prefs(context).getString(themeKey(widgetId), null)
            ?: prefs(context).getString(KEY_LEGACY_THEME, null)
        return normalizeTheme(stored)
    }

    fun setTheme(context: Context, widgetId: Int, value: String) {
        prefs(context).edit()
            .putString(themeKey(widgetId), normalizeTheme(value))
            .apply()
    }

    fun textTone(context: Context, widgetId: Int): Int =
        prefs(context).getInt(textToneKey(widgetId), DEFAULT_TEXT_TONE)
            .coerceIn(0, 100)

    fun setTextTone(context: Context, widgetId: Int, value: Int) {
        prefs(context).edit()
            .putInt(textToneKey(widgetId), value.coerceIn(0, 100))
            .apply()
    }

    fun isDark(context: Context, widgetId: Int): Boolean =
        when (theme(context, widgetId)) {
            THEME_DARK -> true
            THEME_LIGHT, THEME_TRANSPARENT -> false
            else -> systemDark(context)
        }

    fun systemDark(context: Context): Boolean {
        val mode = context.resources.configuration.uiMode and
            Configuration.UI_MODE_NIGHT_MASK
        return mode == Configuration.UI_MODE_NIGHT_YES
    }

    fun saveCalendar(context: Context, month: String, eventsJson: String) {
        prefs(context).edit()
            .putString(KEY_CALENDAR_MONTH, month)
            .putString(KEY_CALENDAR_EVENTS, eventsJson)
            .apply()
    }

    fun calendarMonth(context: Context): String? =
        prefs(context).getString(KEY_CALENDAR_MONTH, null)

    fun calendarEvents(context: Context): String? =
        prefs(context).getString(KEY_CALENDAR_EVENTS, null)

    fun saveTimetable(context: Context, daysJson: String) {
        prefs(context).edit().putString(KEY_TIMETABLE_DAYS, daysJson).apply()
    }

    fun clearTimetable(context: Context) {
        prefs(context).edit().remove(KEY_TIMETABLE_DAYS).apply()
    }

    fun timetableDays(context: Context): String? =
        prefs(context).getString(KEY_TIMETABLE_DAYS, null)

    private fun normalizeTheme(value: String?): String = when (value) {
        THEME_LIGHT -> THEME_LIGHT
        THEME_DARK -> THEME_DARK
        THEME_TRANSPARENT -> THEME_TRANSPARENT
        else -> THEME_SYSTEM
    }
}
