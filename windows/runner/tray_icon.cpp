#include "tray_icon.h"

#include "resource.h"

#include <shellapi.h>
#include <uxtheme.h>
#include <vssym32.h>
#include <windowsx.h>

#include <algorithm>
#include <cstring>
#include <cwchar>
#include <string>

namespace {

// Command ids for the menu. The rows take everything from kFirstRow upwards,
// so a click carries which server it was without a lookup table.
constexpr UINT kCmdOpen = 1;
constexpr UINT kCmdSettings = 2;
constexpr UINT kCmdQuit = 3;
constexpr UINT kFirstRow = 100;

constexpr int kLeading = 24;
constexpr int kTrailing = 12;
constexpr int kChartWidth = 60;
constexpr int kChartHeight = 18;
constexpr int kPadding = 5;
constexpr int kActionPadding = 6;
constexpr int kSeparatorHeight = 9;
constexpr int kLineGap = 1;
constexpr int kMinActionWidth = 160;
constexpr int kMinRowWidth = 240;
constexpr int kMaxRowWidth = 420;
constexpr UINT_PTR kAddIconRetryTimerId = 1;
constexpr UINT kAddIconRetryIntervalMs = 2000;
constexpr int kMaxAddIconRetries = 15;

template <typename T>
T LoadModuleFunction(HMODULE module, LPCSTR proc_name) {
  if (module == nullptr) return nullptr;
  const FARPROC address = GetProcAddress(module, proc_name);
  T function = nullptr;
  static_assert(sizeof(function) == sizeof(address));
  std::memcpy(&function, &address, sizeof(function));
  return function;
}

template <typename T>
T LoadUser32Function(const char* name) {
  return LoadModuleFunction<T>(GetModuleHandleW(L"user32.dll"), name);
}

enum class DarkMenuSupport {
  kNone,
  kAllowOnly1809,
  kPreferred1903Plus,
};

// Matches the undocumented uxtheme.dll ordinal 135 enum (Windows 10 1903+).
enum PreferredAppMode : int {
  kPreferredAppModeDefault = 0,
  kPreferredAppModeAllowDark = 1,
  kPreferredAppModeForceDark = 2,
  kPreferredAppModeForceLight = 3,
};

DarkMenuSupport QueryDarkMenuSupport() {
  using RtlGetNtVersionNumbersFn = void(WINAPI*)(DWORD*, DWORD*, DWORD*);
  static const RtlGetNtVersionNumbersFn rtl_get_nt_version_numbers =
      LoadModuleFunction<RtlGetNtVersionNumbersFn>(
          GetModuleHandleW(L"ntdll.dll"), "RtlGetNtVersionNumbers");
  if (rtl_get_nt_version_numbers == nullptr) return DarkMenuSupport::kNone;

  DWORD major = 0;
  DWORD minor = 0;
  DWORD build = 0;
  rtl_get_nt_version_numbers(&major, &minor, &build);
  build &= ~0xF0000000u;

  if (major > 10 || (major == 10 && build >= 18362)) {
    return DarkMenuSupport::kPreferred1903Plus;
  }
  if (major == 10 && build >= 17763) {
    return DarkMenuSupport::kAllowOnly1809;
  }
  return DarkMenuSupport::kNone;
}

struct UxThemeDarkApi {
  using RefreshImmersiveColorPolicyStateFn = void(WINAPI*)();
  using AllowDarkModeForWindowFn = bool(WINAPI*)(HWND, bool);
  using AllowDarkModeForAppFn = bool(WINAPI*)(bool);
  using SetPreferredAppModeFn = int(WINAPI*)(int);
  using FlushMenuThemesFn = void(WINAPI*)();
  using OpenThemeDataFn = HTHEME(WINAPI*)(HWND, LPCWSTR);
  using CloseThemeDataFn = HRESULT(WINAPI*)(HTHEME);
  using GetThemeColorFn = HRESULT(WINAPI*)(HTHEME, int, int, int, COLORREF*);

  DarkMenuSupport support = DarkMenuSupport::kNone;
  RefreshImmersiveColorPolicyStateFn refresh_immersive_color_policy_state =
      nullptr;
  AllowDarkModeForWindowFn allow_dark_mode_for_window = nullptr;
  AllowDarkModeForAppFn allow_dark_mode_for_app = nullptr;
  SetPreferredAppModeFn set_preferred_app_mode = nullptr;
  FlushMenuThemesFn flush_menu_themes = nullptr;
  OpenThemeDataFn open_theme_data = nullptr;
  CloseThemeDataFn close_theme_data = nullptr;
  GetThemeColorFn get_theme_color = nullptr;

  static const UxThemeDarkApi& Get() {
    static const UxThemeDarkApi api = Load();
    return api;
  }

 private:
  static UxThemeDarkApi Load() {
    UxThemeDarkApi api;
    api.support = QueryDarkMenuSupport();
    if (api.support == DarkMenuSupport::kNone) return api;

    HMODULE uxtheme = GetModuleHandleW(L"uxtheme.dll");
    if (uxtheme == nullptr) {
      uxtheme = LoadLibraryExW(L"uxtheme.dll", nullptr,
                               LOAD_LIBRARY_SEARCH_SYSTEM32);
    }
    if (uxtheme == nullptr) {
      api.support = DarkMenuSupport::kNone;
      return api;
    }

    api.refresh_immersive_color_policy_state =
        LoadModuleFunction<RefreshImmersiveColorPolicyStateFn>(
            uxtheme, MAKEINTRESOURCEA(104));
    api.allow_dark_mode_for_window =
        LoadModuleFunction<AllowDarkModeForWindowFn>(uxtheme,
                                                     MAKEINTRESOURCEA(133));
    if (api.support == DarkMenuSupport::kPreferred1903Plus) {
      api.set_preferred_app_mode = LoadModuleFunction<SetPreferredAppModeFn>(
          uxtheme, MAKEINTRESOURCEA(135));
    } else {
      api.allow_dark_mode_for_app = LoadModuleFunction<AllowDarkModeForAppFn>(
          uxtheme, MAKEINTRESOURCEA(135));
    }
    api.flush_menu_themes =
        LoadModuleFunction<FlushMenuThemesFn>(uxtheme, MAKEINTRESOURCEA(136));
    api.open_theme_data =
        LoadModuleFunction<OpenThemeDataFn>(uxtheme, "OpenThemeData");
    api.close_theme_data =
        LoadModuleFunction<CloseThemeDataFn>(uxtheme, "CloseThemeData");
    api.get_theme_color =
        LoadModuleFunction<GetThemeColorFn>(uxtheme, "GetThemeColor");

    const bool has_mode_setter =
        api.support == DarkMenuSupport::kPreferred1903Plus
            ? api.set_preferred_app_mode != nullptr
            : api.allow_dark_mode_for_app != nullptr;
    if (!has_mode_setter || api.allow_dark_mode_for_window == nullptr ||
        api.flush_menu_themes == nullptr) {
      api.support = DarkMenuSupport::kNone;
    }
    return api;
  }
};

struct DwmApi {
  using DwmSetWindowAttributeFn = HRESULT(WINAPI*)(HWND, DWORD, LPCVOID, DWORD);

