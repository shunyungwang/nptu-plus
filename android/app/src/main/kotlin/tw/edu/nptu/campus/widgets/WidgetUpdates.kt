package tw.edu.nptu.campus.widgets

import android.content.Context
import android.util.Log

/**
 * 更新全部桌面小工具。
 *
 * 每個小工具各自重繪：任何一個出錯都不會讓其他小工具停止更新，
 * 錯誤會寫進 logcat（tag: NptuWidget）。
 */
object WidgetUpdates {
    const val TAG = "NptuWidget"

    fun updateAll(context: Context) {
        runCatching { CalendarWidgetProvider.updateAll(context) }
            .onFailure { Log.e(TAG, "更新「今天」小工具失敗", it) }
        runCatching { TimetableWidgetProvider.updateAll(context) }
            .onFailure { Log.e(TAG, "更新課表小工具失敗", it) }
        runCatching { MonthCalendarWidgetProvider.updateAll(context) }
            .onFailure { Log.e(TAG, "更新月曆小工具失敗", it) }
    }
}
