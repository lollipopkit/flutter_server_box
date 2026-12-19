package tech.lolli.toolbox

import android.content.Context
import android.content.SharedPreferences
import android.opengl.EGL14
import android.opengl.EGLConfig
import android.opengl.EGLContext
import android.opengl.EGLDisplay
import android.opengl.EGLExt
import android.opengl.EGLSurface
import android.opengl.GLES20
import android.os.Build

internal object ImpellerCompatibility {
    data class Result(val disableImpeller: Boolean, val reason: String)

    internal interface ProbeStore {
        fun getString(key: String): String?
        fun getBoolean(key: String, defaultValue: Boolean): Boolean
        fun contains(key: String): Boolean
        fun markInProgress(signature: String): Boolean
        fun saveResult(signature: String, result: Result): Boolean
        fun clear(): Boolean
    }

    private class SharedPrefsProbeStore(private val prefs: SharedPreferences) : ProbeStore {
        override fun getString(key: String): String? = prefs.getString(key, null)

        override fun getBoolean(key: String, defaultValue: Boolean): Boolean =
            prefs.getBoolean(key, defaultValue)

        override fun contains(key: String): Boolean = prefs.contains(key)

        override fun markInProgress(signature: String): Boolean = prefs.edit()
            .putString(KEY_SIGNATURE, signature)
            .putBoolean(KEY_IN_PROGRESS, true)
            .putBoolean(KEY_COMPLETE, false)
            .remove(KEY_DISABLE)
            .remove(KEY_REASON)
            .commit()

        override fun saveResult(signature: String, result: Result): Boolean = prefs.edit()
            .putString(KEY_SIGNATURE, signature)
            .putBoolean(KEY_IN_PROGRESS, false)
            .putBoolean(KEY_COMPLETE, true)
            .putBoolean(KEY_DISABLE, result.disableImpeller)
            .putString(KEY_REASON, result.reason)
            .commit()

        override fun clear(): Boolean = prefs.edit()
            .remove(KEY_SIGNATURE)
            .remove(KEY_IN_PROGRESS)
            .remove(KEY_COMPLETE)
            .remove(KEY_DISABLE)
            .remove(KEY_REASON)
            .commit()
    }

    private const val PREFS_NAME = "graphics_compatibility"
    internal const val KEY_SIGNATURE = "impeller_probe_signature"
    internal const val KEY_IN_PROGRESS = "impeller_probe_in_progress"
    internal const val KEY_COMPLETE = "impeller_probe_complete"
    internal const val KEY_DISABLE = "impeller_probe_disable"
    internal const val KEY_REASON = "impeller_probe_reason"
    private const val PROBE_VERSION = 3

    private val adrenoVersionRegex = Regex(
        pattern = """\bAdreno(?:\s+\(TM\))?\s+(\d{3})\b""",
        option = RegexOption.IGNORE_CASE,
    )

    internal fun signatureFor(fingerprint: String, probeVersion: Int = PROBE_VERSION): String =
        "$probeVersion|$fingerprint"

    internal fun isKnownUnsafeRenderer(renderer: String): Boolean {
        val adrenoVersion = adrenoVersionRegex.find(renderer)
            ?.groupValues
            ?.getOrNull(1)
            ?.toIntOrNull()
        return adrenoVersion != null && adrenoVersion in 300..399
    }

    fun check(context: Context): Result {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return Result(false, "Flutter uses Skia below Android API 29")
        }

