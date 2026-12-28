#include "desktop_bridge.h"

#include <flutter/standard_method_codec.h>
#include <winrt/Windows.Foundation.Collections.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Globalization.h>
#include <winrt/Windows.Graphics.Imaging.h>
#include <winrt/Windows.Media.Ocr.h>
#include <winrt/Windows.Storage.Streams.h>
#include <winrt/Windows.Storage.h>

#include <algorithm>
#include <string>
#include <thread>
#include <utility>

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;
using winrt::Windows::Graphics::Imaging::BitmapAlphaMode;
using winrt::Windows::Graphics::Imaging::BitmapDecoder;
using winrt::Windows::Graphics::Imaging::BitmapInterpolationMode;
using winrt::Windows::Graphics::Imaging::BitmapPixelFormat;
using winrt::Windows::Graphics::Imaging::BitmapTransform;
using winrt::Windows::Graphics::Imaging::ColorManagementMode;
using winrt::Windows::Graphics::Imaging::ExifOrientationMode;
using winrt::Windows::Media::Ocr::OcrEngine;
using winrt::Windows::Storage::FileAccessMode;
using winrt::Windows::Storage::StorageFile;

struct PendingResult {
  std::unique_ptr<flutter::MethodResult<EncodableValue>> reply;
  EncodableList lines;
  std::string error;
};

OcrEngine CreateEngine() {
  OcrEngine engine = OcrEngine::TryCreateFromUserProfileLanguages();
  if (engine) {
    return engine;
  }
  for (const auto& language : OcrEngine::AvailableRecognizerLanguages()) {
    engine = OcrEngine::TryCreateFromLanguage(language);
    if (engine) {
      return engine;
    }
  }
  return nullptr;
}

void ReadPhoto(const std::string& path, PendingResult* pending) {
  const OcrEngine engine = CreateEngine();
  if (!engine) {
    pending->error = "unavailable";
    return;
  }
  const StorageFile file =
      StorageFile::GetFileFromPathAsync(winrt::to_hstring(path)).get();
  const auto stream = file.OpenAsync(FileAccessMode::Read).get();
  const BitmapDecoder decoder = BitmapDecoder::CreateAsync(stream).get();

  // Windows refuses photos above a maximum side, so shrink the big ones.
  const uint32_t width = decoder.PixelWidth();
  const uint32_t height = decoder.PixelHeight();
  const double scale =
      (std::min)(1.0, static_cast<double>(OcrEngine::MaxImageDimension()) /
                          (std::max)(width, height));
  BitmapTransform transform;
  transform.ScaledWidth((std::max)(1u, static_cast<uint32_t>(width * scale)));
  transform.ScaledHeight(
      (std::max)(1u, static_cast<uint32_t>(height * scale)));
  transform.InterpolationMode(BitmapInterpolationMode::Fant);
  const auto bitmap =
      decoder
          .GetSoftwareBitmapAsync(
              BitmapPixelFormat::Bgra8, BitmapAlphaMode::Premultiplied,
              transform, ExifOrientationMode::RespectExifOrientation,
              ColorManagementMode::DoNotColorManage)
          .get();

  const auto ocr = engine.RecognizeAsync(bitmap).get();
  for (const auto& line : ocr.Lines()) {
    double left = 0, top = 0, right = 0, bottom = 0;
    bool first = true;
    for (const auto& word : line.Words()) {
      const auto box = word.BoundingRect();
      const double word_right = static_cast<double>(box.X) + box.Width;
      const double word_bottom = static_cast<double>(box.Y) + box.Height;
      left = first ? box.X : (std::min)(left, static_cast<double>(box.X));
      top = first ? box.Y : (std::min)(top, static_cast<double>(box.Y));
      right = first ? word_right : (std::max)(right, word_right);
      bottom = first ? word_bottom : (std::max)(bottom, word_bottom);
      first = false;
    }
    pending->lines.push_back(EncodableValue(EncodableMap{
        {EncodableValue("text"), EncodableValue(winrt::to_string(line.Text()))},
        {EncodableValue("left"), EncodableValue(left)},
        {EncodableValue("top"), EncodableValue(top)},
        {EncodableValue("right"), EncodableValue(right)},
        {EncodableValue("bottom"), EncodableValue(bottom)},
    }));
  }
}

// Presses Win + H, the only public way to open Windows' voice typing.
bool OpenVoiceTyping() {
  INPUT keys[4] = {};
  for (INPUT& key : keys) {
    key.type = INPUT_KEYBOARD;
  }
  keys[0].ki.wVk = VK_LWIN;
  keys[1].ki.wVk = 'H';
  keys[2].ki.wVk = 'H';
  keys[2].ki.dwFlags = KEYEVENTF_KEYUP;
  keys[3].ki.wVk = VK_LWIN;
  keys[3].ki.dwFlags = KEYEVENTF_KEYUP;
  return ::SendInput(4, keys, sizeof(INPUT)) == 4;
}

}  // namespace

DesktopBridge::DesktopBridge(flutter::BinaryMessenger* messenger, HWND window)
    : channel_(std::make_unique<flutter::MethodChannel<EncodableValue>>(
          messenger, "notelink/desktop",
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [window](const flutter::MethodCall<EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<EncodableValue>> reply) {
        if (call.method_name() == "startDictation") {
          reply->Success(EncodableValue(OpenVoiceTyping()));
          return;
        }
        if (call.method_name() != "recognizeText") {
          reply->NotImplemented();
          return;
        }
        std::string path;
        if (const auto* args = std::get_if<EncodableMap>(call.arguments())) {
          const auto it = args->find(EncodableValue("path"));
          if (it != args->end()) {
            if (const auto* value = std::get_if<std::string>(&it->second)) {
              path = *value;
            }
          }
        }
        auto pending = std::make_unique<PendingResult>();
        pending->reply = std::move(reply);
        std::thread([window, path, pending = std::move(pending)]() mutable {
          winrt::init_apartment();
          try {
            ReadPhoto(path, pending.get());
          } catch (const winrt::hresult_error&) {
            pending->error = "failed";
          }
          PendingResult* raw = pending.release();
          if (!::PostMessage(window, kResultMessage, 0,
                             reinterpret_cast<LPARAM>(raw))) {
            // The window is gone, and with it the engine that would receive
            // the reply: freeing it here would touch that engine.
            raw->reply.release();
            delete raw;
          }
          winrt::uninit_apartment();
        }).detach();
      });
}

DesktopBridge::~DesktopBridge() = default;

void DesktopBridge::DeliverResult(LPARAM lparam) {
  const std::unique_ptr<PendingResult> pending(
      reinterpret_cast<PendingResult*>(lparam));
  if (pending->error.empty()) {
    pending->reply->Success(EncodableValue(pending->lines));
  } else {
    pending->reply->Error(pending->error);
  }
}
