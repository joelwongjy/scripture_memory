package joel.scripturememory.ui.components

import androidx.compose.animation.animateColorAsState
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.Pack
import joel.scripturememory.ui.packs.PackCover
import joel.scripturememory.ui.theme.AppMotion
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

data class TabItem(val title: String, val icon: Int, val selectedIcon: Int, val covers: List<Pack> = emptyList())

val TabBarHeight = 58.dp
private const val maxLabelFontScale = 1.3f

@Composable
fun TabBar(tabs: List<TabItem>, selected: Int, onSelect: (Int) -> Unit, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    val density = LocalDensity.current
    val cappedDensity = Density(density.density, density.fontScale.coerceAtMost(maxLabelFontScale))
    Column(modifier.fillMaxWidth().background(colors.chrome)) {
        Divider()
        CompositionLocalProvider(LocalDensity provides cappedDensity) { Row(
            Modifier
                .fillMaxWidth()
                .navigationBarsPadding()
                .height(TabBarHeight)
                .padding(horizontal = 4.dp),
            horizontalArrangement = Arrangement.SpaceEvenly,
            verticalAlignment = Alignment.CenterVertically,
        ) {
            tabs.forEachIndexed { index, tab ->
                val isSelected = index == selected
                val tint by animateColorAsState(
                    if (isSelected) colors.accent else colors.secondaryLabel,
                    AppMotion.control(),
                    label = "tabTint",
                )
                Column(
                    Modifier
                        .weight(1f)
                        .semantics {
                            this.selected = isSelected
                            role = Role.Tab
                        }
                        .pressable(pressedScale = 0.92f) { onSelect(index) }
                        .padding(vertical = 6.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(3.dp),
                ) {
                    if (tab.covers.isNotEmpty()) {
                        CoverIcon(tab.covers.first(), tab.covers.getOrNull(1), tint)
                    } else {
                        Icon(if (isSelected) tab.selectedIcon else tab.icon, size = 24.dp, tint = tint)
                    }
                    Text(tab.title, style = AppType.caption2, color = tint, maxLines = 1)
                }
            }
        } }
    }
}

@Composable
private fun CoverIcon(pack: Pack, next: Pack?, tint: Color) {
    val shape = RoundedCornerShape(3.dp)
    Box(Modifier.size(width = 34.dp, height = 24.dp), contentAlignment = Alignment.Center) {
        val behind = Modifier.offset(x = 3.dp, y = (-1).dp).rotate(10f)
        if (next != null) {
            PackCover(next, behind.width(27.dp), cornerRadius = 3.dp, showsShadow = false)
        } else {
            Box(behind.size(width = 27.dp, height = 17.dp).border(1.5.dp, tint, shape))
        }
        PackCover(
            pack,
            Modifier
                .offset(x = (-2).dp, y = 1.dp)
                .rotate(-4f)
                .width(28.dp)
                .border(AppLayout.hairline, Color.Black.copy(alpha = 0.12f), shape),
            cornerRadius = 3.dp,
            showsShadow = false,
        )
    }
}
