package joel.scripturememory.ui.settings

import androidx.compose.foundation.Image
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.layout.ContentScale
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.role
import androidx.compose.ui.semantics.selected
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import joel.scripturememory.model.LearningStore
import joel.scripturememory.system.AppIconManager
import joel.scripturememory.system.AppIconOption
import joel.scripturememory.system.HapticEngine
import joel.scripturememory.ui.components.GroupedSection
import joel.scripturememory.ui.components.InlineScreen
import joel.scripturememory.ui.components.LocalBottomBarPadding
import joel.scripturememory.ui.components.LocalNavigator
import joel.scripturememory.ui.components.RowDivider
import joel.scripturememory.ui.components.SelectionMark
import joel.scripturememory.ui.components.Text
import joel.scripturememory.ui.components.ToggleRow
import joel.scripturememory.ui.components.pressable
import joel.scripturememory.ui.components.readableColumn
import joel.scripturememory.ui.theme.AppLayout
import joel.scripturememory.ui.theme.AppTheme
import joel.scripturememory.ui.theme.AppType

@Composable
fun AppIconPickerScreen() {
    val navigator = LocalNavigator.current
    val matchPack = AppIconManager.matchCurrentPack
    val activeIcon = AppIconManager.activeIcon
    val currentTarget = AppIconOption.forPackName(LearningStore.shared.currentVerse?.packName)
    val selectedIcon = if (matchPack) currentTarget else activeIcon

    InlineScreen("App icon", onBack = navigator::pop) {
        Column(
            Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(top = 16.dp, bottom = LocalBottomBarPadding.current + 24.dp),
        ) {
            Column(Modifier.readableColumn().padding(horizontal = AppLayout.screenMargin)) {
                GroupedSection {
                    ToggleRow(
                        title = "Match current pack",
                        checked = matchPack,
                        onCheckedChange = AppIconManager::updateMatchCurrentPack,
                    )
                }

                Spacer(Modifier.height(AppLayout.spacing))
                IconOptionSection("Pouch", AppIconOption.pouchOptions, selectedIcon)
                Spacer(Modifier.height(AppLayout.spacing))
                IconOptionSection("Packs", AppIconOption.coreOptions, selectedIcon)
                Spacer(Modifier.height(AppLayout.spacing))
                IconOptionSection("DEP 242", AppIconOption.depOptions, selectedIcon)
                Spacer(Modifier.height(AppLayout.spacing))
                IconOptionSection("TMS 180", AppIconOption.tms180Options, selectedIcon)
            }
        }
    }
}

@Composable
private fun IconOptionSection(
    title: String,
    options: List<AppIconOption>,
    selectedIcon: AppIconOption,
) {
    val iconShape = RoundedCornerShape(12.dp)
    val borderColor = AppTheme.colors.line

    GroupedSection(title = title) {
        options.forEachIndexed { index, option ->
            if (index > 0) RowDivider(66.dp)
            val isSelected = option == selectedIcon
            Row(
                Modifier
                    .fillMaxWidth()
                    .defaultMinSize(minHeight = 64.dp)
                    .semantics {
                        selected = isSelected
                        role = Role.RadioButton
                    }
                    .pressable(pressedScale = 1f, pressedAlpha = 0.55f) {
                        HapticEngine.light()
                        AppIconManager.select(option)
                    }
                    .padding(vertical = 8.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Image(
                    painter = painterResource(option.previewRes),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = Modifier
                        .size(52.dp)
                        .clip(iconShape)
                        .border(0.5.dp, borderColor, iconShape),
                )
                Spacer(Modifier.width(14.dp))
                Text(
                    option.displayName,
                    Modifier.weight(1f),
                    style = AppType.body,
                    color = AppTheme.colors.label,
                )
                Spacer(Modifier.width(8.dp))
                SelectionMark(isSelected)
            }
        }
    }
}
