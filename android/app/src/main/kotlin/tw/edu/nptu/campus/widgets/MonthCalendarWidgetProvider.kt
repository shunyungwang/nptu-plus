package tw.edu.nptu.campus.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import java.util.Calendar
import java.util.Locale
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R
import kotlin.math.max
import kotlin.math.roundToInt

class MonthCalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id ->
            runCatching { updateWidget(context, appWidgetManager, id) }
                .onFailure {
                    Log.e(WidgetUpdates.TAG, "月曆小工具更新失敗 id=$id", it)
                    runCatching { showError(context, appWidgetManager, id, it) }
                }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        runCatching { updateWidget(context, appWidgetManager, appWidgetId) }
            .onFailure {
                Log.e(WidgetUpdates.TAG, "月曆小工具更新失敗 id=$appWidgetId", it)
                runCatching { showError(context, appWidgetManager, appWidgetId, it) }
            }
    }

    /** 更新失敗時至少把原因顯示在小工具上，避免畫面一片空白。 */
    private fun showError(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        error: Throwable,
    ) {
        val views = RemoteViews(context.packageName, R.layout.widget_month_calendar)
        views.setTextViewText(
            R.id.month_events_empty,
            "${error.javaClass.simpleName}｜小工具更新失敗",
        )
        views.setViewVisibility(R.id.month_events_empty, View.VISIBLE)
        views.setViewVisibility(R.id.month_events_more, View.GONE)
        manager.updateAppWidget(widgetId, views)
    }

    companion object {
        private const val CARD_PADDING_DP = 8f
        private const val HEADER_PADDING_DP = 2f
        private const val EVENT_ROW_PADDING_DP = 4f
        private const val MORE_PADDING_DP = 2f
        private const val BULLET_SP = 11f
        private const val EVENT_TITLE_SP = 9f

        /** 日曆格子在版面上的 weight（右側活動欄是 1）。 */
        private const val GRID_WEIGHT = 1.35f

        private val weekRowIds = intArrayOf(
            R.id.month_week_1,
            R.id.month_week_2,
            R.id.month_week_3,
            R.id.month_week_4,
            R.id.month_week_5,
            R.id.month_week_6,
        )
        private val dayIds = intArrayOf(
            R.id.week_1_day_1, R.id.week_1_day_2, R.id.week_1_day_3,
            R.id.week_1_day_4, R.id.week_1_day_5, R.id.week_1_day_6,
            R.id.week_1_day_7,
            R.id.week_2_day_1, R.id.week_2_day_2, R.id.week_2_day_3,
            R.id.week_2_day_4, R.id.week_2_day_5, R.id.week_2_day_6,
            R.id.week_2_day_7,
            R.id.week_3_day_1, R.id.week_3_day_2, R.id.week_3_day_3,
            R.id.week_3_day_4, R.id.week_3_day_5, R.id.week_3_day_6,
            R.id.week_3_day_7,
            R.id.week_4_day_1, R.id.week_4_day_2, R.id.week_4_day_3,
            R.id.week_4_day_4, R.id.week_4_day_5, R.id.week_4_day_6,
            R.id.week_4_day_7,
            R.id.week_5_day_1, R.id.week_5_day_2, R.id.week_5_day_3,
            R.id.week_5_day_4, R.id.week_5_day_5, R.id.week_5_day_6,
            R.id.week_5_day_7,
            R.id.week_6_day_1, R.id.week_6_day_2, R.id.week_6_day_3,
            R.id.week_6_day_4, R.id.week_6_day_5, R.id.week_6_day_6,
            R.id.week_6_day_7,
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
                views.setInt(R.id.widget_card, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_card,
                    "setBackgroundResource",
                    palette.backgroundRes ?: R.drawable.widget_bg_light,
                )
            }

            weekdayHeaderIds.forEachIndexed { index, id ->
                views.setTextColor(
                    id,
                    if (index == 0 || index == 6) palette.accent else palette.secondary,
                )
            }
            views.setTextViewText(
                R.id.month_selected_date,
                String.format(
                    Locale.TAIWAN,
                    "%d月%d日",
                    month + 1,
                    now.get(Calendar.DAY_OF_MONTH),
                ),
            )
            views.setTextColor(R.id.month_selected_date, palette.text)

            val raw = WidgetStore.calendarEvents(context)
            val savedMonth = WidgetStore.calendarMonth(context)
            val currentMonth = WidgetDates.currentMonthKey()
            val ready = raw != null && savedMonth == currentMonth
            val events = if (ready) parseEvents(raw) else emptyList()

            val leading = sundayLeading(year, month)
            val days = daysInMonth(year, month)
            val weekCount = (leading + days + 6) / 7
            for (week in 0 until 6) {
                val rowId = weekRowIds[week]
                if (week >= weekCount) {
                    views.setViewVisibility(rowId, View.GONE)
                    continue
                }
                views.setViewVisibility(rowId, View.VISIBLE)
                for (column in 0..6) {
                    val dayId = dayIds[week * 7 + column]
                    val day = week * 7 + column - leading + 1
                    if (day < 1 || day > days) {
                        views.setTextViewText(dayId, "")
                        views.setInt(dayId, "setBackgroundColor", Color.TRANSPARENT)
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
                    views.setTextViewText(dayId, day.toString())
                    views.setTextColor(dayId, if (isToday) todayText else palette.text)
                    views.setInt(
                        dayId,
                        "setBackgroundColor",
                        if (isToday) todayBackground else Color.TRANSPARENT,
                    )
                }
            }

            val todayEvents = events.filter {
                todayKey >= it.firstDay && todayKey <= it.lastDay
            }
            views.removeAllViews(R.id.month_events)
            if (todayEvents.isEmpty()) {
                views.setTextViewText(
                    R.id.month_events_empty,
                    when {
                        raw == null -> "開啟 App 同步行事曆"
                        savedMonth != currentMonth -> "開啟 App 更新行事曆"
                        else -> "本日無活動"
                    },
                )
                views.setTextColor(R.id.month_events_empty, palette.secondary)
                views.setViewVisibility(R.id.month_events_empty, View.VISIBLE)
                views.setViewVisibility(R.id.month_events_more, View.GONE)
            } else {
                views.setViewVisibility(R.id.month_events_empty, View.GONE)
                // 依小工具高度決定可顯示的活動筆數，避免文字被底部裁掉。
                val visibleCount = fitEventCount(context, manager, widgetId, todayEvents)
                todayEvents.take(visibleCount).forEach { event ->
                    views.addView(
                        R.id.month_events,
                        eventRow(context, event, palette),
                    )
                }
                val remaining = todayEvents.size - visibleCount
                if (remaining > 0) {
                    views.setTextViewText(
                        R.id.month_events_more,
                        "還有 $remaining 項",
                    )
                    views.setTextColor(R.id.month_events_more, palette.secondary)
                    views.setViewVisibility(R.id.month_events_more, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.month_events_more, View.GONE)
                }
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
            manager.updateAppWidget(widgetId, views)
        }

        private fun eventRow(
            context: Context,
            event: MonthEvent,
            palette: WidgetPalette,
        ): RemoteViews {
            val row = RemoteViews(
                context.packageName,
                R.layout.widget_month_event_row,
            )
            row.setTextViewText(R.id.month_event_title, event.title)
            row.setTextColor(R.id.month_event_title, palette.text)
            row.setTextColor(R.id.month_event_bullet, palette.accent)
            return row
        }

        /**
         * 用實際字型量測右側活動欄，算出不需要裁切就能顯示的筆數。
         */
        private fun fitEventCount(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
            events: List<MonthEvent>,
        ): Int {
            val measurer = WidgetMeasurer(context)
            val (widthDp, heightDp) = WidgetSize.of(context, manager, widgetId)
            val contentWidthPx = measurer.px(widthDp.toFloat()) -
                measurer.px(CARD_PADDING_DP * 2)
            val contentHeightPx = measurer.px(heightDp.toFloat()) -
                measurer.px(CARD_PADDING_DP * 2)
            val headerHeightPx = measurer.px(HEADER_PADDING_DP) + max(
                measurer.height("日", measurer.px(24f), 8f),
                measurer.height("12月14日", measurer.px(80f), 12f, bold = true),
            )
            val eventsHeightPx = contentHeightPx - headerHeightPx
            val rightWidthPx = (contentWidthPx / (GRID_WEIGHT + 1f)).roundToInt() -
                measurer.px(CARD_PADDING_DP)
            val bulletWidthPx = measurer.width("•", BULLET_SP)
                .coerceAtLeast(measurer.px(5f)) + measurer.px(4f)
            val titleWidthPx = (rightWidthPx - bulletWidthPx)
                .coerceAtLeast(measurer.px(16f))
            val moreHeightPx = measurer.px(MORE_PADDING_DP) +
                measurer.height("還有 1 項", rightWidthPx, 8f)

            fun rowHeightPx(event: MonthEvent): Int = measurer.px(EVENT_ROW_PADDING_DP) + max(
                measurer.height("•", bulletWidthPx, BULLET_SP),
                measurer.height(event.title, titleWidthPx, EVENT_TITLE_SP, maxLines = 2),
            )

            fun count(limitPx: Int): Int {
                var usedPx = 0
                var shown = 0
                for (event in events) {
                    val heightPx = rowHeightPx(event)
                    if (shown > 0 && usedPx + heightPx > limitPx) break
                    usedPx += heightPx
                    shown++
                }
                return shown
            }

            val all = count(eventsHeightPx)
            if (all >= events.size) return events.size
            return count(eventsHeightPx - moreHeightPx).coerceAtMost(events.size)
        }

        private fun sundayLeading(year: Int, month: Int): Int {
            val first = Calendar.getInstance()
            first.set(year, month, 1)
            return first.get(Calendar.DAY_OF_WEEK) - 1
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

        private fun parseEvents(raw: String): List<MonthEvent> {
            return try {
                val array = JSONArray(raw)
                buildList {
                    for (index in 0 until array.length()) {
                        val item = array.optJSONObject(index) ?: continue
                        val title = item.optString("title").trim()
                        val firstDay = item.optString("firstDay").trim()
                        if (title.isEmpty() || firstDay.isEmpty()) continue
                        add(
                            MonthEvent(
                                title = title,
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
    val title: String,
    val firstDay: String,
    val lastDay: String,
)