  DwmSetWindowAttributeFn set_window_attribute = nullptr;

  static const DwmApi& Get() {
    static const DwmApi api = Load();
    return api;
  }

 private:
  static DwmApi Load() {
    DwmApi api;
    HMODULE dwmapi = GetModuleHandleW(L"dwmapi.dll");
    if (dwmapi == nullptr) {
      dwmapi = LoadLibraryExW(L"dwmapi.dll", nullptr,
                              LOAD_LIBRARY_SEARCH_SYSTEM32);
    }
    if (dwmapi != nullptr) {
      api.set_window_attribute =
          LoadModuleFunction<DwmSetWindowAttributeFn>(dwmapi,
                                                      "DwmSetWindowAttribute");
    }
    return api;
  }
};

constexpr DWORD kDwmwaUseImmersiveDarkModeBefore20H1 = 19;
constexpr DWORD kDwmwaUseImmersiveDarkMode = 20;
constexpr DWORD kDwmwaWindowCornerPreference = 33;
constexpr DWORD kDwmwaBorderColor = 34;
constexpr DWORD kDwmwcpRoundSmall = 3;
constexpr COLORREF kDwmwaColorDefault = 0xFFFFFFFFu;

void ApplyDwmWindowTheme(HWND hwnd, bool dark, bool high_contrast,
                         bool is_popup, COLORREF border_colour) {
  if (hwnd == nullptr) return;
  const auto& dwm = DwmApi::Get();
  if (dwm.set_window_attribute == nullptr) return;

  const BOOL use_dark = (!high_contrast && dark) ? TRUE : FALSE;
  if (FAILED(dwm.set_window_attribute(hwnd, kDwmwaUseImmersiveDarkMode,
                                      &use_dark, sizeof(use_dark)))) {
    dwm.set_window_attribute(hwnd, kDwmwaUseImmersiveDarkModeBefore20H1,
                             &use_dark, sizeof(use_dark));
  }

  if (is_popup) {
    const DWORD corner = kDwmwcpRoundSmall;
    dwm.set_window_attribute(hwnd, kDwmwaWindowCornerPreference, &corner,
                             sizeof(corner));
  }

  const COLORREF dwm_border =
      high_contrast ? kDwmwaColorDefault
                    : (dark ? border_colour : kDwmwaColorDefault);
  dwm.set_window_attribute(hwnd, kDwmwaBorderColor, &dwm_border,
                           sizeof(dwm_border));
}

constexpr wchar_t kPopupOrigProcProp[] = L"ServerBoxTrayOrigProc";
constexpr wchar_t kPopupBgProp[] = L"ServerBoxTrayBg";
constexpr wchar_t kPopupBorderProp[] = L"ServerBoxTrayBorder";

void PaintPopupMenuBorder(HWND hwnd, HDC dc, COLORREF bg, COLORREF border) {
  if (dc == nullptr) return;
  RECT win_rc = {};
  RECT client_rc = {};
  if (!GetWindowRect(hwnd, &win_rc) || !GetClientRect(hwnd, &client_rc)) return;

  POINT client_pts[2] = {{client_rc.left, client_rc.top},
                         {client_rc.right, client_rc.bottom}};
  MapWindowPoints(hwnd, nullptr, client_pts, 2);
  const RECT local_client = {
      client_pts[0].x - win_rc.left,
      client_pts[0].y - win_rc.top,
      client_pts[1].x - win_rc.left,
      client_pts[1].y - win_rc.top,
  };
  const RECT local_win = {0, 0, win_rc.right - win_rc.left,
                          win_rc.bottom - win_rc.top};

  const int saved = SaveDC(dc);
  ExcludeClipRect(dc, local_client.left, local_client.top, local_client.right,
                  local_client.bottom);
  const COLORREF prev_brush = SetDCBrushColor(dc, bg);
  FillRect(dc, &local_win, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
  HBRUSH frame_brush = CreateSolidBrush(border);
  if (frame_brush != nullptr) {
    FrameRect(dc, &local_win, frame_brush);
    DeleteObject(frame_brush);
  }
  if (prev_brush != CLR_INVALID) {
    SetDCBrushColor(dc, prev_brush);
  }
  if (saved != 0) RestoreDC(dc, saved);
}

LRESULT CALLBACK PopupMenuSubclassProc(HWND hwnd, UINT msg, WPARAM wparam,
                                       LPARAM lparam) {
  auto* orig_proc = reinterpret_cast<WNDPROC>(
      GetPropW(hwnd, kPopupOrigProcProp));
  const COLORREF bg = static_cast<COLORREF>(
      reinterpret_cast<ULONG_PTR>(GetPropW(hwnd, kPopupBgProp)));
  const COLORREF border = static_cast<COLORREF>(
      reinterpret_cast<ULONG_PTR>(GetPropW(hwnd, kPopupBorderProp)));

  if (msg == WM_NCDESTROY) {
    RemovePropW(hwnd, kPopupOrigProcProp);
    RemovePropW(hwnd, kPopupBgProp);
    RemovePropW(hwnd, kPopupBorderProp);
    if (orig_proc != nullptr) {
      SetWindowLongPtrW(hwnd, GWLP_WNDPROC,
                        reinterpret_cast<LONG_PTR>(orig_proc));
      return CallWindowProcW(orig_proc, hwnd, msg, wparam, lparam);
    }
    return DefWindowProcW(hwnd, msg, wparam, lparam);
  }

  if (msg == WM_NCPAINT) {
    HDC dc = GetWindowDC(hwnd);
    if (dc != nullptr) {
      PaintPopupMenuBorder(hwnd, dc, bg, border);
      ReleaseDC(hwnd, dc);
      return 0;
    }
  }

  if (msg == WM_PRINT && (lparam & PRF_NONCLIENT) != 0) {
    const LRESULT result =
        orig_proc != nullptr
            ? CallWindowProcW(orig_proc, hwnd, msg, wparam, lparam)
            : DefWindowProcW(hwnd, msg, wparam, lparam);
    PaintPopupMenuBorder(hwnd, reinterpret_cast<HDC>(wparam), bg, border);
    return result;
  }

  return orig_proc != nullptr
             ? CallWindowProcW(orig_proc, hwnd, msg, wparam, lparam)
             : DefWindowProcW(hwnd, msg, wparam, lparam);
}

struct PopupMenuThemeContext {
  COLORREF background = 0;
  COLORREF border = 0;
  bool dark = false;
  bool high_contrast = false;
  HHOOK hook = nullptr;
};

thread_local PopupMenuThemeContext* g_popup_theme_ctx = nullptr;

LRESULT CALLBACK PopupMenuCbtProc(int code, WPARAM wparam, LPARAM lparam) {
  PopupMenuThemeContext* ctx = g_popup_theme_ctx;
  if (code == HCBT_CREATEWND && ctx != nullptr) {
    HWND hwnd = reinterpret_cast<HWND>(wparam);
    wchar_t class_name[16] = {};
    if (hwnd != nullptr && GetClassNameW(hwnd, class_name, 16) == 6 &&
        std::wcscmp(class_name, L"#32768") == 0) {
      ApplyDwmWindowTheme(hwnd, ctx->dark, ctx->high_contrast,
                          /*is_popup=*/true, ctx->border);
      if (!ctx->high_contrast &&
          GetPropW(hwnd, kPopupOrigProcProp) == nullptr) {
        const LONG_PTR prev = SetWindowLongPtrW(
            hwnd, GWLP_WNDPROC,
            reinterpret_cast<LONG_PTR>(PopupMenuSubclassProc));
        if (prev != 0) {
          SetPropW(hwnd, kPopupOrigProcProp, reinterpret_cast<HANDLE>(prev));
          SetPropW(hwnd, kPopupBgProp,
                   reinterpret_cast<HANDLE>(static_cast<ULONG_PTR>(
                       ctx->background)));
          SetPropW(hwnd, kPopupBorderProp,
                   reinterpret_cast<HANDLE>(static_cast<ULONG_PTR>(
                       ctx->border)));
        }
      }
    }
  }
  return CallNextHookEx(ctx != nullptr ? ctx->hook : nullptr, code, wparam,
                        lparam);
}

class ScopedPopupMenuBorderHook {
 public:
  ScopedPopupMenuBorderHook(COLORREF background, COLORREF border, bool dark,
                            bool high_contrast)
      : previous_(g_popup_theme_ctx) {
    ctx_.background = background;
    ctx_.border = border;
    ctx_.dark = dark;
    ctx_.high_contrast = high_contrast;
    g_popup_theme_ctx = &ctx_;
    ctx_.hook = SetWindowsHookExW(WH_CBT, PopupMenuCbtProc, nullptr,
                                  GetCurrentThreadId());
  }

  ~ScopedPopupMenuBorderHook() {
    if (ctx_.hook != nullptr) {
      UnhookWindowsHookEx(ctx_.hook);
    }
    g_popup_theme_ctx = previous_;
  }

 private:
  PopupMenuThemeContext ctx_;
  PopupMenuThemeContext* previous_ = nullptr;
};

bool IsHighContrastEnabled() {
  HIGHCONTRASTW hc = {};
  hc.cbSize = sizeof(hc);
  return SystemParametersInfoW(SPI_GETHIGHCONTRAST, sizeof(hc), &hc, 0) !=
             FALSE &&
         (hc.dwFlags & HCF_HIGHCONTRASTON) != 0;
}

bool SystemAppsUseDarkMode() {
  DWORD apps_use_light = 1;
  DWORD size = sizeof(apps_use_light);
  const LONG status = RegGetValueW(
      HKEY_CURRENT_USER,
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
      L"AppsUseLightTheme", RRF_RT_REG_DWORD, nullptr, &apps_use_light, &size);
  if (status != ERROR_SUCCESS) return false;
  return apps_use_light == 0;
}

int ColourLuminance(COLORREF colour) {
  return (299 * GetRValue(colour) + 587 * GetGValue(colour) +
          114 * GetBValue(colour)) /
         1000;
}

bool IsPlausibleDarkMenuSurface(COLORREF colour) {
  const int luma = ColourLuminance(colour);
  return luma >= 0x10 && luma <= 0x35;
}

bool IsPlausibleDarkMenuText(COLORREF colour) {
  return ColourLuminance(colour) >= 0xA0;
}

UINT DpiForWindowCompat(HWND window) {
  using GetDpiForWindowFn = UINT(WINAPI*)(HWND);
  static const GetDpiForWindowFn get_dpi_for_window =
      LoadUser32Function<GetDpiForWindowFn>("GetDpiForWindow");
  if (get_dpi_for_window != nullptr && window != nullptr) {
    const UINT dpi = get_dpi_for_window(window);
    if (dpi != 0) return dpi;
  }

  HDC dc = GetDC(window);
  if (dc == nullptr) return USER_DEFAULT_SCREEN_DPI;
  const int dpi = GetDeviceCaps(dc, LOGPIXELSX);
  ReleaseDC(window, dc);
  return dpi > 0 ? static_cast<UINT>(dpi) : USER_DEFAULT_SCREEN_DPI;
}

UINT TrayDpi(HWND owner) {
  const HWND taskbar = FindWindowW(L"Shell_TrayWnd", nullptr);
  return DpiForWindowCompat(taskbar != nullptr ? taskbar : owner);
}

int SystemMetricForDpiCompat(int metric, UINT dpi) {
  using GetSystemMetricsForDpiFn = int(WINAPI*)(int, UINT);
  static const GetSystemMetricsForDpiFn get_system_metrics_for_dpi =
      LoadUser32Function<GetSystemMetricsForDpiFn>("GetSystemMetricsForDpi");
  if (get_system_metrics_for_dpi != nullptr) {
    return get_system_metrics_for_dpi(metric, dpi);
  }
  return GetSystemMetrics(metric);
}

bool ReadMenuMetrics(UINT dpi, NONCLIENTMETRICSW* metrics) {
  metrics->cbSize = sizeof(*metrics);
  using SystemParametersInfoForDpiFn = BOOL(WINAPI*)(UINT, UINT, PVOID, UINT,
                                                     UINT);
  static const SystemParametersInfoForDpiFn system_parameters_info_for_dpi =
      LoadUser32Function<SystemParametersInfoForDpiFn>(
          "SystemParametersInfoForDpi");
  if (system_parameters_info_for_dpi != nullptr) {
    return system_parameters_info_for_dpi(
               SPI_GETNONCLIENTMETRICS, sizeof(*metrics), metrics, 0, dpi) !=
           FALSE;
  }
  return SystemParametersInfoW(SPI_GETNONCLIENTMETRICS, sizeof(*metrics),
                               metrics, 0) != FALSE;
}

HICON LoadTrayIcon(UINT dpi) {
  const HINSTANCE instance = GetModuleHandleW(nullptr);
  if (instance == nullptr) return nullptr;
  return static_cast<HICON>(LoadImageW(
      instance, MAKEINTRESOURCEW(IDI_APP_ICON), IMAGE_ICON,
      SystemMetricForDpiCompat(SM_CXSMICON, dpi),
      SystemMetricForDpiCompat(SM_CYSMICON, dpi), LR_DEFAULTCOLOR));
}

std::wstring Widen(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int size = MultiByteToWideChar(CP_UTF8, 0, utf8.data(),
                                 static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring out(size, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()),
                      out.data(), size);
  return out;
}

const flutter::EncodableValue* Find(const flutter::EncodableMap& map,
                                    const char* key) {
  auto it = map.find(flutter::EncodableValue(key));
  return it == map.end() ? nullptr : &it->second;
}

std::string GetString(const flutter::EncodableMap& map, const char* key) {
  const auto* value = Find(map, key);
  if (value == nullptr) return std::string();
  const auto* str = std::get_if<std::string>(value);
  return str == nullptr ? std::string() : *str;
}

bool GetBool(const flutter::EncodableMap& map, const char* key) {
  const auto* value = Find(map, key);
  if (value == nullptr) return false;
  const auto* flag = std::get_if<bool>(value);
  return flag != nullptr && *flag;
}

// The colour of the dot. Only what is not ordinary gets a colour: a menu where
// every row is coloured is one where the colour has stopped meaning anything.
COLORREF DotColour(const std::wstring& state, bool dark) {
  if (dark) {
    if (state == L"ok") return RGB(0x45, 0xC4, 0x66);
    if (state == L"working") return RGB(0xF0, 0xA0, 0x38);
    if (state == L"failed") return RGB(0xF0, 0x52, 0x52);
    return RGB(0x8E, 0x8E, 0x8E);
  }
  if (state == L"ok") return RGB(0x35, 0xA8, 0x53);
  if (state == L"working") return RGB(0xE3, 0x8C, 0x22);
  if (state == L"failed") return RGB(0xD9, 0x3A, 0x3A);
  return RGB(0x9A, 0x9A, 0x9A);
}

}  // namespace

void TrayIcon::InitDarkModeSupport() {
  const auto& api = UxThemeDarkApi::Get();
  if (api.support == DarkMenuSupport::kPreferred1903Plus) {
    api.set_preferred_app_mode(kPreferredAppModeAllowDark);
    if (api.refresh_immersive_color_policy_state != nullptr) {
      api.refresh_immersive_color_policy_state();
    }
    api.flush_menu_themes();
  } else if (api.support == DarkMenuSupport::kAllowOnly1809) {
    api.allow_dark_mode_for_app(true);
    if (api.refresh_immersive_color_policy_state != nullptr) {
      api.refresh_immersive_color_policy_state();
    }
    api.flush_menu_themes();
  }
}

TrayIcon::TrayIcon(HWND window, flutter::BinaryMessenger* messenger)
    : window_(window) {
  taskbar_created_message_ = RegisterWindowMessageW(L"TaskbarCreated");
  channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      messenger, "tech.lolli.toolbox/tray",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const auto& call, auto result) {
        if (call.method_name() == "update") {
          const auto* payload =
              std::get_if<flutter::EncodableMap>(call.arguments());
          if (payload != nullptr) Update(*payload);
          result->Success();
        } else if (call.method_name() == "destroy") {
          Destroy();
          result->Success();
        } else {
          result->NotImplemented();
        }
      });

  RefreshVisualResources();
}

