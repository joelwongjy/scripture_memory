package joel.scripturememory.ui.theme

import androidx.compose.runtime.Immutable
import androidx.compose.ui.graphics.Color

@Immutable
data class AppColors(
    val isDark: Boolean,
    val background: Color,
    val panel: Color,
    val panelRaised: Color,
    val chrome: Color,
    val label: Color,
    val secondaryLabel: Color,
    val tertiaryLabel: Color,
    val separator: Color,
    val line: Color,
    val fieldLine: Color,
    val fill: Color,
    val accent: Color,
    val onAccent: Color,
    val green: Color,
    val orange: Color,
    val hard: Color,
    val red: Color,
    val yellow: Color,
    val scrim: Color,
    val shadow: Color,
)

val LightColors = AppColors(
    isDark = false,
    background = Color(0xFFFFFFFF),
    panel = Color(0xFFFFFFFF),
    panelRaised = Color(0xFFFFFFFF),
    chrome = Color(0xFFFFFFFF),
    label = Color(0xFF222222),
    secondaryLabel = Color(0xFF6A6A6A),
    tertiaryLabel = Color(0xFFA3A3A3),
    separator = Color(0xFFEBEBEB),
    line = Color(0xFFDDDDDD),
    fieldLine = Color(0xFF8C8C8C),
    fill = Color(0xFFF2F2F2),
    accent = Color(0xFF222222),
    onAccent = Color(0xFFFFFFFF),
    green = Color(0xFF1E7F4F),
    orange = Color(0xFFE8590C),
    hard = Color(0xFFB4470A),
    red = Color(0xFFC13515),
    yellow = Color(0xFF8A6100),
    scrim = Color(0x66000000),
    shadow = Color(0x24000000),
)

val DarkColors = AppColors(
    isDark = true,
    background = Color(0xFF121212),
    panel = Color(0xFF1F1F1F),
    panelRaised = Color(0xFF2A2A2A),
    chrome = Color(0xFF121212),
    label = Color(0xFFF2F2F2),
    secondaryLabel = Color(0xFFA6A6A6),
    tertiaryLabel = Color(0xFF757575),
    separator = Color(0xFF2E2E2E),
    line = Color(0xFF3D3D3D),
    fieldLine = Color(0xFF757575),
    fill = Color(0xFF2E2E2E),
    accent = Color(0xFFF2F2F2),
    onAccent = Color(0xFF222222),
    green = Color(0xFF5CC48A),
    orange = Color(0xFFFF9248),
    hard = Color(0xFFFF9248),
    red = Color(0xFFF2876E),
    yellow = Color(0xFFF2C14E),
    scrim = Color(0x99000000),
    shadow = Color(0x66000000),
)

internal fun AppColors.strengthened(): AppColors {
    val edge = if (isDark) Color(0xFF9A9A9A) else Color(0xFF767676)
    val grey = if (isDark) Color(0xFFD0D0D0) else Color(0xFF484848)
    return copy(separator = edge, line = edge, fieldLine = grey, secondaryLabel = grey, tertiaryLabel = grey)
}

object PouchInk {
    private fun pick(dark: Boolean, l: Int, d: Int) = Color(if (dark) d else l)

    fun paper(dark: Boolean) = pick(dark, 0xFFF6F5F2.toInt(), 0xFF2E2D2B.toInt())
    fun paperBack(dark: Boolean) = pick(dark, 0xFFECEBE7.toInt(), 0xFF252423.toInt())
    fun paperEdge(dark: Boolean) = pick(dark, 0xFFE3E3E3.toInt(), 0xFF3C3B39.toInt())
    fun title(dark: Boolean) = pick(dark, 0xFF545454.toInt(), 0xFFBDBDB8.toInt())
    fun body(dark: Boolean) = pick(dark, 0xFF242424.toInt(), 0xFFE6E6E0.toInt())
    fun caption(dark: Boolean) = pick(dark, 0xFF4D4D4D.toInt(), 0xFF9E9E99.toInt())
    fun activityInk(dark: Boolean, increasedContrast: Boolean) = when {
        !increasedContrast -> pick(dark, 0xFF334A63.toInt(), 0xFFDBE8F7.toInt())
        dark -> Color.White
        else -> Color.Black
    }
    fun activityFill(dark: Boolean) = pick(dark, 0xFFE0EBF5.toInt(), 0xFF303D4F.toInt())
    val completeFill = Color(0xFF087860)
    fun green(dark: Boolean) = if (dark) Color(0xFF83D0B9) else completeFill
    fun edgeLine(dark: Boolean) = if (dark) Color(0x1AFFFFFF) else Color(0x1A000000)
}
