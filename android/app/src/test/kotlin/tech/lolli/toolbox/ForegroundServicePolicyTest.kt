package tech.lolli.toolbox

import android.app.Service
import android.content.pm.ServiceInfo
import android.os.Build
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.w3c.dom.Element
import java.io.File
import javax.xml.parsers.DocumentBuilderFactory

class ForegroundServicePolicyTest {
    private val registeredOwners = mutableListOf<Any>()

    @Before
    fun setUp() {
        ForegroundService.resetStartBlockForTesting()
    }

    @After
    fun tearDown() {
        for (owner in registeredOwners) {
            ForegroundService.unregisterStopAllHandler(owner)
        }
        registeredOwners.clear()
        ForegroundService.resetStartBlockForTesting()
    }

    @Test
    fun startTypeUsesSpecialUseOnlyOnApi34AndAbove() {
        assertNull(ForegroundServicePolicy.startType(Build.VERSION_CODES.P))
        assertNull(ForegroundServicePolicy.startType(Build.VERSION_CODES.Q))
        assertNull(ForegroundServicePolicy.startType(Build.VERSION_CODES.TIRAMISU))
        assertEquals(
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            ForegroundServicePolicy.startType(Build.VERSION_CODES.UPSIDE_DOWN_CAKE),
        )
        assertEquals(
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            ForegroundServicePolicy.startType(Build.VERSION_CODES.VANILLA_ICE_CREAM),
        )
        assertEquals(
            ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            ForegroundServicePolicy.startType(Build.VERSION_CODES.BAKLAVA),
        )
    }

