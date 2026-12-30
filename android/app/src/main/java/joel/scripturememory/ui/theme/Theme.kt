package joel.scripturememory.ui.theme

import android.app.UiModeManager
import android.os.Build
import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.foundation.text.selection.LocalTextSelectionColors
import androidx.compose.foundation.text.selection.TextSelectionColors
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.runtime.compositionLocalOf
import androidx.compose.runtime.produceState
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext

val LocalAppColors = staticCompositionLocalOf { LightColors }
val LocalContentColor = staticCompositionLocalOf { Color.Unspecified }
internal val LocalIncreasedContrast = compositionLocalOf { false }

object AppTheme {
    val colors: AppColors
        @Composable @ReadOnlyComposable get() = LocalAppColors.current
    val isDark: Boolean
        @Composable @ReadOnlyComposable get() = LocalAppColors.current.isDark
}

@Composable
fun AppTheme(content: @Composable () -> Unit) {
    val strong = increasedContrast()
    val colors = (if (isSystemInDarkTheme()) DarkColors else LightColors).let { if (strong) it.strengthened() else it }
    AppMotion.refresh(LocalContext.current)
    CompositionLocalProvider(
        LocalAppColors provides colors,
        LocalContentColor provides colors.label,
        LocalIncreasedContrast provides strong,
        LocalTextSelectionColors provides TextSelectionColors(colors.accent, colors.accent.copy(alpha = 0.25f)),
        content = content,
    )
}

@Composable
private fun increasedContrast(): Boolean {
    if (Build.VERSION.SDK_INT < 34) return false
    val context = LocalContext.current
    val manager = context.getSystemService(UiModeManager::class.java) ?: return false
    return produceState(manager.contrast > 0f, manager) {
        val listener = UiModeManager.ContrastChangeListener { value = it > 0f }
        manager.addContrastChangeListener(context.mainExecutor, listener)
        awaitDispose { manager.removeContrastChangeListener(listener) }
    }.value
}