TrayIcon::~TrayIcon() {
  // The owning window keeps this object alive until a popup's nested message
  // loop has unwound. This is only a final guard for ordinary teardown.
  if (menu_open_) EndMenu();
  menu_open_ = false;
  DestroyNow();
  if (menu_brush_ != nullptr) DeleteObject(menu_brush_);
  if (name_font_ != nullptr) DeleteObject(name_font_);
  if (detail_font_ != nullptr) DeleteObject(detail_font_);
}

int TrayIcon::Scale(int value) const {
  return std::max(1, MulDiv(value, static_cast<int>(dpi_),
                            USER_DEFAULT_SCREEN_DPI));
}

HFONT TrayIcon::NameFont() const {
  return name_font_ != nullptr
             ? name_font_
             : static_cast<HFONT>(GetStockObject(DEFAULT_GUI_FONT));
}

HFONT TrayIcon::DetailFont() const {
  return detail_font_ != nullptr ? detail_font_ : NameFont();
}

void TrayIcon::ApplyMenuTheme(bool force) {
  const auto& api = UxThemeDarkApi::Get();
  const bool high_contrast = IsHighContrastEnabled();

  bool next_dark = false;
  int next_preferred_mode = kPreferredAppModeDefault;

  if (!high_contrast) {
    switch (theme_mode_) {
      case ThemeMode::kLight:
        next_preferred_mode = kPreferredAppModeForceLight;
        next_dark = false;
        break;
      case ThemeMode::kDark:
        next_preferred_mode = kPreferredAppModeForceDark;
        next_dark = true;
        break;
      case ThemeMode::kSystem:
        next_preferred_mode = kPreferredAppModeAllowDark;
        next_dark = SystemAppsUseDarkMode();
        break;
    }
  }

  const bool changed = !theme_applied_ || force ||
                       applied_theme_mode_ != theme_mode_ ||
                       dark_menu_ != next_dark ||
                       high_contrast_ != high_contrast;
  if (!changed) return;

  theme_applied_ = true;
  applied_theme_mode_ = theme_mode_;
  dark_menu_ = next_dark;
  high_contrast_ = high_contrast;

  if (api.support == DarkMenuSupport::kPreferred1903Plus) {
    const int target_mode =
        high_contrast ? kPreferredAppModeDefault : next_preferred_mode;
    // Windows 10 caches certain transitions directly to Default/ForceLight;
    // cycling through AllowDark ensures the mode switch takes effect.
    if (target_mode == kPreferredAppModeDefault ||
        target_mode == kPreferredAppModeForceLight) {
      api.set_preferred_app_mode(kPreferredAppModeAllowDark);
      if (api.refresh_immersive_color_policy_state != nullptr) {
        api.refresh_immersive_color_policy_state();
      }
    }
    api.set_preferred_app_mode(target_mode);
    if (api.refresh_immersive_color_policy_state != nullptr) {
      api.refresh_immersive_color_policy_state();
    }
    if (window_ != nullptr) {
      api.allow_dark_mode_for_window(window_, next_dark);
    }
    api.flush_menu_themes();
  } else if (api.support == DarkMenuSupport::kAllowOnly1809) {
    api.allow_dark_mode_for_app(!high_contrast && next_dark);
    if (api.refresh_immersive_color_policy_state != nullptr) {
      api.refresh_immersive_color_policy_state();
    }
    if (window_ != nullptr) {
      api.allow_dark_mode_for_window(window_, next_dark);
    }
    api.flush_menu_themes();
  }

  if (!dark_menu_) {
    palette_ = {
        GetSysColor(COLOR_MENU),
        GetSysColor(COLOR_HIGHLIGHT),
        GetSysColor(COLOR_MENUTEXT),
        GetSysColor(COLOR_HIGHLIGHTTEXT),
        GetSysColor(COLOR_GRAYTEXT),
        GetSysColor(COLOR_HIGHLIGHTTEXT),
        GetSysColor(COLOR_HOTLIGHT),
        GetSysColor(COLOR_HIGHLIGHTTEXT),
        high_contrast_ ? GetSysColor(COLOR_GRAYTEXT) : RGB(0xD9, 0xD9, 0xD9),
    };
  } else {
    // Matches the opaque surface and highlight of Windows 10/11
    // DarkMode_ImmersiveStart::Menu so owner-drawn items blend with the frame.
    palette_ = {
        RGB(0x2B, 0x2B, 0x2B), RGB(0x41, 0x41, 0x41), RGB(0xFF, 0xFF, 0xFF),
        RGB(0xFF, 0xFF, 0xFF), RGB(0xA6, 0xA6, 0xA6), RGB(0xD6, 0xD6, 0xD6),
        RGB(0x60, 0xCD, 0xFF), RGB(0xFF, 0xFF, 0xFF), RGB(0x45, 0x45, 0x45),
    };

    if (window_ != nullptr && api.open_theme_data != nullptr &&
        api.close_theme_data != nullptr && api.get_theme_color != nullptr) {
      HTHEME theme =
          api.open_theme_data(window_, L"DarkMode_ImmersiveStart::Menu");
      if (theme != nullptr) {
        COLORREF colour = 0;
        if (SUCCEEDED(api.get_theme_color(theme, MENU_POPUPBACKGROUND, 0,
                                          TMT_FILLCOLOR, &colour)) &&
            IsPlausibleDarkMenuSurface(colour)) {
          palette_.background = colour;
        }
        if (SUCCEEDED(api.get_theme_color(theme, MENU_POPUPITEM, MPI_NORMAL,
                                          TMT_TEXTCOLOR, &colour)) &&
            IsPlausibleDarkMenuText(colour)) {
          palette_.text = colour;
        }
        if (SUCCEEDED(api.get_theme_color(theme, MENU_POPUPITEM, MPI_HOT,
                                          TMT_TEXTCOLOR, &colour)) &&
            IsPlausibleDarkMenuText(colour)) {
          palette_.selected_text = colour;
        }
        api.close_theme_data(theme);
      }
    }
  }

  HBRUSH next_brush = CreateSolidBrush(palette_.background);
  if (next_brush != nullptr) {
    HBRUSH previous_brush = menu_brush_;
    menu_brush_ = next_brush;
    ApplyMenuBackground();
    if (previous_brush != nullptr) DeleteObject(previous_brush);
  }

  // Keep the main window's DWM dark mode and outer border aligned with the
  // app theme so Windows 11 does not draw a bright light-mode frame around it.
  ApplyDwmWindowTheme(window_, dark_menu_, high_contrast_, /*is_popup=*/false,
                      RGB(0x3A, 0x3A, 0x3A));
}

