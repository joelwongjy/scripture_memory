package joel.scripturememory.ui.components

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.Pack
import joel.scripturememory.model.Wording
import joel.scripturememory.ui.packs.PackBadge
import joel.scripturememory.ui.packs.fullName
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType
import joel.scripturememory.ui.theme.isAccessibilityTextSize

val packRowInset = 58.dp

@Composable
fun PackRowLabel(
    pack: Pack,
    modifier: Modifier = Modifier,
    title: String? = null,
    showsBadge: Boolean = false,
    detail: String? = null,
    titleLineLimit: Int = 2,
    trailing: (@Composable RowScope.() -> Unit)? = null,
) {
    val colors = AppTheme.colors
    Row(
        modifier,
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(VerseRowMetrics.accessorySpacing),
    ) {
        if (showsBadge && !isAccessibilityTextSize()) PackBadge(pack)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(
                title ?: pack.fullName,
                style = AppType.body.copy(fontWeight = FontWeight.Medium),
                color = colors.label,
                maxLines = if (isAccessibilityTextSize()) Int.MAX_VALUE else titleLineLimit,
            )
            Text(
                detail ?: Wording.verses(pack.verses.size),
                style = VerseRowMetrics.titleStyle,
                color = colors.secondaryLabel,
                maxLines = if (isAccessibilityTextSize()) Int.MAX_VALUE else 1,
            )
        }
        trailing?.invoke(this)
    }
}
