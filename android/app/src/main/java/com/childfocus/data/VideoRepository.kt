package com.childfocus.data

import com.childfocus.data.api.ChildFocusApi
import com.childfocus.data.api.ClassifyResponse
import com.childfocus.data.api.FullAnalysisResponse
import okhttp3.OkHttpClient
import retrofit2.Retrofit
import retrofit2.converter.gson.GsonConverterFactory
import java.util.concurrent.TimeUnit

/**
 * Single source of truth for all backend calls via Retrofit.
 *
 * The backend address now comes from [ServerConfig], which the user can change
 * in Settings. Default: http://127.0.0.1:5000 (works with `adb reverse`).
 * ChildFocusAccessibilityService reads the same ServerConfig value, so both
 * always point to the same host:port.
 */
class VideoRepository {

    private val client: OkHttpClient by lazy {
        OkHttpClient.Builder()
            .connectTimeout(10, TimeUnit.SECONDS)
            .readTimeout(120, TimeUnit.SECONDS)   // classify_full can take ~60-90 s
            .writeTimeout(30, TimeUnit.SECONDS)
            .build()
    }

    private var cachedApi: ChildFocusApi? = null
    private var cachedUrl: String = ""

    /** Rebuilds the Retrofit client only when the saved address has changed. */
    @Synchronized
    private fun api(): ChildFocusApi {
        val url = ServerConfig.retrofitBaseUrl()
        val existing = cachedApi
        if (existing != null && url == cachedUrl) return existing

        val created = Retrofit.Builder()
            .baseUrl(url)
            .client(client)
            .addConverterFactory(GsonConverterFactory.create())
            .build()
            .create(ChildFocusApi::class.java)

        cachedApi = created
        cachedUrl = url
        return created
    }

    /**
     * Quick metadata-only classification (title / tags / description).
     * Returns near-instantly - good for a pre-check before calling classifyFull.
     *
     * ChildFocusApi declares @Body as Map<String, String>, so tags are joined
     * into a space-separated string. The Flask backend accepts tags as either
     * a List or a plain string.
     */
    suspend fun classifyFast(
        title: String,
        tags: List<String> = emptyList(),
        description: String = ""
    ): ClassifyResponse = api().classifyFast(
        mapOf(
            "title"       to title,
            "description" to description,
            "tags"        to tags.joinToString(" "),
        )
    )

    /**
     * Full hybrid classification (NB + heuristic audiovisual analysis).
     * May take 30-120 s depending on video length and backend load.
     */
    suspend fun classifyFull(
        videoUrl: String,
        thumbnailUrl: String = "",
        hintTitle: String    = "",
    ): FullAnalysisResponse = api().classifyFull(
        mapOf(
            "video_url"     to videoUrl,
            "thumbnail_url" to thumbnailUrl,
            "hint_title"    to hintTitle,
        )
    )
}
