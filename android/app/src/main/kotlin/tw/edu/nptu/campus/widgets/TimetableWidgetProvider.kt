package tw.edu.nptu.campus.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.util.Log
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R
import kotlin.math.max

class TimetableWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id ->
            runCatching { updateWidget(context, appWidgetManager, id) }
                .onFailure {
                    Log.e(WidgetUpdates.TAG, "課表小工具更新失敗 id=$id", it)
                    runCatching { showError(context, appWidgetManager, id, it) }
                }
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: android.os.Bundle,
    ) {
        runCatching { updateWidget(context, appWidgetManager, appWidgetId) }
            .onFailure {
                Log.e(WidgetUpdates.TAG, "課表小工具更新失敗 id=$appWidgetId", it)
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
        val views = RemoteViews(context.packageName, R.layout.widget_timetable)
        views.removeAllViews(R.id.timetable_rows)
        views.setTextViewText(
            R.id.widget_timetable_empty,
            "${error.javaClass.simpleName}｜課表小工具更新失敗",
        )
        views.setViewVisibility(R.id.widget_timetable_empty, View.VISIBLE)
        manager.updateAppWidget(widgetId, views)
    }

    companion object {
        private const val MAX_COURSES_PER_CELL = 3
        private const val MAX_CELL_LINES = 6

        /** 小工具可用的字級範圍。字級會依小工具高度自動調整，避免文字被裁掉。 */
        private const val BASE_CELL_SP = 10f
        private const val MIN_CELL_SP = 6f
        private const val SP_STEP = 0.5f

        private const val CARD_PADDING_DP = 10f
        private const val PERIOD_COLUMN_DP = 52f
        private const val PERIOD_COLUMN_END_PADDING_DP = 3f
        private const val CELL_PADDING_DP = 2f
        private const val ROW_PADDING_DP = 4f
        private const val DIVIDER_DP = 1f
        private const val HEADER_PADDING_DP = 3f
        private const val EMPTY_PADDING_DP = 8f

        private val labelIds = intArrayOf(
            R.id.day_label_1,
            R.id.day_label_2,
            R.id.day_label_3,
            R.id.day_label_4,
            R.id.day_label_5,
            R.id.day_label_6,
            R.id.day_label_7,
        )
        private val cellIds = intArrayOf(
            R.id.cell_1,
            R.id.cell_2,
            R.id.cell_3,
            R.id.cell_4,
            R.id.cell_5,
            R.id.cell_6,
            R.id.cell_7,
        )
        private val weekdayLabels = arrayOf("一", "二", "三", "四", "五", "六", "日")

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, TimetableWidgetProvider::class.java),
            )
            ids.forEach { updateWidget(context, manager, it) }
        }

        fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_timetable)
            val palette = WidgetPalette.forContext(context, widgetId)
            val raw = WidgetStore.timetableDays(context)
            val days = raw?.let(::parseDays)
            val today = WidgetDates.todayWeekday()

            if (palette.transparent) {
                views.setInt(R.id.widget_card, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_card,
                    "setBackgroundResource",
                    palette.backgroundRes ?: R.drawable.widget_bg_light,
                )
            }
            views.setTextColor(R.id.time_header, palette.secondary)
            for (day in 1..7) {
                val labelId = labelIds[day - 1]
                views.setTextViewText(labelId, weekdayLabels[day - 1])
                views.setTextColor(
                    labelId,
                    if (day == today) palette.accent else palette.text,
                )
            }

            views.removeAllViews(R.id.timetable_rows)
            val rows = buildRows(days)
            if (rows.isEmpty()) {
                views.setTextViewText(
                    R.id.widget_timetable_empty,
                    if (raw == null) "開啟 App 同步課表" else "目前沒有課程",
                )
                views.setTextColor(R.id.widget_timetable_empty, palette.secondary)
                views.setViewVisibility(R.id.widget_timetable_empty, View.VISIBLE)
            } else {
                // 依小工具實際高度挑選字級，讓每一節都完整顯示，不被底部裁掉。
                val fit = fitRows(context, rows, manager, widgetId)
                for (rowData in fit.rows) {
                    views.addView(
                        R.id.timetable_rows,
                        buildRow(context, rowData, palette, fit),
                    )
                }
                if (fit.hiddenRows > 0) {
                    views.setTextViewText(
                        R.id.widget_timetable_empty,
                        "另有 ${fit.hiddenRows} 節",
                    )
                    views.setTextColor(R.id.widget_timetable_empty, palette.secondary)
                    views.setViewVisibility(R.id.widget_timetable_empty, View.VISIBLE)
                } else {
                    views.setViewVisibility(R.id.widget_timetable_empty, View.GONE)
                }
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
            manager.updateAppWidget(widgetId, views)
        }

        private fun buildRow(
            context: Context,
            rowData: RowData,
            palette: WidgetPalette,
            fit: Fit,
        ): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_timetable_row)
            row.setTextViewText(R.id.row_period, rowData.periodLabel())
            row.setTextColor(R.id.row_period, palette.text)
            row.setTextViewTextSize(R.id.row_period, TypedValue.COMPLEX_UNIT_SP, fit.periodSp)
            row.setTextViewText(R.id.row_time, rowData.timeLabel())
            row.setTextColor(R.id.row_time, palette.secondary)
            row.setTextViewTextSize(R.id.row_time, TypedValue.COMPLEX_UNIT_SP, fit.timeSp)

            for (day in 1..7) {
                val text = cellText(rowData, day) ?: continue
                val cellId = cellIds[day - 1]
                row.setTextViewText(cellId, text)
                row.setTextColor(cellId, palette.text)
                row.setTextViewTextSize(cellId, TypedValue.COMPLEX_UNIT_SP, fit.cellSp)
            }
            return row
        }

        private fun cellText(row: RowData, day: Int): String? {
            val courses = row.courses[day].orEmpty()
            if (courses.isEmpty()) return null
            return buildString {
                for ((index, course) in courses.take(MAX_COURSES_PER_CELL).withIndex()) {
                    if (index > 0) append('\n')
                    append(course.name)
                    if (course.teacher.isNotEmpty()) append('\n').append(course.teacher)
                }
                val remaining = courses.size - MAX_COURSES_PER_CELL
                if (remaining > 0) append("\n+$remaining")
            }
        }

        /**
         * 用與小工具相同的字型設定實際量測每一列的高度，
         * 找出能完整放進小工具的字級；真的放不下時才減少顯示的節次。
         */
        private fun fitRows(
            context: Context,
            rows: List<RowData>,
            manager: AppWidgetManager,
            widgetId: Int,
        ): Fit {
            val (widthDp, heightDp) = WidgetSize.of(context, manager, widgetId)
            val measurer = WidgetMeasurer(context)
            fun px(dp: Float) = measurer.px(dp)

            val cardWidthPx = px(widthDp.toFloat()) - px(CARD_PADDING_DP * 2)
            val periodWidthPx = px(PERIOD_COLUMN_DP) - px(PERIOD_COLUMN_END_PADDING_DP)
            val cellWidthPx = max(
                px(14f),
                (cardWidthPx - px(PERIOD_COLUMN_DP) - px(DIVIDER_DP * 7)) / 7,
            )
            val headerHeightPx = px(HEADER_PADDING_DP) + px(DIVIDER_DP) + max(
                measurer.height("節次", px(PERIOD_COLUMN_DP), 8f),
                measurer.height("一", cellWidthPx, 11f, bold = true),
            )
            val contentHeightPx = px(heightDp.toFloat()) -
                px(CARD_PADDING_DP * 2) - headerHeightPx
            val rowExtraPx = px(ROW_PADDING_DP) + px(DIVIDER_DP)

            fun rowsHeightPx(list: List<RowData>, cellSp: Float): Int = list.sumOf { row ->
                rowHeightPx(measurer, row, cellWidthPx, periodWidthPx, cellSp) + rowExtraPx
            }

            var cellSp = BASE_CELL_SP
            while (cellSp >= MIN_CELL_SP) {
                if (rowsHeightPx(rows, cellSp) <= contentHeightPx) {
                    return Fit(
                        cellSp = cellSp,
                        periodSp = cellSp + 1f,
                        timeSp = max(5f, cellSp - 1f),
                        rows = rows,
                        hiddenRows = 0,
                    )
                }
                cellSp -= SP_STEP
            }

            // 最小字級仍放不下：只顯示放得下的節次，並保留底部提示的高度。
            val hintHeightPx = px(EMPTY_PADDING_DP) +
                measurer.height("另有 9 節", cardWidthPx, 11f)
            val budgetPx = contentHeightPx - hintHeightPx
            var usedPx = 0
            val visible = mutableListOf<RowData>()
            for (row in rows) {
                val heightPx = rowHeightPx(
                    measurer,
                    row,
                    cellWidthPx,
                    periodWidthPx,
                    MIN_CELL_SP,
                ) + rowExtraPx
                if (visible.isNotEmpty() && usedPx + heightPx > budgetPx) break
                usedPx += heightPx
                visible.add(row)
            }
            return Fit(
                cellSp = MIN_CELL_SP,
                periodSp = MIN_CELL_SP + 1f,
                timeSp = max(5f, MIN_CELL_SP - 1f),
                rows = visible,
                hiddenRows = rows.size - visible.size,
            )
        }

        private fun rowHeightPx(
            measurer: WidgetMeasurer,
            row: RowData,
            cellWidthPx: Int,
            periodWidthPx: Int,
            cellSp: Float,
        ): Int {
            val periodHeightPx =
                measurer.height(row.periodLabel(), periodWidthPx, cellSp + 1f, bold = true) +
                    measurer.height(
                        row.timeLabel(),
                        periodWidthPx,
                        max(5f, cellSp - 1f),
                        maxLines = 2,
                        topPaddingDp = 1f,
                        lineSpacingExtraDp = 1f,
                    )
            var cellHeightPx = 0
            for (day in 1..7) {
                val text = cellText(row, day) ?: continue
                cellHeightPx = max(
                    cellHeightPx,
                    measurer.height(
                        text,
                        cellWidthPx,
                        cellSp,
                        maxLines = MAX_CELL_LINES,
                        horizontalPaddingDp = CELL_PADDING_DP,
                    ),
                )
            }
            return max(periodHeightPx, cellHeightPx)
        }

        private fun buildRows(days: Map<Int, List<Course>>?): List<RowData> {
            if (days == null) return emptyList()
            val rows = sortedMapOf<Int, RowData>()
            for (day in 1..7) {
                for (course in days[day].orEmpty()) {
                    val row = rows.getOrPut(course.order) {
                        RowData(
                            order = course.order,
                            code = course.code,
                            start = course.start,
                            end = course.end,
                        )
                    }
                    row.courses.getOrPut(day) { mutableListOf() }.add(course)
                }
            }
            return rows.values.toList()
        }

        private fun parseDays(raw: String): Map<Int, List<Course>> {
            return try {
                val objectValue = JSONObject(raw)
                buildMap {
                    for (day in 1..7) {
                        val array = objectValue.optJSONArray(day.toString())
                            ?: continue
                        val courses = buildList {
                            for (index in 0 until array.length()) {
                                val item = array.optJSONObject(index) ?: continue
                                val name = item.optString("name").trim()
                                if (name.isEmpty()) continue
                                add(
                                    Course(
                                        name = name,
                                        teacher = item.optString("teacher").trim(),
                                        order = item.optInt("order", 99),
                                        code = item.optString("code").trim(),
                                        start = item.optString("start").trim(),
                                        end = item.optString("end").trim(),
                                    ),
                                )
                            }
                        }
                        put(day, courses)
                    }
                }
            } catch (_: Exception) {
                emptyMap()
            }
        }

        private fun openApp(context: Context): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            return PendingIntent.getActivity(
                context,
                102,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}

/** 課表小工具實際採用的字級與要顯示的節次。 */
private data class Fit(
    val cellSp: Float,
    val periodSp: Float,
    val timeSp: Float,
    val rows: List<RowData>,
    val hiddenRows: Int,
)

private data class Course(
    val name: String,
    val teacher: String,
    val order: Int,
    val code: String,
    val start: String,
    val end: String,
)

private data class RowData(
    val order: Int,
    val code: String,
    val start: String,
    val end: String,
    val courses: MutableMap<Int, MutableList<Course>> = mutableMapOf(),
) {
    fun periodLabel(): String {
        val period = if (code.all(Char::isDigit)) {
            code.trimStart('0').ifEmpty { code }
        } else {
            code
        }
        return when {
            period.isEmpty() -> "—"
            code.all(Char::isDigit) -> "第${period}節"
            else -> "${period}節"
        }
    }

    fun timeLabel(): String = listOf(start, end)
        .filter { it.isNotEmpty() }
        .joinToString("\n")
        .ifEmpty { "—" }
}
