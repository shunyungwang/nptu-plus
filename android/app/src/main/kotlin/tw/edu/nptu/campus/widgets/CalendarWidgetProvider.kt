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
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R

class CalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    companion object {
        private const val MAX_EVENTS = 4

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, CalendarWidgetProvider::class.java),
            )
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_calendar)
            val palette = WidgetPalette.forContext(context, widgetId)

            if (palette.transparent) {
                views.setInt(R.id.widget_root, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_root,
                    "setBackgroundResource",
                    palette.backgroundRes ?: R.drawable.widget_bg_light,
                )
            }
            views.setTextColor(R.id.widget_title, palette.text)
            views.setTextColor(R.id.widget_date, palette.secondary)
            views.setTextColor(R.id.widget_empty, palette.secondary)
            views.setTextColor(R.id.calendar_more, palette.secondary)
            views.setTextViewText(R.id.widget_date, WidgetDates.todayLabel())
            views.removeAllViews(R.id.calendar_events)

            val raw = WidgetStore.calendarEvents(context)
            val savedMonth = WidgetStore.calendarMonth(context)
            val currentMonth = WidgetDates.currentMonthKey()
            val events = if (raw != null && savedMonth == currentMonth) {
                parseEvents(raw).filter { occursToday(it) }
            } else {
                emptyList()
            }

            val emptyMessage = when {
                raw == null -> "開啟 App 同步行事曆"
                savedMonth != currentMonth -> "開啟 App 更新行事曆"
                else -> "今天沒有活動"
            }

            if (events.isEmpty()) {
                views.setTextViewText(R.id.widget_empty, emptyMessage)
                views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
                views.setViewVisibility(R.id.calendar_more, View.GONE)
            } else {
                views.setViewVisibility(R.id.widget_empty, View.GONE)
                events.take(MAX_EVENTS).forEach { event ->
                    views.addView(
                        R.id.calendar_events,
                        eventRow(context, event, palette),
                    )
                }
                val remaining = events.size - MAX_EVENTS
                if (remaining > 0) {
                    views.setTextViewText(
                        R.id.calendar_more,
                        "還有 $remaining 項，開啟 App 查看",
                    )
                    views.setViewVisibility(R.id.calendar_more, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.calendar_more, View.GONE)
                }
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context, 101))
            manager.updateAppWidget(widgetId, views)
        }

        private fun eventRow(
            context: Context,
            event: CalendarEvent,
            palette: WidgetPalette,
        ): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_event_row)
            row.setTextViewText(R.id.event_title, event.title)
            row.setTextColor(R.id.event_title, palette.text)
            row.setTextColor(R.id.event_bullet, palette.accent)
            if (event.dateLabel.isBlank()) {
                row.setViewVisibility(R.id.event_date, View.GONE)
            } else {
                row.setTextViewText(R.id.event_date, event.dateLabel)
                row.setTextColor(R.id.event_date, palette.secondary)
                row.setViewVisibility(R.id.event_date, View.VISIBLE)
            }
            return row
        }

        private fun parseEvents(raw: String): List<CalendarEvent> {
            return try {
                val array = JSONArray(raw)
                buildList {
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        val title = item.optString("title").trim()
                        val firstDay = item.optString("firstDay").trim()
                        if (title.isEmpty() || firstDay.isEmpty()) continue
                        add(
                            CalendarEvent(
                                title = title,
                                firstDay = firstDay,
                                lastDay = item.optString("lastDay").trim()
                                    .ifEmpty { firstDay },
                                dateLabel = item.optString("dateLabel").trim(),
                            ),
                        )
                    }
                }
            } catch (_: Exception) {
                emptyList()
            }
        }

        private fun occursToday(event: CalendarEvent): Boolean {
            val today = WidgetDates.todayKey()
            return today >= event.firstDay && today <= event.lastDay
        }

        private fun openApp(context: Context, requestCode: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            return PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}

private data class CalendarEvent(
    val title: String,
    val firstDay: String,
    val lastDay: String,
    val dateLabel: String,
)
