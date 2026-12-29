package joel.scripturememory.ui.theme

import androidx.compose.ui.unit.dp
import joel.scripturememory.model.StudyWindow

object AppLayout {
    val screenMargin = 16.dp
    val spacing = 16.dp
    val cornerRadius = 24.dp
    val boxRadius = 12.dp
    val cardRadius = 10.dp
    val panelPadding = 16.dp
    val panelRowPadding = 14.dp
    val cardPadding = 20.dp
    val readableWidth = 640.dp
    val studyColumnWidth = 592.dp
    val shortStudyHeight = StudyWindow.shortHeight.dp
    const val cardAspect = 5f / 3f
    val hairline = 0.5.dp
    val outline = 1.dp
    val minTapTarget = 48.dp
}

object StudyControlMetrics {
    val buttonSize = 48.dp
    val rowSpacing = 10.dp
}
