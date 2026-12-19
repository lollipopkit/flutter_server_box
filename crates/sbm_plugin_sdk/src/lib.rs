//! Standalone, zero-host-dependency SDK for ServerBox Wasm plugins.
//!
//! Defines the declarative and reactive UI schema (`UiSpec`, `UiNode`,
//! `UiDerived`, `UiActionSpec`, `UiActionResult`, `UiEffect`) shared as the
//! single source of truth between guest plugins and the host runtime
//! (`sbm_app_runtime`), without depending on any host internals or parsers.

use std::collections::BTreeMap;

#[doc(hidden)]
pub use serde as __serde;

pub mod helpers;
pub mod i18n;
pub mod store;

pub use helpers::{Payload, is_monitor_sudo_denied, shell, text};

use serde::{Deserialize, Serialize};
use serde_json::Value;

/// Single option used by `tabs`, `select`, and `chipGroup` primitives.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiOption {
    pub value: String,
    pub label: String,
}

impl UiOption {
    pub fn new(value: impl Into<String>, label: impl Into<String>) -> Self {
        Self { value: value.into(), label: label.into() }
    }
}

/// Single sort option used by `UiNode::Sort`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiSortOption {
    pub value: String,
    pub label: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub icon: Option<String>,
    /// Default direction when switching to this option (`Some(true)` =
    /// descending, `Some(false)` = ascending, `None` = preserve direction).
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub default_desc: Option<bool>,
}

impl UiSortOption {
    pub fn new(value: impl Into<String>, label: impl Into<String>) -> Self {
        Self { value: value.into(), label: label.into(), icon: None, default_desc: None }
    }

    pub fn desc(value: impl Into<String>, label: impl Into<String>) -> Self {
        Self { value: value.into(), label: label.into(), icon: None, default_desc: Some(true) }
    }

    pub fn asc(value: impl Into<String>, label: impl Into<String>) -> Self {
        Self { value: value.into(), label: label.into(), icon: None, default_desc: Some(false) }
    }

    pub fn with_icon(mut self, icon: impl Into<String>) -> Self {
        self.icon = Some(icon.into());
        self
    }
}

/// Semantic tone aligned with Monitor `desk/lk` tones and Flutter Material schemes.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub enum UiTone {
    #[default]
    Neutral,
    Primary,
    Success,
    Warning,
    Danger,
    Info,
}

/// Native confirmation prompt displayed by the host before executing a remote action.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiConfirmSpec {
    pub title: String,
    pub message: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub confirm_label: Option<String>,
    #[serde(default)]
    pub destructive: bool,
}

/// Declarative action executed either locally (0ms in Host reactive store) or
/// remotely via the plugin's `ui.action` Wasm export.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(
    tag = "kind",
    rename_all = "camelCase",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
pub enum UiActionSpec {
    /// Local 0ms store key assignment.
    Set { key: String, value: Value },
    /// Local 0ms boolean toggle on a store key.
    Toggle { key: String },
    /// Open a named modal sheet, optionally hydrating store keys first.
    OpenSheet {
        sheet: String,
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        set: BTreeMap<String, Value>,
        /// Copies `row[src_field]` -> `store[dest_key]` when triggered from a table row.
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        from_row: BTreeMap<String, String>,
    },
    /// Close the active modal sheet.
    CloseSheet,
    /// Push a named sub-page onto the native navigation stack.
    PushPage {
        page: String,
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        set: BTreeMap<String, Value>,
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        from_row: BTreeMap<String, String>,
    },
    /// Pop the active sub-page.
    PopPage,
    /// Copy text (supports `{{key}}` interpolation from store/row) to clipboard.
    Copy { text: String },
    /// Invoke Wasm `ui.action`, slicing only `send_keys` from the host store.
    Remote {
        action: String,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        send_keys: Vec<String>,
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        args: BTreeMap<String, Value>,
        /// Copies `row[src_field]` -> `payload[dest_key]` when triggered from a list/table row.
        #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
        from_row: BTreeMap<String, String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        confirm: Option<UiConfirmSpec>,
    },
}

impl UiActionSpec {
    pub fn set(key: impl Into<String>, value: impl Into<Value>) -> Self {
        Self::Set { key: key.into(), value: value.into() }
    }

