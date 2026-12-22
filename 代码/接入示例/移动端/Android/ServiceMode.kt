import java.net.HttpURLConnection
import java.net.URL
import org.json.JSONObject

// 在工作线程调用，保持 Android 主线程可响应。
fun serviceMode(origin: String): String {
    val connection = URL(origin.trimEnd('/') + "/api/v38/healthz")
        .openConnection() as HttpURLConnection
    try {
        connection.connectTimeout = 5000
        connection.readTimeout = 5000
        connection.useCaches = false
        check(connection.responseCode == 200) { "HTTP ${connection.responseCode}" }
        val data = connection.inputStream.bufferedReader().use { JSONObject(it.readText()) }
        val mode = data.getString("mode")
        check(data.getString("status") == "ok" && data.getString("version") == "3.8" &&
            (mode == "production" || mode == "synthetic_demo")) { "服务未就绪或版本不匹配" }
        return mode
    } finally {
        connection.disconnect()
    }
}
