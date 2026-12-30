package joel.scripturememory.ui.onboarding

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import joel.scripturememory.R
import joel.scripturememory.model.BibleVersion
import joel.scripturememory.ui.components.Icon
import joel.scripturememory.ui.components.PrimaryButton
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.home.PackFan
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

private val columnWidth = 520.dp

@Composable
fun WelcomeScreen(onContinue: () -> Unit) {
    val colors = AppTheme.colors
    val heroPacks = remember { BibleVersion.saved().packs.let { packs -> listOf(1, 3, 0).mapNotNull(packs::getOrNull) } }
    Column(Modifier.fillMaxSize().background(colors.background).statusBarsPadding().navigationBarsPadding()) {
        BoxWithConstraints(Modifier.weight(1f).fillMaxWidth()) {
            val viewport = maxHeight
            Box(Modifier.fillMaxSize().verticalScroll(rememberScrollState())) {
                Column(
                    Modifier.readableColumn(columnWidth).heightIn(min = viewport),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.Center,
                ) {
                    PackFan(heroPacks, Modifier.padding(top = 32.dp, bottom = 40.dp), width = 170.dp)
                    Text(
                        "Welcome to\nScripture Memory",
                        Modifier
                            .padding(horizontal = 24.dp)
                            .padding(bottom = 44.dp)
                            .semantics { heading() },
                        style = AppType.largeTitle,
                        color = colors.label,
                        textAlign = TextAlign.Center,
                    )
                    Column(
                        Modifier.padding(horizontal = 30.dp).padding(bottom = 24.dp),
                        verticalArrangement = Arrangement.spacedBy(30.dp),
                    ) {
                        FeatureRow(
                            R.drawable.ic_book_open_fill,
                            "Learn verse by verse",
                            "One verse at a time, in order, at your own pace.",
                        )
                        FeatureRow(
                            R.drawable.ic_arrows_clockwise,
                            "Review regularly",
                            "Verses come back when it's time to review them.",
                        )
                        FeatureRow(
                            R.drawable.ic_users_fill,
                            "Test each other",
                            "Draw random verses together, or prepare for the Scripture Memory Contest.",
                        )
                    }
                }
            }
        }
        Box(
            Modifier
                .readableColumn(columnWidth)
                .padding(horizontal = AppLayout.screenMargin)
                .padding(top = 12.dp, bottom = 8.dp),
        ) {
            PrimaryButton("Continue", onClick = onContinue)
        }
    }
}

@Composable
private fun FeatureRow(icon: Int, title: String, subtitle: String) {
    val colors = AppTheme.colors
    Row(
        Modifier.fillMaxWidth().semantics(mergeDescendants = true) {},
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(16.dp),
    ) {
        Box(Modifier.width(42.dp), contentAlignment = Alignment.Center) {
            Icon(icon, size = 28.dp, tint = colors.label)
        }
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, style = AppType.headline, color = colors.label)
            Text(subtitle, style = AppType.subheadline, color = colors.secondaryLabel)
        }
    }
}