    pub fn toggle(key: impl Into<String>) -> Self {
        Self::Toggle { key: key.into() }
    }

    pub fn open_sheet(sheet: impl Into<String>) -> Self {
        Self::OpenSheet {
            sheet: sheet.into(),
            set: BTreeMap::new(),
            from_row: BTreeMap::new(),
        }
    }

    pub fn push_page(page: impl Into<String>) -> Self {
        Self::PushPage {
            page: page.into(),
            set: BTreeMap::new(),
            from_row: BTreeMap::new(),
        }
    }

    pub fn copy(text: impl Into<String>) -> Self {
        Self::Copy { text: text.into() }
    }

    pub fn remote(action: impl Into<String>) -> Self {
        Self::Remote {
            action: action.into(),
            send_keys: Vec::new(),
            args: BTreeMap::new(),
            from_row: BTreeMap::new(),
            confirm: None,
        }
    }

    pub fn with_send_keys<I, S>(mut self, keys: I) -> Self
    where
        I: IntoIterator<Item = S>,
        S: Into<String>,
    {
        if let Self::Remote { send_keys, .. } = &mut self {
            *send_keys = keys.into_iter().map(Into::into).collect();
        }
        self
    }

    pub fn with_arg(mut self, key: impl Into<String>, value: impl Into<Value>) -> Self {
        if let Self::Remote { args, .. } = &mut self {
            args.insert(key.into(), value.into());
        }
        self
    }

    pub fn with_confirm(mut self, confirm: UiConfirmSpec) -> Self {
        if let Self::Remote { confirm: slot, .. } = &mut self {
            *slot = Some(confirm);
        }
        self
    }

    pub fn with_from_row(mut self, dest_key: impl Into<String>, row_field: impl Into<String>) -> Self {
        match &mut self {
            Self::OpenSheet { from_row, .. }
            | Self::PushPage { from_row, .. }
            | Self::Remote { from_row, .. } => {
                from_row.insert(dest_key.into(), row_field.into());
            }
            _ => {}
        }
        self
    }

    pub fn with_set(mut self, key: impl Into<String>, value: impl Into<Value>) -> Self {
        match &mut self {
            Self::OpenSheet { set, .. } | Self::PushPage { set, .. } => {
                set.insert(key.into(), value.into());
            }
            _ => {}
        }
        self
    }
}

fn default_true() -> bool {
    true
}

/// Single series bound to a `MetricStore` key (zero-copy) or inline/store values
/// inside [`UiNode::TimeSeriesChart`].
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiChartSeries {
    pub label: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub metric_key: Option<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub labels: Vec<(String, String)>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub values: Vec<f64>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub values_key: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub tone: Option<UiTone>,
}

impl UiChartSeries {
    pub fn metric(label: impl Into<String>, metric_key: impl Into<String>) -> Self {
        Self {
            label: label.into(),
            metric_key: Some(metric_key.into()),
            labels: Vec::new(),
            values: Vec::new(),
            values_key: None,
            tone: None,
        }
    }

    pub fn inline(label: impl Into<String>, values: Vec<f64>) -> Self {
        Self {
            label: label.into(),
            metric_key: None,
            labels: Vec::new(),
            values,
            values_key: None,
            tone: None,
        }
    }

    pub fn with_label(mut self, key: impl Into<String>, value: impl Into<String>) -> Self {
        self.labels.push((key.into(), value.into()));
        self
    }

    pub fn with_tone(mut self, tone: UiTone) -> Self {
        self.tone = Some(tone);
        self
    }

    pub fn with_fallback(mut self, values: Vec<f64>) -> Self {
        self.values = values;
        self
    }
}

/// One cell in [`UiNode::HeatGrid`] with normalized intensity (`0.0..=1.0`).
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiHeatCell {
    pub label: String,
    pub value: f64,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub display: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub tone: Option<UiTone>,
}

impl UiHeatCell {
    pub fn new(label: impl Into<String>, value: f64) -> Self {
        Self {
            label: label.into(),
            value,
            display: None,
            tone: None,
        }
    }

