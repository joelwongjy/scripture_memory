package joel.scripturememory.ui.components

import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.rememberScrollState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.compose.ui.semantics.SemanticsActions
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import joel.scripturememory.ui.theme.AppTheme
import org.junit.Assert.assertEquals
import org.junit.Rule
import org.junit.Test

class ReorderableRowsTests {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun rowsMoveWithoutDragging() {
        var keys by mutableStateOf(listOf("Add", "A", "B", "C"))
        compose.setContent {
            AppTheme {
                ReorderableRows(
                    keys = keys,
                    reorder = rememberRowReorder(rememberScrollState()),
                    fixedRows = 1,
                    onMove = { from, to ->
                        val moved = keys.toMutableList()
                        val row = moved.removeAt(from)
                        moved.add(if (to > from) to - 1 else to, row)
                        keys = moved
                    },
                ) { index, handle ->
                    Row {
                        Text(keys[index])
                        if (index > 0) ReorderGrip(handle, keys[index])
                    }
                }
            }
        }

        fun config(name: String) = compose.onNodeWithContentDescription("Reorder $name").fetchSemanticsNode().config
        fun actions(name: String) = config(name)[SemanticsActions.CustomActions]
        fun move(name: String, label: String) {
            val action = actions(name).first { it.label == label }.action
            compose.runOnIdle { action() }
            compose.waitForIdle()
        }

        assertEquals(listOf("Move down"), actions("A").map { it.label })
        assertEquals(listOf("Move up", "Move down"), actions("B").map { it.label })
        assertEquals(listOf("Move up"), actions("C").map { it.label })
        assertEquals("2 of 3", config("B")[SemanticsProperties.StateDescription])

        move("A", "Move down")
        assertEquals(listOf("Add", "B", "A", "C"), keys)
        move("C", "Move up")
        assertEquals(listOf("Add", "B", "C", "A"), keys)
        assertEquals("2 of 3", config("C")[SemanticsProperties.StateDescription])
    }
}