void TrayIcon::ApplyMenuBackground() {
  if (menu_ == nullptr || menu_brush_ == nullptr) return;
  MENUINFO info = {};
  info.cbSize = sizeof(info);
  info.fMask = MIM_BACKGROUND | MIM_APPLYTOSUBMENUS;
  info.hbrBack = menu_brush_;
  SetMenuInfo(menu_, &info);
}

void TrayIcon::AppendOwnerDrawItem(UINT type_flags, UINT state_flags, UINT id,
                                   MenuItem item) {
  if (menu_ == nullptr) return;
  item.id = id;
  items_.push_back(std::move(item));
  const UINT index = static_cast<UINT>(items_.size() - 1);
  // InsertMenuItemW preserves dwItemData for MFT_SEPARATOR | MFT_OWNERDRAW
  // items, whereas AppendMenuW ignores lpNewItem when MF_SEPARATOR is set.
  MENUITEMINFOW info = {};
  info.cbSize = sizeof(info);
  info.fMask = MIIM_FTYPE | MIIM_STATE | MIIM_ID | MIIM_DATA;
  info.fType = MFT_OWNERDRAW | type_flags;
  info.fState = state_flags;
  info.wID = id;
  info.dwItemData = static_cast<ULONG_PTR>(index);
  if (!InsertMenuItemW(menu_, index, TRUE, &info)) {
    items_.pop_back();
  }
}

