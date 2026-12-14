package tw.edu.nptu.campus.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import java.util.Calendar
import java.util.Locale
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R

class MonthCalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    companion object {
        private val dayIds = intArrayOf(
            R.id.week_day_1,
            R.id.week_day_2,
            R.id.week_day_3,
            R.id.week_day_4,
            R.id.week_day_5,
            R.id.week_day_6,
            R.id.week_day_7,
        )
        private val dotIds = intArrayOf(
            R.id.week_dot_1,
            R.id.week_dot_2,
            R.id.week_dot_3,
            R.id.week_dot_4,
            R.id.week_dot_5,
            R.id.week_dot_6,
            R.id.week_dot_7,
        )
        private val weekdayHeaderIds = intArrayOf(
            R.id.month_weekday_1,
            R.id.month_weekday_2,
            R.id.month_weekday_3,
            R.id.month_weekday_4,
            R.id.month_weekday_5,
            R.id.month_weekday_6,
            R.id.month_weekday_7,
        )

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, MonthCalendarWidgetProvider::class.java),
            )
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_month_calendar)
            val palette = WidgetPalette.forContext(context, widgetId)
            val now = Calendar.getInstance()
            val year = now.get(Calendar.YEAR)
            val month = now.get(Calendar.MONTH)
            val todayKey = WidgetDates.todayKey()
            val todayBackground = todayBackground(palette)
            val todayText = if (palette.transparent) palette.text else palette.onAccent

            if (palette.transparent) {
                views.setInt(R.id.widget_root, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_root,
                    "setBackgroundResource",
                    palette.backgroundRes ?: R.drawable.widget_bg_light,
                )
            }
            views.setTextViewText(R.id.month_title, "$year 年 ${month + 1} 月")
            views.setTextColor(R.id.month_title, palette.text)
            weekdayHeaderIds.forEach {
                views.setTextColor(it, palette.secondary)
            }

            val events = currentMonthEvents(context)
            views.removeAllViews(R.id.month_weeks)
            for (week in 0..5) {
                val row = RemoteViews(
                    context.packageName,
                    R.layout.widget_month_week,
                )
                for (column in 0..6) {
                    val dayId = dayIds[column]
                    val dotId = dotIds[column]
                    val day = week * 7 + column - mondayLeading(year, month) + 1
                    if (day < 1 || day > daysInMonth(year, month)) {
                        row.setTextViewText(dayId, "")
                        row.setTextColor(dayId, palette.text)
                        row.setInt(dayId, "setBackgroundColor", Color.TRANSPARENT)
                        row.setViewVisibility(dotId, View.INVISIBLE)
                        continue
                    }

                    val key = String.format(
                        Locale.TAIWAN,
                        "%04d-%02d-%02d",
                        year,
                        month + 1,
                        day,
                    )
                    val isToday = key == todayKey
                    row.setTextViewText(dayId, day.toString())
                    row.setTextColor(dayId, if (isToday) todayText else palette.text)
                    row.setInt(
                        dayId,
                        "setBackgroundColor",
                        if (isToday) todayBackground else Color.TRANSPARENT,
                    )

                    val hasEvent = events.any { key >= it.firstDay && key <= it.lastDay }
                    row.setTextColor(
                        dotId,
                        if (palette.transparent) palette.text else palette.accent,
                    )
                    row.setViewVisibility(
                        dotId,
                        if (hasEvent) View.VISIBLE else View.INVISIBLE,
                    )
                }
                views.addView(R.id.month_weeks, row)
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
            manager.updateAppWidget(widgetId, views)
        }

        private fun mondayLeading(year: Int, month: Int): Int {
            val first = Calendar.getInstance()
            first.set(year, month, 1)
            return (first.get(Calendar.DAY_OF_WEEK) + 5) % 7
        }

        private fun daysInMonth(year: Int, month: Int): Int {
            val calendar = Calendar.getInstance()
            calendar.set(year, month, 1)
            return calendar.getActualMaximum(Calendar.DAY_OF_MONTH)
        }

        private fun todayBackground(palette: WidgetPalette): Int {
            if (!palette.transparent) return palette.accent
            val red = Color.red(palette.text)
            val green = Color.green(palette.text)
            val blue = Color.blue(palette.text)
            val brightness = (0.299 * red + 0.587 * green + 0.114 * blue) / 255
            return if (brightness > 0.5) {
                Color.argb(180, 0, 0, 0)
            } else {
                Color.argb(220, 255, 255, 255)
            }
        }

        private fun currentMonthEvents(context: Context): List<MonthEvent> {
            val raw = WidgetStore.calendarEvents(context) ?: return emptyList()
            if (WidgetStore.calendarMonth(context) != WidgetDates.currentMonthKey()) {
                return emptyList()
            }
            return try {
                val array = JSONArray(raw)
                buildList {
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        val firstDay = item.optString("firstDay").trim()
                        if (firstDay.isEmpty()) continue
                        add(
                            MonthEvent(
                                firstDay = firstDay,
                                lastDay = item.optString("lastDay").trim()
                                    .ifEmpty { firstDay },
                            ),
                        )
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        private fun openApp(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            return PendingIntent.getActivity(
                context,
                103,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}

private data class MonthEvent(
    val firstDay: String,
    val lastDay: String,
)
