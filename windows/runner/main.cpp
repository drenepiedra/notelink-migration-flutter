#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include "flutter_window.h"
#include "utils.h"

namespace {
constexpr const wchar_t kWindowTitle[] = L"NoteLink";
constexpr const wchar_t kWindowClass[] = L"FLUTTER_RUNNER_WIN32_WINDOW";
}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // One copy at a time: every copy keeps the notes in memory and writes them
  // all, so two open windows would overwrite each other's changes.
  HANDLE single_instance =
      ::CreateMutexW(nullptr, TRUE, L"Local\\DannStone.NoteLink");
  if (single_instance && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    if (HWND open = ::FindWindowW(kWindowClass, kWindowTitle)) {
      if (::IsIconic(open)) {
        ::ShowWindow(open, SW_RESTORE);
      }
      ::SetForegroundWindow(open);
    }
    return EXIT_SUCCESS;
  }

  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  // Centered, and never bigger than the screen without the taskbar. The window
  // takes logical pixels, so the screen is converted from physical ones.
  RECT area = {0, 0, 1280, 720};
  ::SystemParametersInfoW(SPI_GETWORKAREA, 0, &area, 0);
  const int dpi = static_cast<int>(::GetDpiForSystem());
  const int area_width = ::MulDiv(area.right - area.left, 96, dpi);
  const int area_height = ::MulDiv(area.bottom - area.top, 96, dpi);
  const int width = area_width < 1100 ? area_width : 1100;
  const int height = area_height < 740 ? area_height : 740;
  Win32Window::Point origin(
      ::MulDiv(area.left, 96, dpi) + (area_width - width) / 2,
      ::MulDiv(area.top, 96, dpi) + (area_height - height) / 2);
  Win32Window::Size size(width, height);
  if (!window.Create(kWindowTitle, origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
