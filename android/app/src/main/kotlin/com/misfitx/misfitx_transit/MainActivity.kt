package com.misfitx.misfitx_transit

import com.valhalla.valhalla.Valhalla
import com.valhalla.valhalla.ValhallaException
import com.valhalla.valhalla.config.ValhallaConfigFactory
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import okhttp3.Dispatcher
import okhttp3.OkHttpClient
import org.maplibre.android.MapLibre
import org.maplibre.android.module.http.HttpRequestUtil

/**
 * Offline routing: Valhalla (valhalla-mobile) on the tiles of the district packs the user downloaded.
 * Dart sends a Valhalla `route` request as JSON (asking for OSRM-format output, so route.dart, the
 * navigation screen and voice keep working) and gets the raw JSON back.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private var engine: Valhalla? = null
    private var engineDir: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mapHttpClient()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "misfitx/valhalla").setMethodCallHandler { call, result ->
            when (call.method) {
                "route" -> {
                    val dir = call.argument<String>("tiles")
                    val req = call.argument<String>("request")
                    if (dir == null || req == null) {
                        result.error("args", "tiles and request are required", null)
                        return@setMethodCallHandler
                    }
                    worker.execute {
                        try {
                            val out = valhalla(dir).routeRaw(req)
                            runOnUiThread { result.success(out) }
                        } catch (e: ValhallaException.Internal) {
                            runOnUiThread { result.error("valhalla", e.message, null) }
                        } catch (e: Throwable) {
                            runOnUiThread { result.error("native", e.toString(), null) }
                        }
                    }
                }
                // Packs were added or removed: the next request rebuilds the engine (its connectivity
                // map is made from the tiles present when it starts).
                "reset" -> worker.execute {
                    engine?.close()
                    engine = null
                    engineDir = null
                    runOnUiThread { result.success(null) }
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * OpenFreeMap's rules for tiles.openfreemap.org: at most 4 parallel requests and a unique
     * User-Agent. MapLibre (map view and offline downloads) uses this client for every request.
     */
    private fun mapHttpClient() {
        // MapLibre's HTTP layer reads the app context from MapLibre when it first loads, so MapLibre has to be
        // started before the client is set (round 3 crashed on launch without this). Same singleton the
        // maplibre_gl plugin uses later.
        MapLibre.getInstance(applicationContext)
        val dispatcher = Dispatcher().apply {
            maxRequestsPerHost = 4
            maxRequests = 8
        }
        val client = OkHttpClient.Builder()
            .dispatcher(dispatcher)
            .addInterceptor { chain ->
                chain.proceed(chain.request().newBuilder().header("User-Agent", USER_AGENT).build())
            }
            .build()
        HttpRequestUtil.setOkHttpClient(client)
    }

    private fun valhalla(dir: String): Valhalla {
        val cur = engine
        if (cur != null && engineDir == dir) return cur
        cur?.close()
        val v = Valhalla(applicationContext, ValhallaConfigFactory.usingTilesDir(dir))
        engine = v
        engineDir = dir
        return v
    }

    companion object {
        const val USER_AGENT = "misfitxs-transit/3.0 (Android; +https://github.com/siddhartha078/misfitx-transit)"
    }

    override fun onDestroy() {
        worker.execute {
            engine?.close()
            engine = null
        }
        super.onDestroy()
    }
}
