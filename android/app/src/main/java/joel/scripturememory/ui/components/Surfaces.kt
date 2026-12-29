package joel.scripturememory.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.animation.core.animateDpAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.dropShadow
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Shape
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.packs.ShadowRadiusScale
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppTheme

val CardShape = RoundedCornerShape(AppLayout.cornerRadius)
val BoxShape = RoundedCornerShape(AppLayout.boxRadius)
val PaperShape = RoundedCornerShape(2.dp)

@Composable
fun Modifier.outlined(shape: Shape = BoxShape): Modifier =
    clip(shape).background(AppTheme.colors.background).border(AppLayout.outline, AppTheme.colors.line, shape)

@Composable
fun Modifier.floatingCard(shape: Shape = CardShape): Modifier {
    val colors = AppTheme.colors
    val lifted = if (colors.isDark) {
        Modifier
    } else {
        Modifier.dropShadow(shape) {
            radius = 10.dp.toPx() * ShadowRadiusScale
            color = Color.Black
            alpha = 0.2f
            offset = Offset(0f, 6.dp.toPx())
        }
    }
    val edge = if (colors.isDark) Modifier.border(AppLayout.outline, colors.line, shape) else Modifier
    return then(lifted).clip(shape).background(colors.panel).then(edge)
}

@Composable
fun Modifier.fieldBox(isFocused: Boolean, isWrong: Boolean = false): Modifier {
    val colors = AppTheme.colors
    val edge by animateColorAsState(
        when {
            isWrong -> colors.red
            isFocused -> colors.label
            else -> colors.fieldLine
        },
        AppMotion.repeated(),
        label = "fieldEdge",
    )
    val width by animateDpAsState(if (isFocused || isWrong) 2.dp else AppLayout.outline, AppMotion.repeated(), label = "fieldWidth")
    return clip(BoxShape).background(colors.background).border(width, edge, BoxShape)
}

fun Modifier.readableColumn(maxWidth: Dp = AppLayout.readableWidth): Modifier =
    fillMaxWidth().wrapContentWidth(Alignment.CenterHorizontally).widthIn(max = maxWidth)

@Composable
fun Divider(modifier: Modifier = Modifier, color: Color = AppTheme.colors.separator) {
    Box(modifier.fillMaxWidth().height(AppLayout.outline).background(color))
}

@Composable
fun Modifier.softShadow(shape: Shape, elevation: Dp = 10.dp): Modifier =
    shadow(
        elevation = elevation,
        shape = shape,
        clip = false,
        ambientColor = AppTheme.colors.shadow,
        spotColor = AppTheme.colors.shadow,
    )

@Composable
fun Modifier.hairlineBorder(shape: Shape): Modifier =
    border(AppLayout.outline, AppTheme.colors.line, shape)
