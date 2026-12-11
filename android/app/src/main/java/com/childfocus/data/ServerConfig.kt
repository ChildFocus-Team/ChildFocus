package com.childfocus.data

import android.content.Context

/**
 * Single source of truth for the backend address.
 *
 * The address is stored in SharedPreferences so it can be changed from the
 * Settings screen without rebuilding the app. The default works with
 * `adb reverse tcp:5000 tcp:5000` (USB cable, no Wi-Fi needed).
 */
object ServerConfig {

    const val DEFAULT_URL = "http://127.0.0.1:5000"

    private const val PREFS   = "server_config"
    private const val KEY_URL = "base_url"

    @Volatile
    private var cached: String = DEFAULT_URL

    /** Call once when the app starts (ChildFocusApp.onCreate). */
    fun init(context: Context) {
        val saved = context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_URL, null)
        cached = saved ?: DEFAULT_URL
    }

    /** Address without a trailing slash, e.g. http://192.168.1.16:5000 */
    fun baseUrl(): String = cached

    /** Address with a trailing slash, as Retrofit requires. */
    fun retrofitBaseUrl(): String = "$cached/"

    /**
     * Cleans and saves the address.
     * Returns the saved address, or null if the input is not usable.
     */
    fun save(context: Context, raw: String): String? {
        val cleaned = normalize(raw) ?: return null
        context.applicationContext
            .getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_URL, cleaned)
            .apply()
        cached = cleaned
        return cleaned
    }

    /** Puts the address back to the USB-friendly default. */
    fun reset(context: Context) {
        save(context, DEFAULT_URL)
    }

    /**
     * Accepts things like "192.168.1.16", "192.168.1.16:5000" or
     * "http://192.168.1.16:5000/" and returns "http://192.168.1.16:5000".
     */
    fun normalize(raw: String): String? {
        var s = raw.trim()
        if (s.isEmpty() || s.any { it.isWhitespace() }) return null

        val scheme = if (s.startsWith("https://", ignoreCase = true)) "https" else "http"
        s = s.substringAfter("://", s)   // drop the scheme if one was typed
        s = s.substringBefore('/')       // drop any path
        if (s.isEmpty()) return null

        if (!s.contains(':')) s += ":5000"

        val host = s.substringBeforeLast(':')
        val port = s.substringAfterLast(':').toIntOrNull() ?: return null
        if (host.isEmpty() || port !in 1..65535) return null

        return "$scheme://$s"
    }
}
