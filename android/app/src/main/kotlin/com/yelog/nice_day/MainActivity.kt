package com.yelog.nice_day

import android.content.Intent
import android.os.Bundle
import com.yelog.nice_day.widget.WidgetRefresh
import com.yelog.nice_day.widget.WidgetStore
import com.yelog.nice_day.widget.WidgetUpdateRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null
    private var deepLinkChannel: MethodChannel? = null
    private var pendingEventId: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        pendingEventId = eventIdFromIntent(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        widgetChannel =
            MethodChannel(
                messenger,
                WIDGET_CHANNEL,
                StandardMethodCodec.INSTANCE,
                messenger.makeBackgroundTaskQueue(),
            ).also { channel ->
                channel.setMethodCallHandler { call, result ->
                    if (call.method != "update") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }

                    try {
                        val request = WidgetUpdateRequest.parse(call.arguments)
                        check(
                            WidgetStore.save(
                                applicationContext,
                                request.rawJson,
                                request.image,
                            ),
                        ) {
                            "Unable to persist widget configuration"
                        }
                        WidgetRefresh.refresh(applicationContext)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error(
                            "invalid_widget",
                            error.message ?: "Invalid widget configuration",
                            null,
                        )
                    }
                }
            }
        deepLinkChannel =
            MethodChannel(messenger, DEEP_LINK_CHANNEL).also { channel ->
                channel.setMethodCallHandler { call, result ->
                    if (call.method != "consumePendingEvent") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    val eventId = pendingEventId
                    pendingEventId = null
                    result.success(eventId)
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val eventId = eventIdFromIntent(intent) ?: return
        pendingEventId = eventId
        deepLinkChannel?.invokeMethod("openEvent", eventId)
    }

    override fun onResume() {
        super.onResume()
        WidgetRefresh.refresh(this)
    }

    override fun onDestroy() {
        widgetChannel?.setMethodCallHandler(null)
        widgetChannel = null
        deepLinkChannel?.setMethodCallHandler(null)
        deepLinkChannel = null
        super.onDestroy()
    }

    private fun eventIdFromIntent(intent: Intent?): String? {
        val data = intent?.data ?: return null
        if (!data.scheme.equals("niceday", ignoreCase = true) ||
            !data.host.equals("event", ignoreCase = true)
        ) {
            return null
        }
        return data.getQueryParameter("id")?.trim()?.takeIf { it.isNotEmpty() }
    }

    companion object {
        private const val WIDGET_CHANNEL = "nice_day/widget"
        private const val DEEP_LINK_CHANNEL = "nice_day/deeplink"
    }
}
