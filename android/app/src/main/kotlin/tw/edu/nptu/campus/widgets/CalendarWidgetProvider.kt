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
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R
import kotlin.math.max

class CalendarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id ->
            runCatching { updateWidget(context, appWidgetManager, id) }
                .onFailure {
                    Log.e(WidgetUpdates.TAG, "「今天」小工具更新失敗 id=$id", it)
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
                Log.e(WidgetUpdates.TAG, "「今天」小工具更新失敗 id=$appWidgetId", it)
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
        val views = RemoteViews(context.packageName, R.layout.widget_calendar)
        views.removeAllViews(R.id.calendar_events)
        views.setTextViewText(
            R.id.widget_empty,
            "${error.javaClass.simpleName}｜小工具更新失敗",
        )
        views.setViewVisibility(R.id.widget_empty, View.VISIBLE)
        views.setViewVisibility(R.id.calendar_more, View.GONE)
        manager.updateAppWidget(widgetId, views)
    }

    companion object {
        private const val CARD_PADDING_DP = 14f
        private const val EVENTS_PADDING_DP = 4f
        private const val EVENT_ROW_PADDING_DP = 4f
        private const val MORE_PADDING_DP = 4f
        private const val BULLET_SP = 16f
        private const val BASE_TITLE_SP = 12f
        private const val MIN_TITLE_SP = 9f
        private const val MIN_DATE_SP = 8f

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
                views.setInt(R.id.widget_card, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_card,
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
                // 依小工具高度選字級與可顯示的活動數量，避免最後一項被裁掉。
                val fit = fitEvents(context, manager, widgetId, events)
                events.take(fit.count).forEach { event ->
                    views.addView(
                        R.id.calendar_events,
                        eventRow(context, event, palette, fit),
                    )
                }
                val remaining = events.size - fit.count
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
            fit: EventFit,
        ): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_event_row)
            row.setTextViewText(R.id.event_title, event.title)
            row.setTextColor(R.id.event_title, palette.text)
            row.setTextViewTextSize(
                R.id.event_title,
                TypedValue.COMPLEX_UNIT_SP,
                fit.titleSp,
            )
            row.setTextColor(R.id.event_bullet, palette.accent)
            if (event.dateLabel.isBlank()) {
                row.setViewVisibility(R.id.event_date, View.GONE)
            } else {
                row.setTextViewText(R.id.event_date, event.dateLabel)
                row.setTextColor(R.id.event_date, palette.secondary)
                row.setTextViewTextSize(
                    R.id.event_date,
                    TypedValue.COMPLEX_UNIT_SP,
                    fit.dateSp,
                )
                row.setViewVisibility(R.id.event_date, View.VISIBLE)
            }
            return row
        }

        /**
         * 用實際字型量測每筆活動的高度，找出能完整放進小工具的字級；
         * 最小字級仍放不下時，只顯示放得下的筆數，其餘用「還有 N 項」提示。
         */
        private fun fitEvents(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
            events: List<CalendarEvent>,
        ): EventFit {
            val measurer = WidgetMeasurer(context)
            val (widthDp, heightDp) = WidgetSize.of(context, manager, widgetId)
            val contentWidthPx = measurer.px(widthDp.toFloat()) -
                measurer.px(CARD_PADDING_DP * 2)
            val availableHeightPx = measurer.px(heightDp.toFloat()) -
                measurer.px(CARD_PADDING_DP * 2) -
                measurer.px(EVENTS_PADDING_DP) -
                max(
                    measurer.height("今天", contentWidthPx, 14f, bold = true),
                    measurer.height(
                        WidgetDates.todayLabel(),
                        contentWidthPx,
                        11f,
                    ),
                )
            val bulletWidthPx = measurer.width("•", BULLET_SP)
                .coerceAtLeast(measurer.px(6f)) + measurer.px(6f)
            val textWidthPx = (contentWidthPx - bulletWidthPx)
                .coerceAtLeast(measurer.px(24f))
            val moreHeightPx = measurer.px(MORE_PADDING_DP) + measurer.height(
                "還有 1 項，開啟 App 查看",
                contentWidthPx,
                10f,
                maxLines = 2,
            )

            fun rowHeightPx(row: CalendarEvent, titleSp: Float, dateSp: Float): Int {
                val titlePx = measurer.height(
                    row.title,
                    textWidthPx,
                    titleSp,
                    maxLines = 2,
                )
                val datePx = if (row.dateLabel.isBlank()) {
                    0
                } else {
                    measurer.px(1f) + measurer.height(row.dateLabel, textWidthPx, dateSp)
                }
                val bulletPx = measurer.height("•", bulletWidthPx, BULLET_SP)
                return measurer.px(EVENT_ROW_PADDING_DP * 2) + max(bulletPx, titlePx + datePx)
            }

            fun count(limitPx: Int, titleSp: Float, dateSp: Float): Int {
                var usedPx = 0
                var shown = 0
                for (row in events) {
                    val heightPx = rowHeightPx(row, titleSp, dateSp)
                    if (shown > 0 && usedPx + heightPx > limitPx) break
                    usedPx += heightPx
                    shown++
                }
                return shown
            }

            var titleSp = BASE_TITLE_SP
            while (titleSp >= MIN_TITLE_SP) {
                val dateSp = max(MIN_DATE_SP, titleSp - 2f)
                if (count(availableHeightPx, titleSp, dateSp) >= events.size) {
                    return EventFit(titleSp, dateSp, events.size)
                }
                titleSp -= 1f
            }

            val withMore = count(
                availableHeightPx - moreHeightPx,
                MIN_TITLE_SP,
                MIN_DATE_SP,
            )
            return EventFit(MIN_TITLE_SP, MIN_DATE_SP, withMore.coerceAtMost(events.size))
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

/** 「今天」小工具實際採用的字級與可顯示的活動筆數。 */
private data class EventFit(
    val titleSp: Float,
    val dateSp: Float,
    val count: Int,
)
