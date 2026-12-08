package com.yelog.nice_day

import com.yelog.nice_day.widget.WidgetRefresh
import com.yelog.nice_day.widget.WidgetStore
import com.yelog.nice_day.widget.WidgetUpdateRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec

class MainActivity : FlutterActivity() {
    private var widgetChannel: MethodChannel? = null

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
    }

    override fun onResume() {
        super.onResume()
        WidgetRefresh.refresh(this)
    }

    override fun onDestroy() {
        widgetChannel?.setMethodCallHandler(null)
        widgetChannel = null
        super.onDestroy()
    }

    companion object {
        private const val WIDGET_CHANNEL = "nice_day/widget"
    }
}