void TrayIcon::RefreshVisualResources() {
  dpi_ = TrayDpi(window_);
  ApplyMenuTheme(/*force=*/true);

  // The menu's own font, at the notification area's DPI. An owner-drawn row
  // that picked a private font would be the one row ignoring system settings.
  NONCLIENTMETRICSW metrics = {};
  if (ReadMenuMetrics(dpi_, &metrics)) {
    HFONT next_name = CreateFontIndirectW(&metrics.lfMenuFont);
    LOGFONTW small_font = metrics.lfMenuFont;
    // 85% of the menu font, floored so it does not vanish on a small setting.
    small_font.lfHeight = std::min(
        -static_cast<LONG>(Scale(11)), small_font.lfHeight * 85 / 100);
    HFONT next_detail = CreateFontIndirectW(&small_font);
    if (next_name != nullptr && next_detail != nullptr) {
      if (name_font_ != nullptr) DeleteObject(name_font_);
      if (detail_font_ != nullptr) DeleteObject(detail_font_);
      name_font_ = next_name;
      detail_font_ = next_detail;
    } else {
      if (next_name != nullptr) DeleteObject(next_name);
      if (next_detail != nullptr) DeleteObject(next_detail);
    }
  }

  HICON next_icon = LoadTrayIcon(dpi_);
  if (next_icon == nullptr) return;
  if (icon_added_) {
    NOTIFYICONDATAW update = icon_data_;
    update.uFlags = NIF_ICON;
    update.hIcon = next_icon;
    if (!Shell_NotifyIconW(NIM_MODIFY, &update)) {
      DestroyIcon(next_icon);
      return;
    }
  }
  if (icon_ != nullptr) DestroyIcon(icon_);
  icon_ = next_icon;
  icon_data_.hIcon = icon_;
}

bool TrayIcon::AddIcon() {
  if (icon_added_) return true;

  if (icon_ == nullptr) {
    icon_ = LoadTrayIcon(dpi_);
    if (icon_ == nullptr) {
      ScheduleAddIconRetry();
      return false;
    }
  }

  icon_data_ = {};
  icon_data_.cbSize = sizeof(icon_data_);
  icon_data_.hWnd = window_;
  icon_data_.uID = 1;
  icon_data_.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP;
  icon_data_.uCallbackMessage = kCallbackMessage;
  icon_data_.hIcon = icon_;
  wcscpy_s(icon_data_.szTip, L"ServerBox");
  if (!Shell_NotifyIconW(NIM_ADD, &icon_data_)) {
    ScheduleAddIconRetry();
    return false;
  }

  CancelAddIconRetry();
  add_icon_retry_count_ = 0;
  icon_added_ = true;
  icon_data_.uVersion = NOTIFYICON_VERSION_4;
  modern_notifications_ =
      Shell_NotifyIconW(NIM_SETVERSION, &icon_data_) != FALSE;
  return true;
}

void TrayIcon::ScheduleAddIconRetry() {
  if (destroy_pending_ || window_ == nullptr) return;
  if (add_icon_retry_count_ >= kMaxAddIconRetries) {
    CancelAddIconRetry();
    RevealWindowFallback();
    return;
  }
  if (add_icon_retry_scheduled_) return;
  if (SetTimer(window_, kAddIconRetryTimerId, kAddIconRetryIntervalMs,
               nullptr) != 0) {
    add_icon_retry_scheduled_ = true;
  } else {
    RevealWindowFallback();
  }
}

void TrayIcon::CancelAddIconRetry() {
  if (!add_icon_retry_scheduled_) return;
  if (window_ != nullptr) {
    KillTimer(window_, kAddIconRetryTimerId);
  }
  add_icon_retry_scheduled_ = false;
}

void TrayIcon::RevealWindowFallback() {
  if (window_ == nullptr) return;
  if (!IsWindowVisible(window_)) {
    ShowWindow(window_, IsIconic(window_) ? SW_RESTORE : SW_SHOW);
    SetForegroundWindow(window_);
    NotifyOpen();
  }
}

