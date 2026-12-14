package tw.edu.nptu.campus.widgets

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.res.Configuration
import android.graphics.Paint
import android.graphics.Typeface
import android.text.TextPaint
import kotlin.math.ceil
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * 小工具目前可用的寬高（dp）。
 *
 * Android 會在直向用 MAX_HEIGHT、橫向用 MIN_HEIGHT 回報實際高度，
 * 這裡先取對應方向的值，取不到才退回另一個。
 */
internal object WidgetSize {
    private const val DEFAULT_WIDTH_DP = 280
    private const val DEFAULT_HEIGHT_DP = 220

    fun of(context: Context, manager: AppWidgetManager, widgetId: Int): Pair<Int, Int> {
        val options = manager.getAppWidgetOptions(widgetId)
        val portrait = context.resources.configuration.orientation !=
            Configuration.ORIENTATION_LANDSCAPE
        val width = firstPositive(
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0),
        ) ?: DEFAULT_WIDTH_DP
        val height = firstPositive(
            if (portrait) {
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
            } else {
                options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            },
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0),
            options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0),
        ) ?: DEFAULT_HEIGHT_DP
        return width to height
    }

    private fun firstPositive(vararg values: Int): Int? = values.firstOrNull { it > 0 }
}

/**
 * 用小工具相同的字型設定估算文字高度。
 *
 * 只用 [TextPaint] 計算，不建立任何 View：小工具更新跑在廣播環境，
 * 建立 View 可能失敗，而 Paint 只做字型度量，安全且快很多。
 */
internal class WidgetMeasurer(context: Context) {
    private val density = context.resources.displayMetrics.density
    private val scaledDensity = context.resources.displayMetrics.scaledDensity
    private val paint = TextPaint(Paint.ANTI_ALIAS_FLAG)

    fun px(dp: Float): Int = (dp * density).roundToInt()

    fun height(
        text: String,
        widthPx: Int,
        textSizeSp: Float,
        bold: Boolean = false,
        maxLines: Int = 1,
        horizontalPaddingDp: Float = 0f,
        topPaddingDp: Float = 0f,
        lineSpacingExtraDp: Float = 0f,
    ): Int {
        prepare(textSizeSp, bold)
        val availableWidthPx = (widthPx - px(horizontalPaddingDp) * 2).coerceAtLeast(1)
        val lines = wrappedLineCount(text, availableWidthPx, maxLines)
        val lineHeightPx = paint.fontSpacing + lineSpacingExtraDp * density
        return px(topPaddingDp) + (lines * lineHeightPx).roundToInt()
    }

    fun width(
        text: String,
        textSizeSp: Float,
        bold: Boolean = false,
        horizontalPaddingDp: Float = 0f,
    ): Int {
        prepare(textSizeSp, bold)
        return ceil(paint.measureText(text)).toInt() + px(horizontalPaddingDp) * 2
    }

    private fun prepare(textSizeSp: Float, bold: Boolean) {
        paint.textSize = textSizeSp * scaledDensity
        paint.typeface = if (bold) Typeface.DEFAULT_BOLD else Typeface.DEFAULT
    }

    private fun wrappedLineCount(text: String, availableWidthPx: Int, maxLines: Int): Int {
        val width = availableWidthPx.toFloat()
        var total = 0
        for (paragraph in text.split('\n')) {
            if (paragraph.isEmpty()) {
                total++
                continue
            }
            var rest = paragraph
            while (true) {
                val count = paint.breakText(rest, true, width, null)
                total++
                if (count >= rest.length || total >= maxLines && maxLines > 0) break
                rest = rest.substring(if (count <= 0) 1 else count)
            }
            if (maxLines > 0 && total >= maxLines) break
        }
        return if (maxLines > 0) min(total, maxLines).coerceAtLeast(1) else total.coerceAtLeast(1)
    }
}
