#ifndef RUNNER_TRAY_ICON_H_
#define RUNNER_TRAY_ICON_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>
#include <windows.h>

#include <memory>
#include <optional>
#include <string>
#include <vector>

// The notification-area icon, and the rows in its menu.
//
// Hand-written for the same reason as the macOS one: a row here is a name, a
// sparkline and a line of readings, and a menu item's text is one line of one
// font. Windows draws anything else through owner-drawn items — the menu tells
// this class how big each row is (WM_MEASUREITEM) and then asks it to paint
// (WM_DRAWITEM) — which is the whole of the difference from an ordinary popup.
//
// Everything drawn is decided in Dart and arrives formatted; see `TrayModel`.
// Nothing here knows what a percentage is or what any of it means.
class TrayIcon {
 public:
  // Initializes process-wide UxTheme dark mode support before any window or
  // popup menu is created so TrackPopupMenu frames can adopt dark styling.
  static void InitDarkModeSupport();

  // `window` owns the message loop this listens on, and is what the menu is
  // posted from — a popup menu needs a window to send its notifications to.
  TrayIcon(HWND window, flutter::BinaryMessenger* messenger);
  ~TrayIcon();

  // The messages this answers, from the runner's own handler. Returns true
  // when the message was ours and should go no further.
  bool HandleMessage(UINT message, WPARAM wparam, LPARAM lparam,
                     LRESULT* result);

  // Removes the native resources. If a popup is running its nested message
  // loop, cleanup is completed when that loop returns.
  void Destroy();
  void NotifyOpen();
  bool IsMenuOpen() const { return menu_open_; }

  // The tray's own callback, and the two the owner-drawn items need. Kept
  // apart from `WM_APP` so the runner can forward exactly these.
  static constexpr UINT kCallbackMessage = WM_APP + 1;

 private:
  enum class ThemeMode { kSystem, kLight, kDark };

  struct MenuPalette {
    COLORREF background = 0;
    COLORREF selected_background = 0;
    COLORREF text = 0;
    COLORREF selected_text = 0;
    COLORREF detail_text = 0;
    COLORREF selected_detail_text = 0;
    COLORREF chart = 0;
    COLORREF selected_chart = 0;
    COLORREF separator = 0;
  };

  enum class ItemKind { kAction, kHeader, kSeparator, kServerRow, kCompactRow };

  struct MenuItem {
    ItemKind kind = ItemKind::kAction;
    UINT id = 0;
    std::wstring text;
    size_t row_index = 0;
  };

  struct Reading {
    std::wstring label;
    std::wstring value;
  };

  struct Row {
    std::string id;
    std::wstring name;
    std::wstring state;
    std::wstring label;
    std::vector<Reading> readings;
    std::vector<double> chart;
  };

  bool AddIcon();
  void ScheduleAddIconRetry();
  void CancelAddIconRetry();
  void RevealWindowFallback();
  bool OwnsMenuItem(UINT id, ULONG_PTR data) const;
  void ApplyMenuTheme(bool force);
  void ApplyMenuBackground();
  void AppendOwnerDrawItem(UINT type_flags, UINT state_flags, UINT id,
                           MenuItem item);
  void RefreshVisualResources();
  int Scale(int value) const;
  HFONT NameFont() const;
  HFONT DetailFont() const;
  void Update(const flutter::EncodableMap& payload);
  void DestroyNow();
  void ShowMenu();
  void Measure(MEASUREITEMSTRUCT* measure);
  void Draw(DRAWITEMSTRUCT* draw);
  bool OnCommand(UINT id);

  HWND window_ = nullptr;
  NOTIFYICONDATA icon_data_ = {};
  bool icon_added_ = false;
  bool modern_notifications_ = false;
  HICON icon_ = nullptr;
  HMENU menu_ = nullptr;
  HBRUSH menu_brush_ = nullptr;
  HFONT name_font_ = nullptr;
  HFONT detail_font_ = nullptr;
  bool compact_ = false;
  ThemeMode theme_mode_ = ThemeMode::kSystem;
  ThemeMode applied_theme_mode_ = ThemeMode::kSystem;
  bool theme_applied_ = false;
  bool dark_menu_ = false;
  bool high_contrast_ = false;
  MenuPalette palette_ = {};
  UINT taskbar_created_message_ = 0;
  UINT dpi_ = USER_DEFAULT_SCREEN_DPI;
  bool menu_open_ = false;
  bool destroy_pending_ = false;
  bool refresh_visuals_pending_ = false;
  bool add_icon_retry_scheduled_ = false;
  int add_icon_retry_count_ = 0;
  std::optional<flutter::EncodableMap> pending_payload_;

  // Indexed by the command id a menu item was given, which is how a click
  // finds the row it came from.
  std::vector<Row> rows_;

  // Every item in `menu_` is owner-drawn so non-row items and separators match
  // the active theme even when Windows's undocumented dark-menu hooks do not
  // apply on a given OS build or light-mode desktop.
  std::vector<MenuItem> items_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_TRAY_ICON_H_
