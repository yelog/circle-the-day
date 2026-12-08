#include "flutter_window.h"

#include <algorithm>
#include <optional>
#include <variant>

#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

constexpr char kWindowChannelName[] = "nice_day/window";
constexpr char kSetCompactMethod[] = "setCompact";
constexpr int kCompactClientWidth = 360;
constexpr int kCompactClientHeight = 270;

LONG ClampToRange(LONG value, LONG low, LONG high) {
  if (high < low) {
    return low;
  }
  return std::clamp(value, low, high);
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  window_channel_ =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(), kWindowChannelName,
          &flutter::StandardMethodCodec::GetInstance());
  window_channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() != kSetCompactMethod) {
          result->NotImplemented();
          return;
        }

        const bool* compact = std::get_if<bool>(call.arguments());
        if (compact == nullptr) {
          result->Error("invalid_arguments",
                        "setCompact expects a single boolean argument.");
          return;
        }

        if (!SetCompact(*compact)) {
          result->Error("window_update_failed",
                        "The native window could not change mode.");
          return;
        }
        result->Success(flutter::EncodableValue(true));
      });

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  if (window_channel_) {
    window_channel_->SetMethodCallHandler(nullptr);
    window_channel_.reset();
  }
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

bool FlutterWindow::SetCompact(bool compact) {
  HWND window = GetHandle();
  if (window == nullptr) {
    return false;
  }

  if (compact) {
    if (compact_mode_) {
      return SetWindowPos(window, HWND_TOPMOST, 0, 0, 0, 0,
                          SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE) != FALSE;
    }
    return EnterCompactMode();
  }

  if (compact_mode_ && !LeaveCompactMode()) {
    return false;
  }

  return SetWindowPos(window, HWND_NOTOPMOST, 0, 0, 0, 0,
                      SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE) != FALSE;
}

bool FlutterWindow::EnterCompactMode() {
  HWND window = GetHandle();
  if (window == nullptr) {
    return false;
  }

  WINDOWPLACEMENT placement = {};
  placement.length = sizeof(placement);
  RECT screen_bounds = {};
  if (!GetWindowPlacement(window, &placement) ||
      !GetWindowRect(window, &screen_bounds)) {
    return false;
  }

  const HMONITOR monitor =
      MonitorFromWindow(window, MONITOR_DEFAULTTONEAREST);
  MONITORINFO monitor_info = {};
  monitor_info.cbSize = sizeof(monitor_info);
  if (!GetMonitorInfo(monitor, &monitor_info)) {
    return false;
  }

  const UINT dpi = FlutterDesktopGetDpiForMonitor(monitor);
  int width = 0;
  int height = 0;
  if (!GetCompactWindowSize(dpi, &width, &height)) {
    return false;
  }

  const RECT& work_area = monitor_info.rcWork;
  const LONG max_x = work_area.right - width;
  const LONG max_y = work_area.bottom - height;
  const LONG x = ClampToRange(screen_bounds.left, work_area.left, max_x);
  const LONG y = ClampToRange(screen_bounds.top, work_area.top, max_y);

  if (IsIconic(window) || IsZoomed(window)) {
    ShowWindow(window, SW_RESTORE);
  }

  compact_mode_ = true;
  if (!SetWindowPos(window, HWND_TOPMOST, x, y, width, height,
                    SWP_NOACTIVATE | SWP_SHOWWINDOW)) {
    compact_mode_ = false;
    SetWindowPlacement(window, &placement);
    return false;
  }

  saved_placement_ = placement;
  has_saved_placement_ = true;
  return true;
}

bool FlutterWindow::LeaveCompactMode() {
  HWND window = GetHandle();
  if (window == nullptr || !has_saved_placement_) {
    return false;
  }

  restoring_placement_ = true;
  if (!SetWindowPlacement(window, &saved_placement_)) {
    restoring_placement_ = false;
    return false;
  }

  saved_placement_ = {};
  has_saved_placement_ = false;
  compact_mode_ = false;
  restoring_placement_ = false;
  return true;
}

bool FlutterWindow::GetCompactWindowSize(UINT dpi, int* width, int* height) {
  HWND window = GetHandle();
  if (window == nullptr || width == nullptr || height == nullptr) {
    return false;
  }

  RECT rect = {0, 0, MulDiv(kCompactClientWidth, dpi, 96),
               MulDiv(kCompactClientHeight, dpi, 96)};
  const DWORD style =
      static_cast<DWORD>(GetWindowLongPtr(window, GWL_STYLE));
  const DWORD extended_style =
      static_cast<DWORD>(GetWindowLongPtr(window, GWL_EXSTYLE));
  if (!AdjustWindowRectExForDpi(&rect, style, FALSE, extended_style, dpi)) {
    return false;
  }

  *width = rect.right - rect.left;
  *height = rect.bottom - rect.top;
  return *width > 0 && *height > 0;
}

bool FlutterWindow::ResizeCompactWindowForDpi(HWND window, UINT dpi,
                                              const RECT& suggested) {
  int width = 0;
  int height = 0;
  if (!GetCompactWindowSize(dpi, &width, &height)) {
    return false;
  }

  const HMONITOR monitor =
      MonitorFromRect(&suggested, MONITOR_DEFAULTTONEAREST);
  MONITORINFO monitor_info = {};
  monitor_info.cbSize = sizeof(monitor_info);
  if (!GetMonitorInfo(monitor, &monitor_info)) {
    return false;
  }

  const RECT& work_area = monitor_info.rcWork;
  const LONG x =
      ClampToRange(suggested.left, work_area.left, work_area.right - width);
  const LONG y =
      ClampToRange(suggested.top, work_area.top, work_area.bottom - height);
  return SetWindowPos(window, HWND_TOPMOST, x, y, width, height,
                      SWP_NOACTIVATE | SWP_SHOWWINDOW) != FALSE;
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_DPICHANGED:
      if (compact_mode_ && !restoring_placement_ &&
          ResizeCompactWindowForDpi(
              hwnd, HIWORD(wparam), *reinterpret_cast<const RECT*>(lparam))) {
        return 0;
      }
      break;

    case WM_GETMINMAXINFO:
      if (compact_mode_ && !restoring_placement_) {
        DefWindowProc(hwnd, message, wparam, lparam);
        int width = 0;
        int height = 0;
        if (GetCompactWindowSize(FlutterDesktopGetDpiForMonitor(
                                     MonitorFromWindow(
                                         hwnd, MONITOR_DEFAULTTONEAREST)),
                                 &width, &height)) {
          auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
          info->ptMinTrackSize.x = width;
          info->ptMinTrackSize.y = height;
        }
        return 0;
      }
      break;

    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
