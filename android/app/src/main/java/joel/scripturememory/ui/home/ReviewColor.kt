package joel.scripturememory.ui.home

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.graphics.Color
import joel.scripturememory.ui.theme.AppTheme

object ReviewColor {
    val new: Color
        @Composable @ReadOnlyComposable get() = if (AppTheme.isDark) Color(0xFF80B0EB) else Color(0xFF336BB8)
    val learn: Color
        @Composable @ReadOnlyComposable get() = if (AppTheme.isDark) Color(0xFFF2876E) else Color(0xFFC23614)
    val due: Color
        @Composable @ReadOnlyComposable get() = if (AppTheme.isDark) Color(0xFF73C77A) else Color(0xFF007A03)
}