    pub fn with_display(mut self, display: impl Into<String>) -> Self {
        self.display = Some(display.into());
        self
    }

    pub fn with_tone(mut self, tone: UiTone) -> Self {
        self.tone = Some(tone);
        self
    }
}

/// Column definition for a virtualized, sortable, responsive `DataTable`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiDataColumn {
    pub key: String,
    pub label: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub flex: Option<u8>,
    #[serde(default)]
    pub numeric: bool,
    #[serde(default)]
    pub monospace: bool,
    #[serde(default)]
    pub badge: bool,
    #[serde(default)]
    pub progress: bool,
    #[serde(default)]
    pub sortable: bool,
    #[serde(default)]
    pub hide_on_narrow: bool,
}

impl UiDataColumn {
    pub fn new(key: impl Into<String>, label: impl Into<String>) -> Self {
        Self {
            key: key.into(),
            label: label.into(),
            flex: None,
            numeric: false,
            monospace: false,
            badge: false,
            progress: false,
            sortable: false,
            hide_on_narrow: false,
        }
    }

    pub fn flex(mut self, flex: u8) -> Self {
        self.flex = Some(flex);
        self
    }

    pub fn numeric(mut self) -> Self {
        self.numeric = true;
        self
    }

    pub fn monospace(mut self) -> Self {
        self.monospace = true;
        self
    }

    pub fn badge(mut self) -> Self {
        self.badge = true;
        self
    }

    pub fn progress(mut self) -> Self {
        self.progress = true;
        self
    }

    pub fn sortable(mut self) -> Self {
        self.sortable = true;
        self
    }

    pub fn hide_on_narrow(mut self) -> Self {
        self.hide_on_narrow = true;
        self
    }
}

/// Menu action rendered inside an `ItemList` row's native overflow menu.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiItemMenuAction {
    pub label: String,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub icon: Option<String>,
    #[serde(default)]
    pub destructive: bool,
    pub action: UiActionSpec,
}

/// Top-bar icon action registered by a plugin on the native page AppBar.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiHeaderAction {
    pub id: String,
    pub label: String,
    pub icon: String,
    pub action: UiActionSpec,
}

/// Primary floating action button (narrow) / toolbar button (wide) for a plugin page.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiFabSpec {
    pub label: String,
    pub icon: String,
    pub action: UiActionSpec,
}

