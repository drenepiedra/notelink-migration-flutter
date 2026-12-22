#ifndef RUNNER_DESKTOP_BRIDGE_H_
#define RUNNER_DESKTOP_BRIDGE_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Native side of lib/services/desktop_bridge.dart: reads the text of a photo
// with Windows' own OCR and opens Windows' voice typing.
class DesktopBridge {
 public:
  // Posted to the window when a photo has been read, because Flutter replies
  // must be sent from the window's thread.
  static constexpr UINT kResultMessage = WM_APP + 1;

  DesktopBridge(flutter::BinaryMessenger* messenger, HWND window);
  ~DesktopBridge();

  static void DeliverResult(LPARAM lparam);

 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_DESKTOP_BRIDGE_H_
