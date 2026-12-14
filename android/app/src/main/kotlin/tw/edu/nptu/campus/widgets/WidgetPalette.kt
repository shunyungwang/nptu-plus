package tw.edu.nptu.campus.widgets

import android.content.Context
import android.graphics.Color
import kotlin.math.roundToInt
import tw.edu.nptu.campus.R

/** 小工具唯一的顏色來源：純白、OLED 純黑或透明。 */
data class WidgetPalette(
    val backgroundRes: Int?,
    val transparent: Boolean,
    val text: Int,
    val secondary: Int,
    val accent: Int,
    val onAccent: Int,
) {
    companion object {
        fun forContext(context: Context, widgetId: Int): WidgetPalette {
            val theme = WidgetStore.theme(context, widgetId)
            if (theme == WidgetStore.THEME_TRANSPARENT) {
                val text = toneColor(WidgetStore.textTone(context, widgetId))
                return WidgetPalette(
                    backgroundRes = null,
                    transparent = true,
                    text = text,
                    secondary = Color.argb(
                        180,
                        Color.red(text),
                        Color.green(text),
                        Color.blue(text),
                    ),
                    accent = text,
                    onAccent = text,
                )
            }

            val dark = WidgetStore.isDark(context, widgetId)
            return if (dark) {
                WidgetPalette(
                    backgroundRes = R.drawable.widget_bg_dark,
                    transparent = false,
                    text = Color.WHITE,
                    secondary = Color.parseColor("#FFB3B3B3"),
                    accent = Color.parseColor("#FF8AB4F8"),
                    onAccent = Color.BLACK,
                )
            } else {
                WidgetPalette(
                    backgroundRes = R.drawable.widget_bg_light,
                    transparent = false,
                    text = Color.parseColor("#FF111111"),
                    secondary = Color.parseColor("#FF5F6368"),
                    accent = Color.parseColor("#FF1A73E8"),
                    onAccent = Color.WHITE,
                )
            }
        }

        /** 0 = 深色文字、100 = 淺色文字。 */
        fun toneColor(tone: Int): Int {
            val value = (17 + (255 - 17) * (tone.coerceIn(0, 100) / 100f)).roundToInt()
            return Color.rgb(value, value, value)
        }
    }
}