/// Declarative UI node produced by a plugin's `sbm:app/ui` (`spec` or `card`).
#[allow(clippy::large_enum_variant)]
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(
    tag = "type",
    rename_all = "camelCase",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
pub enum UiNode {
    Column {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        spacing: Option<f32>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    Row {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        spacing: Option<f32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        justify: Option<String>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    Grid {
        columns: u8,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        spacing: Option<f32>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    Card {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle: Option<String>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    SettingsGroup {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title: Option<String>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    ListTile {
        title: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        leading_icon: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        trailing_text: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action_id: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    KvRow {
        label: String,
        #[serde(default)]
        value: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value_key: Option<String>,
        #[serde(default)]
        monospace: bool,
    },
    Stat {
        label: String,
        #[serde(default)]
        value: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        delta: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        delta_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tone: Option<UiTone>,
    },
    Badge {
        #[serde(default)]
        text: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        text_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tone: Option<UiTone>,
    },
    Text {
        #[serde(default)]
        text: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        text_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        style: Option<String>,
        #[serde(default)]
        monospace: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tone: Option<UiTone>,
    },
    Markdown {
        data: String,
    },
    LogView {
        #[serde(default)]
        lines: Vec<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        lines_key: Option<String>,
    },
    Progress {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value: Option<f32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        label: Option<String>,
    },
    Button {
        id: String,
        label: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        #[serde(default)]
        primary: bool,
        #[serde(default)]
        destructive: bool,
        #[serde(default)]
        disabled: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        disabled_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    Input {
        id: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        label: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        placeholder: Option<String>,
        #[serde(default)]
        value: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        #[serde(default)]
        obscure: bool,
    },
    Switch {
        id: String,
        label: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle: Option<String>,
        #[serde(default)]
        value: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    Table {
        columns: Vec<String>,
        #[serde(default)]
        rows: Vec<Vec<String>>,
    },
    Tabs {
        id: String,
        #[serde(default)]
        selected: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        options: Vec<UiOption>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    Select {
        id: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        label: Option<String>,
        #[serde(default)]
        value: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        options: Vec<UiOption>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    ChipGroup {
        id: String,
        #[serde(default)]
        selected: Vec<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        #[serde(default)]
        multi: bool,
        options: Vec<UiOption>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    /// Native search pill bound directly to a host store key for 0ms local filtering.
    SearchBar {
        id: String,
        bind: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        placeholder: Option<String>,
    },
    /// Compact sort-field + direction popup button bound directly to local store keys.
    Sort {
        id: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        bind: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        desc_bind: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value: Option<String>,
        #[serde(default)]
        descending: bool,
        options: Vec<UiSortOption>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    /// Virtualized, sortable, responsive table backed by a store/derived array key.
    DataTable {
        id: String,
        items_key: String,
        item_key: String,
        columns: Vec<UiDataColumn>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        sort_key_bind: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        sort_desc_bind: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        row_action: Option<UiActionSpec>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        empty_text: Option<String>,
        #[serde(default)]
        dense: bool,
    },
    /// Declarative conditional branch subscribed to a single store/derived key.
    Cond {
        key: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        equals: Option<Value>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        truthy: Option<bool>,
        #[serde(default)]
        then: Vec<UiNode>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        otherwise: Vec<UiNode>,
    },
    /// Uppercase section header with optional live item count and hairline divider.
    SectionHeader {
        label: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        count_key: Option<String>,
    },
    /// Compact highlight summary card (e.g. next scheduled run or active status).
    Banner {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        label: String,
        #[serde(default)]
        title: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        trailing: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        trailing_key: Option<String>,
        #[serde(default)]
        monospace: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tone: Option<UiTone>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
    /// Collapsible native card section (`ExpandTile`).
    Expand {
        title: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        #[serde(default)]
        children: Vec<UiNode>,
    },
    /// Data-driven native card list with responsive narrow/wide layout, inline
    /// switch, and overflow context menu.
    ItemList {
        id: String,
        items_key: String,
        item_key: String,
        title_field: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle_field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle_prefix: Option<String>,
        #[serde(default)]
        subtitle_monospace: bool,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        badge_field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tag_field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        meta_field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        enabled_field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        toggle_action: Option<UiActionSpec>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        row_action: Option<UiActionSpec>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        menu_actions: Vec<UiItemMenuAction>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        empty_text: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        empty_icon: Option<String>,
    },
    /// Compact inline sparkline bound to a `MetricStore` key or inline/store values.
    Sparkline {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        metric_key: Option<String>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        labels: Vec<(String, String)>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        window_secs: Option<u32>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        values: Vec<f64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        values_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        tone: Option<UiTone>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        height: Option<f32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        label: Option<String>,
    },
    /// Multi-series time-series chart reusing native `MetricChart` / `LineChart`.
    TimeSeriesChart {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title: Option<String>,
        series: Vec<UiChartSeries>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        window_secs: Option<u32>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        unit: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        y_max: Option<f64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        height: Option<f32>,
        #[serde(default = "default_true")]
        area_fill: bool,
    },
    /// Compact color-ramped grid for per-core CPU, disk mounts, or SMART health.
    HeatGrid {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title: Option<String>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        cells: Vec<UiHeatCell>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        cells_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        metric_prefix: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        max_value: Option<f64>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        columns: Option<u8>,
    },
    Divider,
    /// Renders nothing; when returned from `ui.card`, hides the entire card
    /// frame cleanly (e.g. optional hardware plugins on servers without that hardware).
    Hidden,
    Empty {
        title: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        subtitle_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        icon: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action_label: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        action: Option<UiActionSpec>,
    },
}

/// Pure, closed-set host-evaluated pipeline step for a reactive `UiDerived` node.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(
    tag = "op",
    rename_all = "camelCase",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
pub enum UiDerivedOp {
    /// Case-insensitive substring search across `fields` using `store[query_key]`.
    Search { query_key: String, fields: Vec<String> },
    /// Keeps object rows where `row[field]` equals `value` or `store[value_key]`.
    FilterEq {
        field: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        value_key: Option<String>,
        #[serde(default, skip_serializing_if = "Vec::is_empty")]
        ignore_values: Vec<String>,
    },
    /// Sorts object rows by `field` / `store[field_key]` ascending or descending.
    Sort {
        #[serde(default, skip_serializing_if = "Option::is_none")]
        field: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        field_key: Option<String>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        desc: Option<bool>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        desc_key: Option<String>,
        #[serde(default)]
        numeric: bool,
    },
    /// Returns the item count of a list as an integer.
    Count,
    /// Sums a numeric field across a list of objects.
    Sum { field: String },
    /// Finds the first object row where `row[field] == store[value_key]`.
    FindBy { field: String, value_key: String },
}

/// Reactive derived state node evaluated natively in the host DAG (Riverpod / Svelte 5).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiDerived {
    pub id: String,
    pub source: String,
    #[serde(default)]
    pub ops: Vec<UiDerivedOp>,
}

/// Named modal sheet bound to the reactive host store.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiSheetSpec {
    pub title: String,
    pub body: UiNode,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub submit_label: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub submit_action: Option<UiActionSpec>,
    #[serde(default)]
    pub destructive: bool,
}

/// Named sub-page pushed onto the native navigation stack.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiPageSpec {
    pub title: String,
    pub body: UiNode,
}

/// Managed periodic polling schedule owned by the host (single-flight).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiPollSpec {
    pub interval_ms: u32,
    pub action: String,
}

/// Top-level reactive specification returned once on mount / hot reload by `ui.spec`.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiSpec {
    #[serde(default = "default_spec_version")]
    pub version: u8,
    #[serde(default)]
    pub initial_state: BTreeMap<String, Value>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub derived: Vec<UiDerived>,
    pub root: UiNode,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub sheets: BTreeMap<String, UiSheetSpec>,
    #[serde(default, skip_serializing_if = "BTreeMap::is_empty")]
    pub pages: BTreeMap<String, UiPageSpec>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub init_action: Option<String>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub poll: Option<UiPollSpec>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub refresh_action: Option<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub header_actions: Vec<UiHeaderAction>,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub fab: Option<UiFabSpec>,
}

fn default_spec_version() -> u8 {
    1
}

/// Host-side UI effect emitted alongside a state patch by `ui.action`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(
    tag = "type",
    rename_all = "camelCase",
    rename_all_fields = "camelCase",
    deny_unknown_fields
)]
pub enum UiEffect {
    Toast {
        message: String,
        #[serde(default)]
        tone: UiTone,
    },
    OpenSheet { sheet: String },
    CloseSheet,
    PushPage { page: String },
    PopPage,
    Copy { text: String },
    Trigger { action: String },
    /// Launches a streaming `jobs.<method>` execution with live log viewer and cancel support.
    RunJob {
        method: String,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        args: Option<Value>,
        #[serde(default, skip_serializing_if = "Option::is_none")]
        title: Option<String>,
    },
}

/// Response envelope returned by `ui.action`: sparse state patch + UI side effects.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
pub struct UiActionResult {
    #[serde(default)]
    pub patch: BTreeMap<String, Value>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub effects: Vec<UiEffect>,
}

impl UiSpec {
    pub fn new(root: UiNode) -> Self {
        Self {
            version: 1,
            initial_state: BTreeMap::new(),
            derived: Vec::new(),
            root,
            sheets: BTreeMap::new(),
            pages: BTreeMap::new(),
            init_action: None,
            poll: None,
            refresh_action: None,
            header_actions: Vec::new(),
            fab: None,
        }
    }

    pub fn state(mut self, key: impl Into<String>, value: impl Into<Value>) -> Self {
        self.initial_state.insert(key.into(), value.into());
        self
    }

    pub fn derived(mut self, d: UiDerived) -> Self {
        self.derived.push(d);
        self
    }

    pub fn sheet(mut self, id: impl Into<String>, spec: UiSheetSpec) -> Self {
        self.sheets.insert(id.into(), spec);
        self
    }

    pub fn page(mut self, id: impl Into<String>, spec: UiPageSpec) -> Self {
        self.pages.insert(id.into(), spec);
        self
    }

    pub fn init_action(mut self, action: impl Into<String>) -> Self {
        self.init_action = Some(action.into());
        self
    }

    pub fn refresh_action(mut self, action: impl Into<String>) -> Self {
        self.refresh_action = Some(action.into());
        self
    }

    pub fn poll(mut self, interval_ms: u32, action: impl Into<String>) -> Self {
        self.poll = Some(UiPollSpec { interval_ms, action: action.into() });
        self
    }

    pub fn header_action(mut self, action: UiHeaderAction) -> Self {
        self.header_actions.push(action);
        self
    }

    pub fn fab(mut self, fab: UiFabSpec) -> Self {
        self.fab = Some(fab);
        self
    }

    pub fn to_json(&self) -> Result<String, serde_json::Error> {
        serde_json::to_string(self)
    }
}

impl UiActionResult {
    pub fn new() -> Self {
        Self::default()
    }

    /// Builds a `UiActionResult` whose `patch` contains all top-level fields of
    /// a JSON object (no-op for non-object values).
    pub fn from_object(obj: Value) -> Self {
        let mut res = Self::new();
        if let Value::Object(map) = obj {
            for (k, v) in map {
                res.patch.insert(k, v);
            }
        }
        res
    }

    pub fn set(mut self, key: impl Into<String>, value: impl Into<Value>) -> Self {
        self.patch.insert(key.into(), value.into());
        self
    }

    pub fn effect(mut self, effect: UiEffect) -> Self {
        self.effects.push(effect);
        self
    }

    pub fn toast(self, tone: UiTone, message: impl Into<String>) -> Self {
        self.effect(UiEffect::Toast { message: message.into(), tone })
    }

    pub fn close_sheet(self) -> Self {
        self.effect(UiEffect::CloseSheet)
    }

    pub fn run_job(
        self,
        method: impl Into<String>,
        args: Option<Value>,
        title: Option<String>,
    ) -> Self {
        self.effect(UiEffect::RunJob {
            method: method.into(),
            args,
            title,
        })
    }

    pub fn to_json(&self) -> Result<String, serde_json::Error> {
        serde_json::to_string(self)
    }
}

impl UiNode {
    pub fn column(spacing: f32, children: Vec<UiNode>) -> Self {
        Self::Column { spacing: Some(spacing), children }
    }

    pub fn row(spacing: f32, children: Vec<UiNode>) -> Self {
        Self::Row { spacing: Some(spacing), justify: None, children }
    }

    pub fn row_between(spacing: f32, children: Vec<UiNode>) -> Self {
        Self::Row { spacing: Some(spacing), justify: Some("between".into()), children }
    }

    pub fn grid(columns: u8, spacing: f32, children: Vec<UiNode>) -> Self {
        Self::Grid { columns, spacing: Some(spacing), children }
    }

    pub fn card(title: Option<impl Into<String>>, children: Vec<UiNode>) -> Self {
        Self::Card { title: title.map(Into::into), subtitle: None, children }
    }

    pub fn stat_bound(label: impl Into<String>, value_key: impl Into<String>, tone: Option<UiTone>) -> Self {
        Self::Stat {
            label: label.into(),
            value: String::new(),
            value_key: Some(value_key.into()),
            delta: None,
            delta_key: None,
            tone,
        }
    }

    pub fn kv_bound(label: impl Into<String>, value_key: impl Into<String>, monospace: bool) -> Self {
        Self::KvRow {
            label: label.into(),
            value: String::new(),
            value_key: Some(value_key.into()),
            monospace,
        }
    }

    pub fn search_bar(id: impl Into<String>, bind: impl Into<String>, placeholder: impl Into<String>) -> Self {
        Self::SearchBar {
            id: id.into(),
            bind: bind.into(),
            placeholder: Some(placeholder.into()),
        }
    }

    pub fn button_action(id: impl Into<String>, label: impl Into<String>, action: UiActionSpec) -> Self {
        Self::Button {
            id: id.into(),
            label: label.into(),
            icon: None,
            primary: false,
            destructive: false,
            disabled: false,
            disabled_key: None,
            action: Some(action),
        }
    }

    pub fn empty(title: impl Into<String>, icon: Option<impl Into<String>>) -> Self {
        Self::Empty {
            title: title.into(),
            subtitle: None,
            subtitle_key: None,
            icon: icon.map(Into::into),
            action_label: None,
            action: None,
        }
    }

    pub fn sparkline(metric_key: impl Into<String>) -> Self {
        Self::Sparkline {
            metric_key: Some(metric_key.into()),
            labels: Vec::new(),
            window_secs: Some(300),
            values: Vec::new(),
            values_key: None,
            tone: None,
            height: None,
            label: None,
        }
    }

    pub fn time_series_chart(
        title: Option<impl Into<String>>,
        series: Vec<UiChartSeries>,
        unit: Option<impl Into<String>>,
    ) -> Self {
        Self::TimeSeriesChart {
            title: title.map(Into::into),
            series,
            window_secs: Some(300),
            unit: unit.map(Into::into),
            y_max: None,
            height: None,
            area_fill: true,
        }
    }

    pub fn heat_grid(title: Option<impl Into<String>>, cells: Vec<UiHeatCell>) -> Self {
        Self::HeatGrid {
            title: title.map(Into::into),
            cells,
            cells_key: None,
            metric_prefix: None,
            max_value: None,
            columns: None,
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn builds_and_roundtrips_reactive_spec_and_action_result() {
        let spec = UiSpec::new(UiNode::column(
            12.0,
            vec![
                UiNode::search_bar("q", "query", "Filter items..."),
                UiNode::DataTable {
                    id: "tbl".into(),
                    items_key: "visibleRows".into(),
                    item_key: "id".into(),
                    columns: vec![
                        UiDataColumn::new("id", "ID").monospace().sortable(),
                        UiDataColumn::new("usage", "Usage").progress().sortable().numeric(),
                    ],
                    sort_key_bind: Some("sortKey".into()),
                    sort_desc_bind: Some("sortDesc".into()),
                    row_action: Some(
                        UiActionSpec::open_sheet("detail")
                            .with_from_row("selectedId", "id"),
                    ),
                    empty_text: Some("No matches".into()),
                    dense: false,
                },
            ],
        ))
        .state("query", "")
        .state("sortKey", "usage")
        .state("sortDesc", true)
        .state("rows", json!([]))
        .derived(UiDerived {
            id: "visibleRows".into(),
            source: "rows".into(),
            ops: vec![
                UiDerivedOp::Search {
                    query_key: "query".into(),
                    fields: vec!["id".into()],
                },
                UiDerivedOp::Sort {
                    field: None,
                    field_key: Some("sortKey".into()),
                    desc: None,
                    desc_key: Some("sortDesc".into()),
                    numeric: true,
                },
            ],
        })
        .init_action("refresh")
        .poll(2000, "refresh");

        let json_str = spec.to_json().unwrap();
        let parsed: UiSpec = serde_json::from_str(&json_str).unwrap();
        assert_eq!(parsed, spec);

        let res = UiActionResult::new()
            .set("loading", false)
            .toast(UiTone::Success, "Updated")
            .close_sheet();
        let res_parsed: UiActionResult = serde_json::from_str(&res.to_json().unwrap()).unwrap();
        assert_eq!(res_parsed, res);
    }

    #[test]
    fn golden_fixture_roundtrips_all_variants() {
        let raw: serde_json::Value = serde_json::from_str(include_str!(
            "../../sbm_app_runtime/tests/fixtures/ui_node_golden.json"
        ))
        .expect("valid golden fixture JSON");
        let spec: UiSpec = serde_json::from_value(raw["spec"].clone()).expect("sdk spec decode");
        let spec_roundtrip: UiSpec =
            serde_json::from_str(&spec.to_json().expect("sdk spec encode"))
                .expect("sdk spec re-decode");
        assert_eq!(spec_roundtrip, spec);

        let res: UiActionResult =
            serde_json::from_value(raw["actionResult"].clone()).expect("sdk actionResult decode");
        let res_roundtrip: UiActionResult =
            serde_json::from_str(&res.to_json().expect("sdk actionResult encode"))
                .expect("sdk actionResult re-decode");
        assert_eq!(res_roundtrip, res);
    }
}
