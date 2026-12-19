package tech.lolli.toolbox.widget

import java.io.IOException
import java.net.SocketTimeoutException
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WidgetHomePolicyTest {
    @Test
    fun chartPixelBudgetUsesActualChartCountsAcrossSizes() {
        val total = WidgetChart.BUDGET_PIXELS
        assertEquals(total, HomeWidget.chartPixelBudget(listOf(WidgetForm.MEDIUM, WidgetForm.TINY), total))
        assertEquals(total / 2, HomeWidget.chartPixelBudget(listOf(WidgetForm.LARGE, WidgetForm.SMALL), total))
        assertEquals(total / 3, HomeWidget.chartPixelBudget(listOf(WidgetForm.LARGE, WidgetForm.MEDIUM), total))
        assertEquals(total, HomeWidget.chartPixelBudget(listOf(WidgetForm.SMALL, WidgetForm.TINY), total))
    }

    @Test
    fun cachedDataClearsOnlyOnCredentialOrPolicyFailures() {
        assertTrue(HomeWidget.shouldClearCachedData(WidgetApi.MissingTokenException()))
        assertTrue(HomeWidget.shouldClearCachedData(WidgetApi.RejectedTokenException("t")))
        assertTrue(HomeWidget.shouldClearCachedData(WidgetApi.InsecureException()))
        assertFalse(HomeWidget.shouldClearCachedData(SocketTimeoutException("timeout")))
        assertFalse(HomeWidget.shouldClearCachedData(WidgetApi.TransientTokenException()))
        assertFalse(HomeWidget.shouldClearCachedData(IOException("HTTP 403")))
        assertFalse(HomeWidget.shouldClearCachedData(IOException("HTTP 500")))
    }

    @Test
    fun byteFormattingHandlesUnitsAndNonFiniteValues() {
        assertEquals("0b", WidgetApi.formatBytes(0.0))
        assertEquals("1.3g", WidgetApi.formatBytes(1.3 * 1024 * 1024 * 1024))
        assertEquals("--", WidgetApi.formatBytes(Double.NaN))
        assertEquals("--", WidgetApi.formatBytes(Double.POSITIVE_INFINITY))

        assertEquals("340b", HomeWidget.formatCompactBytes(340.0))
        assertEquals("1.2k", HomeWidget.formatCompactBytes(1.2 * 1024))
        assertEquals("12k", HomeWidget.formatCompactBytes(12.4 * 1024))
        assertEquals("--", HomeWidget.formatCompactBytes(Double.NaN))
        assertEquals("--", HomeWidget.formatCompactBytes(Double.NEGATIVE_INFINITY))
    }

    @Test
    fun cacheCompatibilityRequiresMatchingConfigAndEndpoint() {
        val serverA = WidgetStore.WidgetServer(
            id = "s1",
            name = "web-01",
            addr = "https://a.example.com/",
            fallbackAddr = null,
            certSha256 = null,
            allowInsecure = false,
            tokenExpiresAt = 0L,
        )
        val serverASame = serverA.copy(addr = "https://a.example.com", name = "renamed")
        val serverB = serverA.copy(addr = "https://b.example.com")
        val configCpu = WidgetConfig("s1", WidgetMetric.CPU)
        val configMem = WidgetConfig("s1", WidgetMetric.MEMORY)
        val keyA = HomeWidget.endpointKeyOf(serverA)

        assertTrue(HomeWidget.isCacheCompatible(configCpu, keyA, configCpu, serverASame))
        assertFalse(HomeWidget.isCacheCompatible(configCpu, keyA, configCpu, serverB))
        assertFalse(HomeWidget.isCacheCompatible(configCpu, keyA, configMem, serverA))
    }
}