bool TrayIcon::OwnsMenuItem(UINT id, ULONG_PTR data) const {
  if (!menu_open_ || menu_ == nullptr) return false;
  const size_t index = static_cast<size_t>(data);
  if (index >= items_.size() || items_[index].id != id) return false;

  MENUITEMINFOW info = {};
  info.cbSize = sizeof(info);
  info.fMask = MIIM_DATA | MIIM_FTYPE;
  if (!GetMenuItemInfoW(menu_, static_cast<UINT>(index), TRUE, &info)) {
    return false;
  }
  return (info.fType & MFT_OWNERDRAW) != 0 && info.dwItemData == data;
}

void TrayIcon::Destroy() {
  pending_payload_.reset();
  refresh_visuals_pending_ = false;
  if (menu_open_) {
    destroy_pending_ = true;
    EndMenu();
    return;
  }
  DestroyNow();
}

void TrayIcon::NotifyOpen() {
  if (channel_ != nullptr) {
    channel_->InvokeMethod("open", nullptr);
  }
}

void TrayIcon::DestroyNow() {
  destroy_pending_ = false;
  pending_payload_.reset();
  refresh_visuals_pending_ = false;
  CancelAddIconRetry();
  add_icon_retry_count_ = 0;
  if (icon_added_) {
    Shell_NotifyIconW(NIM_DELETE, &icon_data_);
    icon_added_ = false;
  }
  modern_notifications_ = false;
  if (icon_ != nullptr) {
    DestroyIcon(icon_);
    icon_ = nullptr;
  }
  if (menu_ != nullptr) {
    DestroyMenu(menu_);
    menu_ = nullptr;
  }
  items_.clear();
  rows_.clear();
}

void TrayIcon::Update(const flutter::EncodableMap& payload) {
  if (menu_open_) {
    // TrackPopupMenu runs a nested message loop, so status channel calls can
    // arrive while this menu is still being used. Keep its rows and itemData
    // stable until it closes, and retain only the freshest pending model.
    pending_payload_ = payload;
    return;
  }

  const auto* config_value = Find(payload, "config");
  const auto* config = config_value == nullptr
                           ? nullptr
                           : std::get_if<flutter::EncodableMap>(config_value);
  compact_ = config != nullptr && GetBool(*config, "compact");

  const std::string mode = GetString(payload, "themeMode");
  if (mode == "light") {
    theme_mode_ = ThemeMode::kLight;
  } else if (mode == "dark") {
    theme_mode_ = ThemeMode::kDark;
  } else {
    theme_mode_ = ThemeMode::kSystem;
  }
  ApplyMenuTheme(/*force=*/false);

  const auto* labels_value = Find(payload, "labels");
  const auto* labels = labels_value == nullptr
                           ? nullptr
                           : std::get_if<flutter::EncodableMap>(labels_value);
  const auto label_or = [labels](const char* key, const wchar_t* fallback) {
    if (labels == nullptr) return std::wstring(fallback);
    std::wstring label = Widen(GetString(*labels, key));
    return label.empty() ? std::wstring(fallback) : label;
  };
  const std::wstring open_label = label_or("open", L"Open ServerBox");
  const std::wstring servers_label = label_or("servers", L"Servers");
  const std::wstring empty_label = label_or("empty", L"Empty");
  const std::wstring settings_label = label_or("settings", L"Settings");
  const std::wstring quit_label = label_or("quit", L"Quit");

  rows_.clear();
  const auto* lines_value = Find(payload, "lines");
  const auto* lines =
      lines_value == nullptr ? nullptr : std::get_if<flutter::EncodableList>(lines_value);
  if (lines != nullptr) {
    for (const auto& entry : *lines) {
      const auto* line = std::get_if<flutter::EncodableMap>(&entry);
      if (line == nullptr) continue;
      Row row;
      row.id = GetString(*line, "id");
      row.name = Widen(GetString(*line, "name"));
      row.state = Widen(GetString(*line, "state"));
      row.label = Widen(GetString(*line, "label"));
      if (const auto* readings_value = Find(*line, "readings")) {
        if (const auto* readings =
                std::get_if<flutter::EncodableList>(readings_value)) {
          for (const auto& item : *readings) {
            const auto* reading = std::get_if<flutter::EncodableMap>(&item);
            if (reading == nullptr) continue;
            row.readings.push_back({Widen(GetString(*reading, "label")),
                                    Widen(GetString(*reading, "value"))});
          }
        }
      }
      if (const auto* chart_value = Find(*line, "chart")) {
        if (const auto* chart =
                std::get_if<flutter::EncodableList>(chart_value)) {
          for (const auto& sample : *chart) {
            if (const auto* value = std::get_if<double>(&sample)) {
              row.chart.push_back(*value);
            }
          }
        }
      }
      rows_.push_back(std::move(row));
    }
  }

  AddIcon();

  // Rebuilt whole, because that is what a menu is: there is no API for editing
  // one item, and the Dart side already withholds a push that changes nothing.
  if (menu_ != nullptr) DestroyMenu(menu_);
  items_.clear();
  menu_ = CreatePopupMenu();
  ApplyMenuBackground();

  AppendOwnerDrawItem(0, MFS_ENABLED, kCmdOpen,
                      {ItemKind::kAction, kCmdOpen, open_label});
  AppendOwnerDrawItem(MFT_SEPARATOR, MFS_DISABLED, 0, {ItemKind::kSeparator});

  AppendOwnerDrawItem(0, MFS_DISABLED | MFS_GRAYED, 0,
                      {ItemKind::kHeader, 0, servers_label});
  if (rows_.empty()) {
    AppendOwnerDrawItem(0, MFS_DISABLED | MFS_GRAYED, 0,
                        {ItemKind::kHeader, 0, empty_label});
  } else {
    for (size_t i = 0; i < rows_.size(); i++) {
      const UINT id = kFirstRow + static_cast<UINT>(i);
      if (compact_) {
        AppendOwnerDrawItem(0, MFS_ENABLED, id,
                            {ItemKind::kCompactRow, id, rows_[i].label, i});
      } else {
        // The index and not a pointer: `rows_` and `items_` are replaced on
        // every update, and a menu outliving one would be holding freed rows.
        AppendOwnerDrawItem(0, MFS_ENABLED, id,
                            {ItemKind::kServerRow, id, {}, i});
      }
    }
  }

  AppendOwnerDrawItem(MFT_SEPARATOR, MFS_DISABLED, 0, {ItemKind::kSeparator});
  AppendOwnerDrawItem(0, MFS_ENABLED, kCmdSettings,
                      {ItemKind::kAction, kCmdSettings, settings_label});
  AppendOwnerDrawItem(0, MFS_ENABLED, kCmdQuit,
                      {ItemKind::kAction, kCmdQuit, quit_label});
}

