package tw.edu.nptu.campus.widgets

import java.util.Calendar
import java.util.Locale

object WidgetDates {
    private val weekdays = arrayOf("日", "一", "二", "三", "四", "五", "六")

    fun todayKey(): String {
        val now = Calendar.getInstance()
        return key(now)
    }

    fun currentMonthKey(): String {
        val now = Calendar.getInstance()
        return String.format(
            Locale.TAIWAN,
            "%04d-%02d",
            now.get(Calendar.YEAR),
            now.get(Calendar.MONTH) + 1,
        )
    }

    fun todayLabel(): String {
        val now = Calendar.getInstance()
        val weekday = weekdays[now.get(Calendar.DAY_OF_WEEK) - 1]
        return String.format(
            Locale.TAIWAN,
            "%d月%d日 · 星期%s",
            now.get(Calendar.MONTH) + 1,
            now.get(Calendar.DAY_OF_MONTH),
            weekday,
        )
    }

    /** 1 = 星期一、7 = 星期日。 */
    fun todayWeekday(): Int {
        val day = Calendar.getInstance().get(Calendar.DAY_OF_WEEK)
        return ((day + 5) % 7) + 1
    }

    /** 本週一到本週日的範圍，例如 `12/14 – 12/20`。 */
    fun weekRange(): String {
        val start = Calendar.getInstance()
        val weekday = start.get(Calendar.DAY_OF_WEEK)
        val offset = if (weekday == Calendar.SUNDAY) -6 else Calendar.MONDAY - weekday
        start.add(Calendar.DAY_OF_MONTH, offset)
        val end = start.clone() as Calendar
        end.add(Calendar.DAY_OF_MONTH, 6)
        return String.format(
            Locale.TAIWAN,
            "%d/%d – %d/%d",
            start.get(Calendar.MONTH) + 1,
            start.get(Calendar.DAY_OF_MONTH),
            end.get(Calendar.MONTH) + 1,
            end.get(Calendar.DAY_OF_MONTH),
        )
    }

    private fun key(calendar: Calendar): String = String.format(
        Locale.TAIWAN,
        "%04d-%02d-%02d",
        calendar.get(Calendar.YEAR),
        calendar.get(Calendar.MONTH) + 1,
        calendar.get(Calendar.DAY_OF_MONTH),
    )
}
