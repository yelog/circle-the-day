#if os(iOS)
import Flutter
#else
import FlutterMacOS
#endif
import Foundation
import WidgetKit

enum NiceDayWidgetBridge {
    private struct Request {
        let json: String
        let image: Data?
    }

    private static let deepLinkChannelName = "nice_day/deeplink"
    private static let updateQueue = DispatchQueue(
        label: "com.yelog.niceDay.widget-update",
        qos: .userInitiated
    )
    private static var deepLinkChannel: FlutterMethodChannel?
    private static var pendingEventID: String?

    static func register(with messenger: FlutterBinaryMessenger) -> FlutterMethodChannel {
        let channel = FlutterMethodChannel(name: "nice_day/widget", binaryMessenger: messenger)
        channel.setMethodCallHandler { call, result in
            guard call.method == "update" else {
                result(FlutterMethodNotImplemented)
                return
            }
            guard let request = parse(call.arguments) else {
                result(FlutterError(
                    code: "INVALID_ARGUMENT",
                    message: "update 需要 JSON 字符串或含 json、image 的映射。",
                    details: nil
                ))
                return
            }
            updateQueue.async {
                do {
                    let changed = try NiceDayWidgetStore.update(
                        request.json,
                        image: request.image
                    )
                    DispatchQueue.main.async {
                        if changed {
                            for kind in NiceDayWidgetStore.widgetKinds {
                                WidgetCenter.shared.reloadTimelines(ofKind: kind)
                            }
                        }
                        result(nil)
                    }
                } catch {
                    let mappedError = flutterError(for: error)
                    DispatchQueue.main.async {
                        result(mappedError)
                    }
                }
            }
        }
        let deepLinkChannel = FlutterMethodChannel(
            name: deepLinkChannelName,
            binaryMessenger: messenger
        )
        deepLinkChannel.setMethodCallHandler { call, result in
            guard call.method == "consumePendingEvent" else {
                result(FlutterMethodNotImplemented)
                return
            }
            let eventID = pendingEventID
            pendingEventID = nil
            result(eventID)
        }
        Self.deepLinkChannel = deepLinkChannel
        return channel
    }

    @discardableResult
    static func handle(_ url: URL) -> Bool {
        guard let eventID = NiceDayWidgetLink.eventID(from: url) else {
            return false
        }
        pendingEventID = eventID
        deepLinkChannel?.invokeMethod("openEvent", arguments: eventID)
        return true
    }

    private static func flutterError(for error: Error) -> FlutterError {
        switch error {
        case WidgetStoreError.invalidPayload:
            return FlutterError(
                code: "INVALID_PAYLOAD",
                message: "小组件名称、类型、日期或背景配置无效。",
                details: nil
            )
        case WidgetStoreError.invalidImage:
            return FlutterError(
                code: "INVALID_IMAGE",
                message: "图片需为 5 MiB 以内的 JPEG 或 PNG，且长边不超过 1024 像素。",
                details: nil
            )
        default:
            return FlutterError(
                code: "WIDGET_STORAGE",
                message: "无法写入小组件共享容器。",
                details: nil
            )
        }
    }

    private static func parse(_ arguments: Any?) -> Request? {
        if let json = arguments as? String {
            return Request(json: json, image: nil)
        }
        guard let fields = arguments as? [String: Any],
              let json = fields["json"] as? String,
              let typedData = fields["image"] as? FlutterStandardTypedData
        else {
            return nil
        }
        return Request(json: json, image: typedData.data)
    }
}
