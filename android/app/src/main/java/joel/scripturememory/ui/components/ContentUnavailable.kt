package joel.scripturememory.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

@Composable
fun ContentUnavailable(
    icon: Int,
    title: String,
    description: String,
    modifier: Modifier = Modifier,
    actions: (@Composable () -> Unit)? = null,
) {
    val colors = AppTheme.colors
    Column(
        modifier
            .widthIn(max = 340.dp)
            .padding(horizontal = 32.dp)
            .then(if (actions == null) Modifier.semantics(mergeDescendants = true) {} else Modifier),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        SymbolDisc(icon, Modifier.padding(bottom = 10.dp))
        Text(title, style = AppType.title2, color = colors.label, textAlign = TextAlign.Center)
        Text(description, style = AppType.body, color = colors.secondaryLabel, textAlign = TextAlign.Center)
        if (actions != null) Box(Modifier.padding(top = 10.dp)) { actions() }
    }
}

@Composable
fun SymbolDisc(icon: Int, modifier: Modifier = Modifier) {
    val colors = AppTheme.colors
    Box(modifier.clip(CircleShape).background(colors.fill).padding(20.dp), contentAlignment = Alignment.Center) {
        Icon(icon, size = 26.dp, tint = colors.label)
    }
}