        // Keyed by probe version and OS fingerprint so app updates do not
        // re-run synchronous EGL probing on the main thread.
        val signature = signatureFor(Build.FINGERPRINT)
        val store = try {
            SharedPrefsProbeStore(context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE))
        } catch (e: RuntimeException) {
            return Result(false, "Impeller EGL probe storage is unavailable: ${errorMessage(e)}")
        }
        return checkWithStore(store, signature, ::probe)
    }

    internal fun checkWithStore(
        store: ProbeStore,
        signature: String,
        runProbe: () -> Result,
    ): Result {
        try {
            if (store.getString(KEY_SIGNATURE) == signature) {
                if (store.getBoolean(KEY_IN_PROGRESS, false)) {
                    // Persist the disable decision so a deterministic driver
                    // crash during probing does not alternate crash/fallback.
                    val crashResult = incompatible("Previous Impeller EGL probe did not complete")
                    persistSafely(store, signature, crashResult)
                    return crashResult
                }
                if (!store.getBoolean(KEY_COMPLETE, false) ||
                    !store.contains(KEY_DISABLE) ||
                    !store.contains(KEY_REASON)
                ) {
                    clearSafely(store)
                    return Result(false, "Cached Impeller EGL probe result is incomplete")
                }
                val reason = store.getString(KEY_REASON) ?: run {
                    clearSafely(store)
                    return Result(false, "Cached Impeller EGL probe reason is missing")
                }
                return Result(store.getBoolean(KEY_DISABLE, false), reason)
            }

            if (!store.markInProgress(signature)) {
                clearSafely(store)
                return Result(false, "Impeller EGL probe state could not be persisted")
            }
        } catch (e: RuntimeException) {
            return Result(false, "Impeller EGL probe storage failed: ${errorMessage(e)}")
        }

        val result = runProbe()
        // Cache inconclusive results too (with disableImpeller = false) so a
        // persistent EGL config/query failure does not repeat synchronous
        // probing and double commit() on every cold start.
        persistSafely(store, signature, result)
        return result
    }

    private fun probe(): Result {
        var display: EGLDisplay = EGL14.EGL_NO_DISPLAY
        var onscreenContext: EGLContext = EGL14.EGL_NO_CONTEXT
        var offscreenContext: EGLContext = EGL14.EGL_NO_CONTEXT
        var offscreenSurface: EGLSurface = EGL14.EGL_NO_SURFACE

        val result = try {
            run probe@ {
            display = EGL14.eglGetDisplay(EGL14.EGL_DEFAULT_DISPLAY)
            if (display == EGL14.EGL_NO_DISPLAY) {
                return@probe inconclusive("EGL display is unavailable")
            }
            if (!EGL14.eglInitialize(display, null, 0, null, 0)) {
                return@probe inconclusive("EGL initialization failed")
            }

            var clientVersion = 3
            var samples = 4
            var onscreenConfig = chooseConfig(
                display,
                clientVersion,
                EGL14.EGL_WINDOW_BIT,
                samples,
            )
            if (onscreenConfig == null) {
                clientVersion = 2
                onscreenConfig = chooseConfig(
                    display,
                    clientVersion,
                    EGL14.EGL_WINDOW_BIT,
                    samples,
                )
            }
            if (onscreenConfig == null) {
                samples = 1
                onscreenConfig = chooseConfig(
                    display,
                    clientVersion,
                    EGL14.EGL_WINDOW_BIT,
                    samples,
                )
            }
            if (onscreenConfig == null) {
                return@probe inconclusive("Impeller onscreen EGL config is unsupported")
            }

            val offscreenConfig = chooseConfig(
                display,
                clientVersion,
                EGL14.EGL_PBUFFER_BIT,
                samples,
            ) ?: return@probe incompatible("Impeller offscreen EGL config is unsupported")

            val contextAttributes = intArrayOf(
                EGL14.EGL_CONTEXT_CLIENT_VERSION,
                clientVersion,
                EGL14.EGL_NONE,
            )
            onscreenContext = EGL14.eglCreateContext(
                display,
                onscreenConfig,
                EGL14.EGL_NO_CONTEXT,
                contextAttributes,
                0,
            )
            if (onscreenContext == EGL14.EGL_NO_CONTEXT) {
                return@probe inconclusive("Impeller onscreen EGL context creation failed")
            }

            offscreenContext = EGL14.eglCreateContext(
                display,
                offscreenConfig,
                onscreenContext,
                contextAttributes,
                0,
            )
            if (offscreenContext == EGL14.EGL_NO_CONTEXT) {
                return@probe inconclusive("Impeller offscreen EGL context creation failed")
            }

            offscreenSurface = EGL14.eglCreatePbufferSurface(
                display,
                offscreenConfig,
                intArrayOf(
                    EGL14.EGL_WIDTH,
                    1,
                    EGL14.EGL_HEIGHT,
                    1,
                    EGL14.EGL_NONE,
                ),
                0,
            )
            if (offscreenSurface == EGL14.EGL_NO_SURFACE) {
                return@probe inconclusive("Impeller PBuffer surface creation failed")
            }
            if (!EGL14.eglMakeCurrent(
                    display,
                    offscreenSurface,
                    offscreenSurface,
                    offscreenContext,
                )) {
                return@probe inconclusive("Impeller offscreen EGL context cannot be made current")
            }

            val renderer = GLES20.glGetString(GLES20.GL_RENDERER)?.trim()
                ?: return@probe inconclusive("OpenGL renderer is unavailable")
            val glVersion = GLES20.glGetString(GLES20.GL_VERSION)?.trim() ?: "unknown"
            if (isKnownUnsafeRenderer(renderer)) {
                return@probe incompatible(
                    "$renderer has a known Impeller shader-linker crash ($glVersion)",
                )
            }

            Result(
                false,
                "Impeller EGL probe passed: $renderer ($glVersion), GLES$clientVersion, ${samples}x MSAA",
            )
            }
        } catch (e: RuntimeException) {
            inconclusive("Impeller EGL probe failed: ${errorMessage(e)}")
        }

        var cleanupFailure: RuntimeException? = null
        fun cleanup(action: () -> Unit) {
            try {
                action()
            } catch (e: RuntimeException) {
                if (cleanupFailure == null) cleanupFailure = e
            }
        }
        if (display != EGL14.EGL_NO_DISPLAY) {
            cleanup {
                EGL14.eglMakeCurrent(
                    display,
                    EGL14.EGL_NO_SURFACE,
                    EGL14.EGL_NO_SURFACE,
                    EGL14.EGL_NO_CONTEXT,
                )
            }
            if (offscreenSurface != EGL14.EGL_NO_SURFACE) {
                cleanup {
                    EGL14.eglDestroySurface(display, offscreenSurface)
                }
            }
            if (offscreenContext != EGL14.EGL_NO_CONTEXT) {
                cleanup {
                    EGL14.eglDestroyContext(display, offscreenContext)
                }
            }
            if (onscreenContext != EGL14.EGL_NO_CONTEXT) {
                cleanup {
                    EGL14.eglDestroyContext(display, onscreenContext)
                }
            }
            cleanup {
                EGL14.eglTerminate(display)
            }
            cleanup {
                EGL14.eglReleaseThread()
            }
        }
        val failure = cleanupFailure
        return if (failure != null && !result.disableImpeller) {
            inconclusive("Impeller EGL cleanup failed: ${errorMessage(failure)}")
        } else {
            result
        }
    }

    private fun clearSafely(store: ProbeStore) {
        try {
            store.clear()
        } catch (_: RuntimeException) {
            // Non-fatal: the next launch will re-probe cleanly.
        }
    }

    private fun persistSafely(store: ProbeStore, signature: String, result: Result) {
        val persisted = try {
            store.saveResult(signature, result)
        } catch (_: RuntimeException) {
            false
        }
        if (!persisted) {
            clearSafely(store)
        }
    }

    private fun errorMessage(error: RuntimeException): String {
        return error.message ?: error.javaClass.simpleName
    }

    private fun chooseConfig(
        display: EGLDisplay,
        clientVersion: Int,
        surfaceType: Int,
        samples: Int,
    ): EGLConfig? {
        val attributes = mutableListOf(
            EGL14.EGL_RENDERABLE_TYPE,
            if (clientVersion >= 3) {
                EGLExt.EGL_OPENGL_ES3_BIT_KHR
            } else {
                EGL14.EGL_OPENGL_ES2_BIT
            },
            EGL14.EGL_SURFACE_TYPE,
            surfaceType,
            EGL14.EGL_RED_SIZE,
            8,
            EGL14.EGL_GREEN_SIZE,
            8,
            EGL14.EGL_BLUE_SIZE,
            8,
            EGL14.EGL_ALPHA_SIZE,
            8,
            EGL14.EGL_DEPTH_SIZE,
            24,
            EGL14.EGL_STENCIL_SIZE,
            8,
        )
        if (samples > 1) {
            attributes.add(EGL14.EGL_SAMPLE_BUFFERS)
            attributes.add(1)
            attributes.add(EGL14.EGL_SAMPLES)
            attributes.add(samples)
        }
        attributes.add(EGL14.EGL_NONE)

        val configs = arrayOfNulls<EGLConfig>(1)
        val configCount = IntArray(1)
        val success = EGL14.eglChooseConfig(
            display,
            attributes.toIntArray(),
            0,
            configs,
            0,
            configs.size,
            configCount,
            0,
        )
        if (!success || configCount[0] < 1) return null
        return configs[0]
    }

    private fun inconclusive(reason: String) = Result(false, reason)

    private fun incompatible(reason: String) = Result(true, reason)
}