void TrayIcon::ShowMenu() {
  if (menu_ == nullptr || menu_open_) return;
  ApplyMenuTheme(/*force=*/false);
  const auto& api = UxThemeDarkApi::Get();
  if (api.flush_menu_themes != nullptr) {
    api.flush_menu_themes();
  }
  POINT cursor;
  GetCursorPos(&cursor);
  // Documented dance: the window has to be foreground or the menu never gets
  // a mouse-up and stays on screen after the pointer leaves it.
  SetForegroundWindow(window_);
  menu_open_ = true;
  UINT command = 0;
  {
    ScopedPopupMenuBorderHook border_hook(palette_.background,
                                          palette_.separator, dark_menu_,
                                          high_contrast_);
    command = TrackPopupMenu(
        menu_, TPM_RIGHTBUTTON | TPM_RETURNCMD | TPM_NONOTIFY, cursor.x,
        cursor.y, 0, window_, nullptr);
  }
  menu_open_ = false;
  PostMessage(window_, WM_NULL, 0, 0);
  if (destroy_pending_) {
    // A destroy request can arrive inside TrackPopupMenu's nested message
    // loop. The returned command belongs to the old rows and must not reach
    // Dart after their tray state has been torn down.
    DestroyNow();
    return;
  }
  if (command != 0) OnCommand(command);

  if (refresh_visuals_pending_) {
    refresh_visuals_pending_ = false;
    RefreshVisualResources();
  }
  auto pending = std::move(pending_payload_);
  pending_payload_.reset();
  if (pending.has_value()) Update(*pending);
}

void TrayIcon::Measure(MEASUREITEMSTRUCT* measure) {
  const size_t index = static_cast<size_t>(measure->itemData);
  if (index >= items_.size()) return;
  const MenuItem& item = items_[index];

  if (item.kind == ItemKind::kSeparator) {
    measure->itemHeight = Scale(kSeparatorHeight);
    measure->itemWidth = Scale(1);
    return;
  }

  HDC dc = GetDC(window_);
  if (dc == nullptr) {
    measure->itemHeight = Scale(28);
    measure->itemWidth =
        Scale(item.kind == ItemKind::kServerRow ? kMinRowWidth
                                                : kMinActionWidth);
    return;
  }

  HGDIOBJ previous = SelectObject(dc, NameFont());
  TEXTMETRIC name_metrics = {};
  GetTextMetrics(dc, &name_metrics);

  if (item.kind != ItemKind::kServerRow) {
    SIZE text_size = {};
    if (!item.text.empty()) {
      GetTextExtentPoint32W(dc, item.text.c_str(),
                            static_cast<int>(item.text.size()), &text_size);
    }
    SelectObject(dc, previous);
    ReleaseDC(window_, dc);
    measure->itemHeight = Scale(kActionPadding) * 2 + name_metrics.tmHeight;
    const int desired_width =
        Scale(kLeading) + text_size.cx + Scale(kTrailing);
    measure->itemWidth = std::clamp(desired_width, Scale(kMinActionWidth),
                                    Scale(kMaxRowWidth));
    return;
  }

  if (item.row_index >= rows_.size()) {
    SelectObject(dc, previous);
    ReleaseDC(window_, dc);
    return;
  }
  const Row& row = rows_[item.row_index];

  SIZE name_size = {};
  GetTextExtentPoint32W(dc, row.name.c_str(),
                        static_cast<int>(row.name.size()), &name_size);

  int detail_height = 0;
  int detail_width = 0;
  if (!row.readings.empty()) {
    SelectObject(dc, DetailFont());
    TEXTMETRIC detail_metrics = {};
    GetTextMetrics(dc, &detail_metrics);
    detail_height = detail_metrics.tmHeight;
    std::wstring detail;
    for (const auto& reading : row.readings) {
      if (!detail.empty()) detail += L"   ";
      detail += reading.label + L" " + reading.value;
    }
    SIZE detail_size = {};
    GetTextExtentPoint32W(dc, detail.c_str(), static_cast<int>(detail.size()),
                          &detail_size);
    detail_width = detail_size.cx;
  }
  SelectObject(dc, previous);
  ReleaseDC(window_, dc);

  measure->itemHeight = Scale(kPadding) * 2 + name_metrics.tmHeight +
                        (detail_height > 0 ? Scale(kLineGap) + detail_height
                                           : 0);
  const int text = std::max<int>(name_size.cx, detail_width);
  const int desired_width =
      Scale(kLeading) + text + Scale(kTrailing) +
      (row.chart.empty() ? 0 : Scale(kChartWidth + 8));
  measure->itemWidth = std::clamp(
      desired_width, Scale(kMinRowWidth), Scale(kMaxRowWidth));
}