    @Test
    fun startRestrictionMatchesBlockReasonAndLifecycle() {
        assertFalse(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = false,
                startBlock = ForegroundStartBlock.NONE,
            ),
        )
        assertTrue(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = false,
                startBlock = ForegroundStartBlock.BACKGROUND_ONLY,
            ),
        )
        assertFalse(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = true,
                startBlock = ForegroundStartBlock.BACKGROUND_ONLY,
            ),
        )
        assertTrue(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = false,
                startBlock = ForegroundStartBlock.UNTIL_RESUME,
            ),
        )
        assertTrue(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = true,
                startBlock = ForegroundStartBlock.UNTIL_RESUME,
            ),
        )
        assertTrue(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = false,
                startBlock = ForegroundStartBlock.PERMANENT,
            ),
        )
        assertTrue(
            ForegroundServicePolicy.isStartRestricted(
                isForeground = true,
                startBlock = ForegroundStartBlock.PERMANENT,
            ),
        )
    }

    @Test
    fun stopAndStickyDecisionsMatchStartOutcome() {
        assertTrue(ForegroundServicePolicy.shouldStopOnStartError(isFgStarted = false, isFatalError = false))
        assertTrue(ForegroundServicePolicy.shouldStopOnStartError(isFgStarted = false, isFatalError = true))
        assertTrue(ForegroundServicePolicy.shouldStopOnStartError(isFgStarted = true, isFatalError = true))
        assertFalse(ForegroundServicePolicy.shouldStopOnStartError(isFgStarted = true, isFatalError = false))

        assertEquals(Service.START_STICKY, ForegroundServicePolicy.startCommandReturn(keepSticky = true))
        assertEquals(Service.START_NOT_STICKY, ForegroundServicePolicy.startCommandReturn(keepSticky = false))
    }

    @Test
    fun startBlockEscalatesAndClearsOnlyNonPermanentReasonsOnResume() {
        assertEquals(ForegroundStartBlock.NONE, ForegroundService.startBlock)
        assertFalse(ForegroundService.isStartBlocked)

        ForegroundService.markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
        assertEquals(ForegroundStartBlock.BACKGROUND_ONLY, ForegroundService.startBlock)
        assertTrue(ForegroundService.isStartBlocked)

        ForegroundService.markStartBlocked(ForegroundStartBlock.UNTIL_RESUME)
        assertEquals(ForegroundStartBlock.UNTIL_RESUME, ForegroundService.startBlock)
        ForegroundService.markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
        assertEquals(ForegroundStartBlock.UNTIL_RESUME, ForegroundService.startBlock)

        ForegroundService.clearStartBlockOnResume()
        assertEquals(ForegroundStartBlock.NONE, ForegroundService.startBlock)

        ForegroundService.markStartBlocked(ForegroundStartBlock.PERMANENT)
        ForegroundService.clearStartBlockOnResume()
        assertEquals(ForegroundStartBlock.PERMANENT, ForegroundService.startBlock)

        ForegroundService.resetStartBlockForTesting()
        ForegroundService.markStartBlocked(ForegroundStartBlock.BACKGROUND_ONLY)
        ForegroundService.clearBackgroundStartBlock()
        assertEquals(ForegroundStartBlock.NONE, ForegroundService.startBlock)

        ForegroundService.markStartBlocked(ForegroundStartBlock.UNTIL_RESUME)
        ForegroundService.clearBackgroundStartBlock()
        assertEquals(ForegroundStartBlock.UNTIL_RESUME, ForegroundService.startBlock)

        ForegroundService.markStartBlocked(ForegroundStartBlock.PERMANENT)
        ForegroundService.clearBackgroundStartBlock()
        assertEquals(ForegroundStartBlock.PERMANENT, ForegroundService.startBlock)
    }

    @Test
    fun actionsAreScopedToPackageName() {
        val pkg = "tech.lolli.toolbox.debug"
        assertEquals("$pkg.ACTION_UPDATE_SESSIONS", ForegroundService.actionUpdateSessions(pkg))
        assertEquals("$pkg.ACTION_STOP_SERVICE", ForegroundService.actionStopService(pkg))
        assertEquals("$pkg.ACTION_STOP_FOREGROUND", ForegroundService.actionStopForeground(pkg))
        assertEquals("$pkg.EXTRA_FOREGROUND_START", ForegroundService.extraForegroundStart(pkg))
    }

    @Test
    fun stopAllHandlerUsesOwnerIdentity() {
        val firstOwner = Any().also(registeredOwners::add)
        val secondOwner = Any().also(registeredOwners::add)
        val calls = mutableListOf<String>()

        ForegroundService.registerStopAllHandler(firstOwner) { calls.add("first") }
        ForegroundService.registerStopAllHandler(secondOwner) { calls.add("second") }
        ForegroundService.unregisterStopAllHandler(firstOwner)
        assertTrue(ForegroundService.invokeStopAllHandlerForTesting())
        assertEquals(listOf("second"), calls)

        ForegroundService.unregisterStopAllHandler(secondOwner)
        assertFalse(ForegroundService.invokeStopAllHandlerForTesting())
    }

    @Test
    fun manifestDeclaresSpecialUseWithSubtypeProperty() {
        val manifest = findManifest()
        val factory = DocumentBuilderFactory.newInstance().apply { isNamespaceAware = true }
        val doc = factory.newDocumentBuilder().parse(manifest)
        val androidNs = "http://schemas.android.com/apk/res/android"

        val permissions = doc.getElementsByTagName("uses-permission")
        val permissionNames = (0 until permissions.length)
            .map { (permissions.item(it) as Element).getAttributeNS(androidNs, "name") }
            .toSet()
        assertTrue(permissionNames.contains("android.permission.FOREGROUND_SERVICE_SPECIAL_USE"))
        assertFalse(permissionNames.contains("android.permission.FOREGROUND_SERVICE_DATA_SYNC"))
        assertFalse(permissionNames.any { it.endsWith(".permission.INTERNAL_BROADCAST") })

        val declaredPermissions = doc.getElementsByTagName("permission")
        assertEquals(0, declaredPermissions.length)

        val actions = doc.getElementsByTagName("action")
        val actionNames = (0 until actions.length)
            .map { (actions.item(it) as Element).getAttributeNS(androidNs, "name") }
        assertFalse(actionNames.any { it.startsWith("tech.lolli.toolbox.") })
        assertFalse(actionNames.contains("\${applicationId}.UPDATE_WIDGET"))
        assertFalse(actionNames.contains("miui.appwidget.action.APPWIDGET_UPDATE"))

        val services = doc.getElementsByTagName("service")
        val fgService = (0 until services.length)
            .map { services.item(it) as Element }
            .firstOrNull { it.getAttributeNS(androidNs, "name") == ".ForegroundService" }
        assertNotNull("Expected .ForegroundService element", fgService)
        assertEquals("specialUse", fgService!!.getAttributeNS(androidNs, "foregroundServiceType"))

        val properties = fgService.getElementsByTagName("property")
        val subtypeProp = (0 until properties.length)
            .map { properties.item(it) as Element }
            .firstOrNull {
                it.getAttributeNS(androidNs, "name") == "android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE"
            }
        assertNotNull("Expected PROPERTY_SPECIAL_USE_FGS_SUBTYPE property", subtypeProp)
        val subtypeValue = subtypeProp!!.getAttributeNS(androidNs, "value")
        assertTrue("Subtype value must not be blank", subtypeValue.isNotBlank())
        val lower = subtypeValue.lowercase()
        for (restricted in listOf("sync", "upload", "download", "backup")) {
            assertFalse("Subtype value should avoid '$restricted'", lower.contains(restricted))
        }
    }

    private fun findManifest(): File {
        val candidates = listOf(
            File("src/main/AndroidManifest.xml"),
            File("android/app/src/main/AndroidManifest.xml"),
        )
        return candidates.firstOrNull(File::isFile)
            ?: error("Could not locate AndroidManifest.xml from ${File(".").absolutePath}")
    }
}
