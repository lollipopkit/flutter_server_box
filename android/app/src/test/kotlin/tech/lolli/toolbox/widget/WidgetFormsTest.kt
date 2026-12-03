package tech.lolli.toolbox.widget

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetFormsTest {
    // Sizes a Pixel 8a launcher reported, in dp (portrait).
    private val pixel4x1 = 441f to 118f
    private val pixel2x1 = 212f to 118f
    private val pixel2x2 = 212f to 250f
    private val pixel4x2 = 441f to 250f
    private val pixel4x3 = 441f to 380f

    private val cpu = WidgetContent(
        hero = "23%",
        label = "CPU",
        caption = "CPU",
        meterLabels = listOf("Memory", "Disk", "Network"),
        meterValues = listOf("61%", "48%", "↓1.2m ↑340k"),
        side = listOf("Memory 61%", "Disk 48%"),
    )

    private val network = WidgetContent(
        hero = "123k/s",
        label = "Network",
        caption = "Network · ↑ 340k/s",
        meterLabels = listOf("CPU", "Memory", "Disk"),
        meterValues = listOf("23%", "61%", "48%"),
        side = listOf("CPU 23%", "Memory 61%"),
    )

    private val german = WidgetContent(
        hero = "23%",
        label = "CPU",
        caption = "CPU",
        meterLabels = listOf("Arbeitsspeicher", "Datenträger", "Netzwerk"),
        meterValues = listOf("61%", "48%", "↓1.2m ↑340k"),
        side = listOf("Arbeitsspeicher 61%", "Datenträger 48%"),
    )

    private fun form(size: Pair<Float, Float>, content: WidgetContent = cpu, fontScale: Float = 1f) =
        WidgetForms.formFor(size.first, size.second, fontScale, content)

    @Test
    fun `each size gets the largest layout that fits it`() {
        assertEquals(WidgetForm.TINY, form(pixel4x1))
        assertEquals(WidgetForm.TINY, form(pixel2x1))
        assertEquals(WidgetForm.SMALL, form(pixel2x2))
        assertEquals(WidgetForm.MEDIUM, form(pixel4x2))
        assertEquals(WidgetForm.LARGE, form(pixel4x3))
    }

    @Test
    fun `a smaller grid still gets a layout that fits rather than clips`() {
        // Three meters do not fit 300dp on one line each: the network value
        // goes on two, and the row is taller for it.
        assertTrue(WidgetForms.metersStacked(300f, 1f, cpu))
        assertFalse(WidgetForms.metersStacked(pixel4x2.first, 1f, cpu))
        assertEquals(WidgetForm.MEDIUM, form(300f to 200f))
        assertEquals(WidgetForm.TINY, form(300f to 140f))
    }

    @Test
    fun `a larger font falls back to a more compact layout`() {
        assertEquals(WidgetForm.MEDIUM, form(300f to 200f, fontScale = 1f))
        assertEquals(WidgetForm.SMALL, form(300f to 200f, fontScale = 1.3f))
        assertEquals(WidgetForm.TINY, form(300f to 170f, fontScale = 1.3f))
    }

    @Test
    fun `a wider reading asks for more room than a percentage`() {
        // "123k/s" at 42sp leaves no room for a trend beside it at 260dp.
        assertEquals(WidgetForm.MEDIUM, form(260f to 250f, cpu))
        assertEquals(WidgetForm.SMALL, form(260f to 250f, network))
    }

    @Test
    fun `a narrow widget does not get a layout whose reading it cannot hold`() {
        val full = WidgetContent("100%", "CPU", "CPU", cpu.meterLabels, cpu.meterValues, cpu.side)
        assertEquals(WidgetForm.SMALL, form(110f to 250f, cpu))
        assertEquals(WidgetForm.TINY, form(100f to 250f, full))
        assertEquals(WidgetForm.TINY, form(110f to 250f, network))
    }

    @Test
    fun `a one-row widget sheds detail, then side lines, then its label`() {
        val wide = WidgetForms.tiny(pixel4x1.first, 1f, cpu)
        assertTrue(wide.side)
        assertEquals(WidgetForms.TinyCaption.FULL, wide.caption)

        val narrow = WidgetForms.tiny(pixel2x1.first, 1f, network)
        assertFalse(narrow.side)

        assertEquals(WidgetForms.TinyCaption.NONE, WidgetForms.tiny(110f, 1f, network).caption)
    }

    @Test
    fun `long server name in tiny layout hides side lines without hiding reading label`() {
        val longName = WidgetContent(
            hero = "23%",
            label = "CPU",
            caption = "CPU",
            meterLabels = cpu.meterLabels,
            meterValues = cpu.meterValues,
            side = cpu.side,
            name = "production-web-01",
        )
        assertTrue(WidgetForms.tiny(pixel2x1.first, 1f, cpu).side)
        assertFalse(WidgetForms.tiny(pixel2x1.first, 1f, longName).side)

        // At 150dp, the name ellipsizes on its own row while "23% CPU" still
        // fits on the reading row below it.
        val narrowFit = WidgetForms.tiny(150f, 1f, longName)
        assertFalse(narrowFit.side)
        assertEquals(WidgetForms.TinyCaption.FULL, narrowFit.caption)

        val longNameWithDetail = WidgetContent(
            hero = "64%",
            label = "Memory",
            caption = "Memory · 2.3g / 3.6g",
            meterLabels = cpu.meterLabels,
            meterValues = cpu.meterValues,
            side = cpu.side,
            name = "production-web-01",
        )
        val detailFit = WidgetForms.tiny(150f, 1f, longNameWithDetail)
        assertFalse(detailFit.side)
        assertEquals(WidgetForms.TinyCaption.LABEL, detailFit.caption)
    }

    @Test
    fun `long translated labels need more room than short ones`() {
        assertTrue(WidgetForms.tiny(pixel4x1.first, 1f, cpu).side)
        assertTrue(WidgetForms.tiny(240f, 1f, cpu).side)
        assertFalse(WidgetForms.tiny(240f, 1f, german).side)
    }

    @Test
    fun `dense 4x2 and 2x2 launchers fit cleanly or fall back without clipping`() {
        val cjkMem = WidgetContent(
            hero = "64%",
            label = "内存",
            caption = "内存 · 2.3g / 3.6g",
            meterLabels = listOf("磁盘", "网络", "CPU"),
            meterValues = listOf("42%", "↓120k ↑34k", "19%"),
            side = listOf("磁盘 42%", "CPU 19%"),
            name = "VM-0-16-opencloudos",
        )
        // Standard dense OEM 4x2 (~330x168dp) fits MEDIUM cleanly.
        assertEquals(WidgetForm.MEDIUM, form(330f to 168f, cjkMem))
        // Tighter height (~156dp) falls back to TINY rather than choosing SMALL
        // and clipping its second meter row (s2 + 6dp margin + CJK line height).
        assertEquals(WidgetForm.TINY, form(330f to 156f, cjkMem))
        // With larger system font scale (1.15x), 330x168dp avoids clipping.
        assertEquals(WidgetForm.TINY, form(330f to 168f, cjkMem, fontScale = 1.15f))

        // Narrow 2x2 boundary around smallHeight (~160.4dp at 1x).
        assertEquals(WidgetForm.SMALL, form(212f to 161f, cjkMem))
        assertEquals(WidgetForm.TINY, form(212f to 159f, cjkMem))
    }

    @Test
    fun `large layout accounts for equal 1-to-1 row weights at large font scale`() {
        // At 1.5x font scale, hero row (105.05dp) needs more height than second
        // trend (94.3dp); with equal 1:1 weights each slot must hold 105.05dp
        // (largeHeight ~364.4dp, whereas a naive sum would allow ~353.7dp and clip).
        assertEquals(WidgetForm.MEDIUM, form(441f to 360f, cpu, fontScale = 1.5f))
        assertEquals(WidgetForm.LARGE, form(441f to 366f, cpu, fontScale = 1.5f))
    }

    @Test
    fun `chart boxes respect caption cap and large equal-weight slots`() {
        val longCaption = WidgetContent(
            hero = "64%",
            label = "Memory",
            caption = "Memory · 12.3g / 16.0g",
            meterLabels = listOf("Disk", "Network", "CPU"),
            meterValues = listOf("42%", "↓120k ↑34k", "19%"),
            side = listOf("Disk 42%", "CPU 19%"),
        )
        // Even with a long caption on a tight MEDIUM width, hero chart keeps >= 100dp.
        val (heroW, heroH) = WidgetForms.heroChartBox(WidgetForm.MEDIUM, 240f, 190f, 1f, longCaption)
        assertTrue(heroW >= 100f)
        assertTrue(heroH >= 40f)

        // In LARGE, hero chart is taller than second chart because second's slot
        // also contains its 12sp header + 6dp gap.
        val (_, largeHeroH) = WidgetForms.heroChartBox(WidgetForm.LARGE, 441f, 380f, 1f, cpu)
        val (secondW, secondH) = WidgetForms.secondChartBox(441f, 380f, 1f, cpu)
        assertEquals(441f - 32f, secondW, 0.01f)
        assertTrue(largeHeroH > secondH)
        assertTrue(secondH >= 64f)
    }
}