void TrayIcon::Draw(DRAWITEMSTRUCT* draw) {
  const size_t index = static_cast<size_t>(draw->itemData);
  if (index >= items_.size()) return;
  const MenuItem& item = items_[index];

  HDC dc = draw->hDC;
  RECT rect = draw->rcItem;

  if (item.kind == ItemKind::kSeparator) {
    const COLORREF previous_brush_colour =
        SetDCBrushColor(dc, palette_.background);
    FillRect(dc, &rect, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
    const int line_height = Scale(1);
    const int line_y = rect.top + (rect.bottom - rect.top - line_height) / 2;
    RECT line_rect = {rect.left + Scale(8), line_y, rect.right - Scale(8),
                      line_y + line_height};
    SetDCBrushColor(dc, palette_.separator);
    FillRect(dc, &line_rect, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
    if (previous_brush_colour != CLR_INVALID) {
      SetDCBrushColor(dc, previous_brush_colour);
    }
    return;
  }

  const bool selectable = item.kind != ItemKind::kHeader;
  const bool selected = selectable && (draw->itemState & ODS_SELECTED) != 0;

  // Paint an opaque base on every WM_DRAWITEM. The UxTheme popup-item surface
  // can be partially transparent, so drawing it directly into the menu DC
  // causes its hot state to accumulate under RDP and on other composited
  // desktops when Windows reuses the existing pixels.
  const COLORREF bg_colour =
      selected ? palette_.selected_background : palette_.background;
  const COLORREF previous_brush_colour = SetDCBrushColor(dc, bg_colour);
  FillRect(dc, &rect, static_cast<HBRUSH>(GetStockObject(DC_BRUSH)));
  if (previous_brush_colour != CLR_INVALID) {
    SetDCBrushColor(dc, previous_brush_colour);
  }
  const COLORREF text_colour =
      item.kind == ItemKind::kHeader
          ? palette_.detail_text
          : (selected ? palette_.selected_text : palette_.text);
  SetBkMode(dc, TRANSPARENT);

  HGDIOBJ previous_font = SelectObject(dc, NameFont());
  if (item.kind != ItemKind::kServerRow) {
    RECT text_rect = {rect.left + Scale(kLeading), rect.top,
                      rect.right - Scale(kTrailing), rect.bottom};
    SetTextColor(dc, text_colour);
    DrawTextW(dc, item.text.c_str(), static_cast<int>(item.text.size()),
              &text_rect,
              DT_END_ELLIPSIS | DT_LEFT | DT_NOPREFIX | DT_SINGLELINE |
                  DT_VCENTER);
    SelectObject(dc, previous_font);
    return;
  }

  if (item.row_index >= rows_.size()) {
    SelectObject(dc, previous_font);
    return;
  }
  const Row& row = rows_[item.row_index];

  TEXTMETRIC name_metrics = {};
  GetTextMetrics(dc, &name_metrics);

  int detail_height = 0;
  std::wstring detail;
  if (!row.readings.empty()) {
    for (const auto& reading : row.readings) {
      if (!detail.empty()) detail += L"   ";
      detail += reading.label + L" " + reading.value;
    }
    SelectObject(dc, DetailFont());
    TEXTMETRIC detail_metrics = {};
    GetTextMetrics(dc, &detail_metrics);
    detail_height = detail_metrics.tmHeight;
    SelectObject(dc, NameFont());
  }

  const int text_left = rect.left + Scale(kLeading);
  const int chart_width = Scale(kChartWidth);
  const int chart_left = rect.right - Scale(kTrailing) - chart_width;
  const int text_right = row.chart.empty()
                             ? rect.right - Scale(kTrailing)
                             : chart_left - Scale(8);
  const int name_y = rect.top + Scale(kPadding);
  RECT name_rect = {text_left, name_y, text_right,
                    name_y + name_metrics.tmHeight};
  SetTextColor(dc, text_colour);
  DrawTextW(dc, row.name.c_str(), static_cast<int>(row.name.size()),
            &name_rect,
            DT_END_ELLIPSIS | DT_LEFT | DT_NOPREFIX | DT_SINGLELINE | DT_TOP);

  if (!detail.empty()) {
    SelectObject(dc, DetailFont());
    const COLORREF detail_colour =
        selected ? palette_.selected_detail_text : palette_.detail_text;
    SetTextColor(dc, detail_colour);
    const int detail_y =
        name_y + name_metrics.tmHeight + Scale(kLineGap);
    RECT detail_rect = {text_left, detail_y, text_right,
                        detail_y + detail_height};
    DrawTextW(dc, detail.c_str(), static_cast<int>(detail.size()),
              &detail_rect,
              DT_END_ELLIPSIS | DT_LEFT | DT_NOPREFIX | DT_SINGLELINE |
                  DT_TOP);
  }

  // A font glyph remains round under RDP and fractional DPI scaling, where a
  // seven-pixel GDI ellipse is reduced to a visible diamond.
  SelectObject(dc, NameFont());
  // On light mode the system highlight is saturated accent blue, so inverting
  // the dot to the highlight text colour keeps contrast; on dark mode the
  // hover surface is neutral grey and the status colour stays readable.
  SetTextColor(dc, selected && !dark_menu_ ? text_colour
                                           : DotColour(row.state, dark_menu_));
  RECT dot_rect = {rect.left + Scale(4), name_y,
                   rect.left + Scale(kLeading - 3),
                   name_y + name_metrics.tmHeight};
  DrawTextW(dc, L"●", 1, &dot_rect,
            DT_CENTER | DT_NOPREFIX | DT_SINGLELINE | DT_VCENTER);
  SelectObject(dc, previous_font);

  if (row.chart.size() < 2) return;

  const int chart_height = Scale(kChartHeight);
  const int chart_top =
      rect.top + (rect.bottom - rect.top - chart_height) / 2;
  std::vector<POINT> points;
  points.reserve(row.chart.size());
  for (size_t i = 0; i < row.chart.size(); i++) {
    const double value = std::clamp(row.chart[i], 0.0, 1.0);
    points.push_back(
        {chart_left +
             static_cast<int>(chart_width * i / (row.chart.size() - 1)),
         chart_top + chart_height - static_cast<int>(chart_height * value)});
  }
  HPEN pen = CreatePen(PS_SOLID, Scale(1),
                       selected ? palette_.selected_chart : palette_.chart);
  if (pen == nullptr) return;
  HGDIOBJ previous_chart_pen = SelectObject(dc, pen);
  Polyline(dc, points.data(), static_cast<int>(points.size()));
  SelectObject(dc, previous_chart_pen);
  DeleteObject(pen);
}

bool TrayIcon::OnCommand(UINT id) {
  if (channel_ == nullptr) return false;
  switch (id) {
    case kCmdOpen:
      channel_->InvokeMethod("open", nullptr);
      return true;
    case kCmdSettings:
      channel_->InvokeMethod("settings", nullptr);
      return true;
    case kCmdQuit:
      channel_->InvokeMethod("quit", nullptr);
      return true;
    default:
      break;
  }
  if (id < kFirstRow) return false;
  const size_t index = id - kFirstRow;
  if (index >= rows_.size()) return false;
  channel_->InvokeMethod(
      "server",
      std::make_unique<flutter::EncodableValue>(rows_[index].id));
  return true;
}

bool TrayIcon::HandleMessage(UINT message, WPARAM wparam, LPARAM lparam,
                             LRESULT* result) {
  if (taskbar_created_message_ != 0 && message == taskbar_created_message_) {
    // Explorer owns the notification area. When it restarts every registered
    // icon is lost, while this process still believes its previous add exists.
    const bool should_restore =
        !destroy_pending_ && (icon_added_ || menu_ != nullptr);
    CancelAddIconRetry();
    add_icon_retry_count_ = 0;
    icon_added_ = false;
    modern_notifications_ = false;
    if (should_restore) {
      RefreshVisualResources();
      AddIcon();
    }
    *result = 0;
    return true;
  }

  if (message == WM_TIMER && wparam == kAddIconRetryTimerId &&
      add_icon_retry_scheduled_) {
    CancelAddIconRetry();
    ++add_icon_retry_count_;
    if (!destroy_pending_ && !icon_added_) {
      AddIcon();
    }
    *result = 0;
    return true;
  }

  if (message == WM_DPICHANGED || message == WM_FONTCHANGE ||
      message == WM_SETTINGCHANGE || message == WM_DISPLAYCHANGE ||
      message == WM_THEMECHANGED || message == WM_SYSCOLORCHANGE) {
    if (menu_open_) {
      refresh_visuals_pending_ = true;
    } else {
      RefreshVisualResources();
    }
    // Flutter and its plugins also need these system notifications.
    return false;
  }

  switch (message) {
    case kCallbackMessage: {
      const bool ours = modern_notifications_
                            ? HIWORD(lparam) == icon_data_.uID
                            : wparam == icon_data_.uID;
      if (!ours) return false;
      const UINT event = modern_notifications_ ? LOWORD(lparam)
                                               : static_cast<UINT>(lparam);
      // Either button opens the menu. A left click on Windows usually shows
      // the window instead — but this icon exists to be read, and what there
      // is to read is in the menu.
      if (event == WM_LBUTTONUP || event == WM_RBUTTONUP ||
          event == WM_CONTEXTMENU || event == NIN_SELECT ||
          event == NIN_KEYSELECT) {
        ShowMenu();
      }
      *result = 0;
      return true;
    }
    case WM_MEASUREITEM: {
      auto* measure = reinterpret_cast<MEASUREITEMSTRUCT*>(lparam);
      if (measure == nullptr || measure->CtlType != ODT_MENU ||
          !OwnsMenuItem(measure->itemID, measure->itemData)) {
        return false;
      }
      Measure(measure);
      *result = TRUE;
      return true;
    }
    case WM_DRAWITEM: {
      auto* draw = reinterpret_cast<DRAWITEMSTRUCT*>(lparam);
      if (draw == nullptr || draw->CtlType != ODT_MENU ||
          reinterpret_cast<HMENU>(draw->hwndItem) != menu_ ||
          !OwnsMenuItem(draw->itemID, draw->itemData)) {
        return false;
      }
      Draw(draw);
      *result = TRUE;
      return true;
    }
    default:
      return false;
  }
}
