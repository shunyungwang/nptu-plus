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
import org.json.JSONObject
import tw.edu.nptu.campus.MainActivity
import tw.edu.nptu.campus.R

class TimetableWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { updateWidget(context, appWidgetManager, it) }
    }

    companion object {
        private const val MAX_COURSES_PER_CELL = 3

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
                views.setInt(R.id.widget_root, "setBackgroundColor", Color.TRANSPARENT)
            } else {
                views.setInt(
                    R.id.widget_root,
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
                views.setViewVisibility(R.id.widget_timetable_empty, View.GONE)
                rows.forEach { rowData ->
                    views.addView(
                        R.id.timetable_rows,
                        buildRow(context, rowData, palette),
                    )
                }
            }

            views.setOnClickPendingIntent(R.id.widget_root, openApp(context))
            manager.updateAppWidget(widgetId, views)
        }

        private fun buildRow(
            context: Context,
            rowData: RowData,
            palette: WidgetPalette,
        ): RemoteViews {
            val row = RemoteViews(context.packageName, R.layout.widget_timetable_row)
            row.setTextViewText(R.id.row_period, rowData.periodLabel())
            row.setTextColor(R.id.row_period, palette.text)
            row.setTextViewText(R.id.row_time, rowData.timeLabel())
            row.setTextColor(R.id.row_time, palette.secondary)

            for (day in 1..7) {
                val courses = rowData.courses[day].orEmpty()
                if (courses.isEmpty()) continue
                val text = buildString {
                    append(
                        courses.take(MAX_COURSES_PER_CELL).joinToString("\n") {
                            if (it.teacher.isEmpty()) {
                                it.name
                            } else {
                                "${it.name}\n${it.teacher}"
                            }
                        },
                    )
                    val remaining = courses.size - MAX_COURSES_PER_CELL
                    if (remaining > 0) append("\n+$remaining")
                }
                row.setTextViewText(cellIds[day - 1], text)
                row.setTextColor(cellIds[day - 1], palette.text)
            }
            return row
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
