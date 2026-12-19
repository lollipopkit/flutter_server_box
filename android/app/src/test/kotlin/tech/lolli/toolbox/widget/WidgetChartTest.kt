package tech.lolli.toolbox.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetChartTest {
    @Test
    fun prepareSeriesFiltersNonFinitePointsAndAlignsSecondary() {
        val series = WidgetChart.prepareSeries(
            values = listOf(1.0, Double.NaN, Double.POSITIVE_INFINITY, 3.0, 4.0),
            secondary = listOf(0.5, 1.0, 2.0, Double.NEGATIVE_INFINITY, 2.0),
            isPercent = false,
        )
        assertNotNull(series)
        assertEquals(listOf(1.0, 4.0), series!!.values)
        assertEquals(listOf(0.5, 2.0), series.secondary)
        assertEquals(4.0 * 1.15, series.ceiling, 0.001)
    }

    @Test
    fun prepareSeriesIgnoresMismatchedSecondaryAndDropsShortSeries() {
        val mismatched = WidgetChart.prepareSeries(
            values = listOf(2.0, 3.0, 4.0),
            secondary = listOf(1.0, 2.0),
            isPercent = true,
        )
        assertNotNull(mismatched)
        assertTrue(mismatched!!.secondary.isEmpty())
        assertEquals(5.0, mismatched.ceiling, 0.001)

        assertNull(
            WidgetChart.prepareSeries(
                values = listOf(1.0, Double.NaN, Double.POSITIVE_INFINITY),
                secondary = emptyList(),
                isPercent = true,
            ),
        )
    }

    @Test
    fun plotBoundsRejectsZeroOrNegativeDrawableArea() {
        assertNull(WidgetChart.plotBounds(width = 4, height = 10, inset = 2f))
        assertNull(WidgetChart.plotBounds(width = 10, height = 4, inset = 2.5f))
        assertNull(WidgetChart.plotBounds(width = 10, height = 10, inset = Float.NaN))
        val bounds = WidgetChart.plotBounds(width = 20, height = 10, inset = 2f)
        assertNotNull(bounds)
        assertEquals(16f, bounds!!.width, 0.001f)
        assertEquals(6f, bounds.height, 0.001f)
    }

    @Test
    fun prepareSeriesClampsMaxDoubleCeilingWithoutOverflow() {
        val series = WidgetChart.prepareSeries(
            values = listOf(Double.MAX_VALUE, Double.MAX_VALUE / 2),
            secondary = emptyList(),
            isPercent = false,
        )
        assertNotNull(series)
        assertTrue(series!!.ceiling.isFinite())
        assertEquals(Double.MAX_VALUE, series.ceiling, 0.0)
    }
}
