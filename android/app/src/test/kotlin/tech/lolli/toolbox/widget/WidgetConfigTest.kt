package tech.lolli.toolbox.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetConfigTest {
    @Test
    fun metricFromFallsBackToCpuAndFollowingWraps() {
        assertEquals(WidgetMetric.MEMORY, WidgetMetric.from("MEMORY"))
        assertEquals(WidgetMetric.CPU, WidgetMetric.from("UNKNOWN"))
        assertEquals(WidgetMetric.CPU, WidgetMetric.from(null))

        assertEquals(
            listOf(WidgetMetric.DISK, WidgetMetric.NETWORK, WidgetMetric.CPU, WidgetMetric.MEMORY),
            WidgetMetric.DISK.following(4),
        )
        assertTrue(WidgetMetric.CPU.isPercent)
        assertFalse(WidgetMetric.NETWORK.isPercent)
    }

    @Test
    fun formsWidthCountsSupplementaryCodePointsAsSingleGlyph() {
        // U+20000 (CJK Ext-B) and U+1F680 (emoji) are surrogate pairs in UTF-16.
        assertEquals(10f, WidgetForms.width("\uD840\uDC00", 10f, 1f), 0.001f)
        assertEquals(10f, WidgetForms.width("\uD83D\uDE80", 10f, 1f), 0.001f)
        // Bidi isolates, ZWJ, and variation selectors contribute zero width.
        assertEquals(5.6f, WidgetForms.width("\u2066A\u2069", 10f, 1f), 0.001f)
        assertEquals(5.6f, WidgetForms.width("\u2764\uFE0F\u200D", 10f, 1f), 0.001f)
    }
}
