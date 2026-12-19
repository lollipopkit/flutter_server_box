//! Declarative and reactive native UI schema validation shared between
//! Flutter (`fl_lib` + Riverpod) and Monitor (`desk/lk` + Svelte 5) renderers.
//!
//! All wire types live in the zero-host-dependency `sbm_plugin_sdk` crate and
//! are re-exported here as the single source of truth; this module enforces
//! structural, size, depth, identifier, and DAG acyclicity bounds on untrusted
//! plugin output across both string and structured `serde_json::Value` paths.

use std::collections::{BTreeMap, HashMap, HashSet};

use serde_json::Value;

pub use sbm_plugin_sdk::*;

pub const MAX_UI_DEPTH: usize = 16;
pub const MAX_UI_NODES: usize = 512;
pub const MAX_UI_JSON_BYTES: usize = 512 * 1024;
pub const MAX_UI_TEXT_BYTES: usize = 256 * 1024;
pub const MAX_ACTION_RESULT_BYTES: usize = 2 * 1024 * 1024;
pub const MAX_VALUE_DEPTH: usize = 12;
pub const MAX_LOG_LINES: usize = 1000;
pub const MAX_TABLE_COLS: usize = 16;
pub const MAX_TABLE_ROWS: usize = 200;
pub const MAX_DATA_ROWS: usize = 2000;
pub const MAX_OPTIONS: usize = 64;
pub const MAX_GRID_COLS: u8 = 6;
pub const MAX_HEAT_GRID_COLS: u8 = 8;
pub const MAX_CHART_SERIES: usize = 6;
pub const MAX_INLINE_CHART_POINTS: usize = 300;
pub const MAX_HEAT_CELLS: usize = 256;
pub const MAX_CHART_LABELS: usize = 8;
pub const MAX_SPACING: f32 = 64.0;
pub const MAX_STORE_KEYS: usize = 64;
pub const MAX_DERIVED_NODES: usize = 32;
pub const MAX_DERIVED_OPS: usize = 8;
pub const MAX_SHEETS: usize = 16;
pub const MAX_PAGES: usize = 16;
pub const MAX_HEADER_ACTIONS: usize = 6;
pub const MAX_MENU_ACTIONS: usize = 12;
pub const MAX_EFFECTS: usize = 8;
pub const MIN_POLL_MS: u32 = 1_000;
pub const MAX_POLL_MS: u32 = 3_600_000;

struct ValidationState<'a> {
    nodes: usize,
    text_bytes: usize,
    input_ids: HashSet<&'a str>,
    sheets: Option<&'a BTreeMap<String, UiSheetSpec>>,
    pages: Option<&'a BTreeMap<String, UiPageSpec>>,
}

impl<'a> ValidationState<'a> {
    fn account_text(&mut self, s: &str) -> Result<(), String> {
        self.text_bytes = self.text_bytes.saturating_add(s.len());
        if self.text_bytes > MAX_UI_TEXT_BYTES {
            return Err(format!("UI tree exceeds max text payload {MAX_UI_TEXT_BYTES} bytes"));
        }
        Ok(())
    }

    fn account_opt(&mut self, s: &Option<String>) -> Result<(), String> {
        if let Some(v) = s {
            self.account_text(v)?;
        }
        Ok(())
    }

    fn account_opt_ident(&mut self, label: &str, s: &Option<String>) -> Result<(), String> {
        if let Some(v) = s {
            if !valid_ident(v) {
                return Err(format!("invalid {label}: {v}"));
            }
            self.account_text(v)?;
        }
        Ok(())
    }
}

fn check_spacing(spacing: Option<f32>) -> Result<(), String> {
    if let Some(v) = spacing
        && (!v.is_finite() || !(0.0..=MAX_SPACING).contains(&v))
    {
        return Err(format!("spacing must be finite and within 0..={MAX_SPACING}"));
    }
    Ok(())
}

fn valid_ident(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 64
        && s.bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-' || b == b'.')
}

/// Recursively bounds arbitrary JSON values (depth, nested array length, map
/// size, and total estimated byte weight) so structured WIT values or nested
/// arrays cannot bypass payload DoS caps.
fn validate_json_value(
    v: &Value,
    depth: usize,
    max_bytes: usize,
    max_array_len: usize,
    acc_bytes: &mut usize,
) -> Result<(), String> {
    if depth > MAX_VALUE_DEPTH {
        return Err(format!("JSON value exceeds max depth {MAX_VALUE_DEPTH}"));
    }
    let add = |acc: &mut usize, n: usize| -> Result<(), String> {
        *acc = acc.saturating_add(n);
        if *acc > max_bytes {
            return Err(format!("JSON payload exceeds max size {max_bytes} bytes"));
        }
        Ok(())
    };
    match v {
        Value::Null | Value::Bool(_) => add(acc_bytes, 4),
        Value::Number(n) => {
            if let Some(f) = n.as_f64()
                && !f.is_finite()
            {
                return Err("non-finite JSON number".into());
            }
            add(acc_bytes, 8)
        }
        Value::String(s) => add(acc_bytes, s.len().saturating_add(2)),
        Value::Array(arr) => {
            if arr.len() > max_array_len {
                return Err(format!("array exceeds max length {max_array_len}"));
            }
            add(acc_bytes, 2)?;
            for item in arr {
                validate_json_value(item, depth + 1, max_bytes, max_array_len, acc_bytes)?;
            }
            Ok(())
        }
        Value::Object(map) => {
            if map.len() > MAX_STORE_KEYS {
                return Err(format!("object exceeds max keys {MAX_STORE_KEYS}"));
            }
            add(acc_bytes, 2)?;
            for (k, val) in map {
                add(acc_bytes, k.len().saturating_add(3))?;
                validate_json_value(val, depth + 1, max_bytes, max_array_len, acc_bytes)?;
            }
            Ok(())
        }
    }
}

/// Bounds total serialized byte size of an arbitrary `serde_json::Value` before
/// deserialization on non-string WIT return paths.
fn check_raw_value_bytes(v: &Value, max_bytes: usize) -> Result<(), String> {
    fn walk(v: &Value, depth: usize, max_bytes: usize, acc: &mut usize) -> Result<(), String> {
        if depth > MAX_UI_DEPTH + MAX_VALUE_DEPTH {
            return Err("JSON payload nested too deep".into());
        }
        let add = |acc: &mut usize, n: usize| -> Result<(), String> {
            *acc = acc.saturating_add(n);
            if *acc > max_bytes {
                return Err(format!("JSON payload exceeds max size {max_bytes} bytes"));
            }
            Ok(())
        };
        match v {
            Value::Null | Value::Bool(_) => add(acc, 4),
            Value::Number(_) => add(acc, 8),
            Value::String(s) => add(acc, s.len().saturating_add(2)),
            Value::Array(arr) => {
                add(acc, 2)?;
                for item in arr {
                    walk(item, depth + 1, max_bytes, acc)?;
                }
                Ok(())
            }
            Value::Object(map) => {
                add(acc, 2)?;
                for (k, val) in map {
                    add(acc, k.len().saturating_add(3))?;
                    walk(val, depth + 1, max_bytes, acc)?;
                }
                Ok(())
            }
        }
    }
    let mut acc = 0usize;
    walk(v, 0, max_bytes, &mut acc)
}

/// Validates node depth, total node count, text payload size, and structural
/// invariants so untrusted plugins cannot crash or OOM host renderers.
pub fn validate_tree(root: &UiNode) -> Result<usize, String> {
    let mut state = ValidationState {
        nodes: 0,
        text_bytes: 0,
        input_ids: HashSet::new(),
        sheets: None,
        pages: None,
    };
    validate_node(root, 0, &mut state)?;
    Ok(state.nodes)
}

/// Enforces `sbm:app/metrics` namespace isolation on declarative UI metric
/// bindings (`Sparkline`, `TimeSeriesChart`, `HeatGrid`) so unprivileged
/// plugins cannot use host UI widgets to read `core.*` or other plugins' metrics.
pub fn validate_tree_metric_permissions(
    root: &UiNode,
    plugin_id: &str,
    has_status_permission: bool,
) -> Result<(), String> {
    if has_status_permission {
        return Ok(());
    }
    let own_prefix = format!("plugin.{plugin_id}.");
    check_node_metric_permissions(root, &own_prefix)
}

/// Enforces `sbm:app/metrics` namespace isolation across a reactive [`UiSpec`]
/// (`root`, `sheets`, and `pages`).
pub fn validate_spec_metric_permissions(
    spec: &UiSpec,
    plugin_id: &str,
    has_status_permission: bool,
) -> Result<(), String> {
    if has_status_permission {
        return Ok(());
    }
    let own_prefix = format!("plugin.{plugin_id}.");
    check_node_metric_permissions(&spec.root, &own_prefix)?;
    for sheet in spec.sheets.values() {
        check_node_metric_permissions(&sheet.body, &own_prefix)?;
    }
    for page in spec.pages.values() {
        check_node_metric_permissions(&page.body, &own_prefix)?;
    }
    Ok(())
}

fn check_node_metric_permissions(node: &UiNode, own_prefix: &str) -> Result<(), String> {
    match node {
        UiNode::Column { children, .. }
        | UiNode::Row { children, .. }
        | UiNode::Grid { children, .. }
        | UiNode::Card { children, .. }
        | UiNode::SettingsGroup { children, .. }
        | UiNode::Expand { children, .. } => {
            for child in children {
                check_node_metric_permissions(child, own_prefix)?;
            }
        }
        UiNode::Cond { then, otherwise, .. } => {
            for child in then {
                check_node_metric_permissions(child, own_prefix)?;
            }
            for child in otherwise {
                check_node_metric_permissions(child, own_prefix)?;
            }
        }
        UiNode::Sparkline { metric_key: Some(k), .. } => {
            if !k.starts_with(own_prefix) {
                return Err(format!("sparkline metricKey `{k}` requires `status` permission"));
            }
        }
        UiNode::TimeSeriesChart { series, .. } => {
            for s in series {
                if let Some(ref k) = s.metric_key
                    && !k.starts_with(own_prefix)
                {
                    return Err(format!("timeSeriesChart metricKey `{k}` requires `status` permission"));
                }
            }
        }
        UiNode::HeatGrid { metric_prefix: Some(p), .. } if !p.starts_with(own_prefix) => {
            return Err(format!("heatGrid metricPrefix `{p}` requires `status` permission"));
        }
        _ => {}
    }
    Ok(())
}

fn validate_action<'a>(action: &'a UiActionSpec, state: &mut ValidationState<'a>) -> Result<(), String> {
    match action {
        UiActionSpec::Set { key, value } => {
            if !valid_ident(key) {
                return Err(format!("invalid action key: {key}"));
            }
            state.account_text(key)?;
            validate_json_value(value, 0, MAX_UI_TEXT_BYTES, MAX_OPTIONS, &mut state.text_bytes)?;
        }
        UiActionSpec::Toggle { key } => {
            if !valid_ident(key) {
                return Err(format!("invalid toggle key: {key}"));
            }
            state.account_text(key)?;
        }
        UiActionSpec::OpenSheet { sheet, set, from_row } => {
            if !valid_ident(sheet) {
                return Err(format!("invalid sheet id: {sheet}"));
            }
            if let Some(sheets) = state.sheets
                && !sheets.contains_key(sheet)
            {
                return Err(format!("action references unknown sheet: {sheet}"));
            }
            if set.len() > MAX_STORE_KEYS {
                return Err(format!("openSheet.set exceeds max {MAX_STORE_KEYS}"));
            }
            if from_row.len() > MAX_STORE_KEYS {
                return Err(format!("openSheet.fromRow exceeds max {MAX_STORE_KEYS}"));
            }
            state.account_text(sheet)?;
            for (k, v) in set {
                if !valid_ident(k) {
                    return Err(format!("invalid sheet set key: {k}"));
                }
                state.account_text(k)?;
                validate_json_value(v, 0, MAX_UI_TEXT_BYTES, MAX_OPTIONS, &mut state.text_bytes)?;
            }
            for (k, f) in from_row {
                if !valid_ident(k) || !valid_ident(f) {
                    return Err(format!("invalid fromRow mapping: {k} <- {f}"));
                }
                state.account_text(k)?;
                state.account_text(f)?;
            }
        }
        UiActionSpec::CloseSheet | UiActionSpec::PopPage => {}
        UiActionSpec::PushPage { page, set, from_row } => {
            if !valid_ident(page) {
                return Err(format!("invalid page id: {page}"));
            }
            if let Some(pages) = state.pages
                && !pages.contains_key(page)
            {
                return Err(format!("action references unknown page: {page}"));
            }
            if set.len() > MAX_STORE_KEYS {
                return Err(format!("pushPage.set exceeds max {MAX_STORE_KEYS}"));
            }
            if from_row.len() > MAX_STORE_KEYS {
                return Err(format!("pushPage.fromRow exceeds max {MAX_STORE_KEYS}"));
            }
            state.account_text(page)?;
            for (k, v) in set {
                if !valid_ident(k) {
                    return Err(format!("invalid page set key: {k}"));
                }
                state.account_text(k)?;
                validate_json_value(v, 0, MAX_UI_TEXT_BYTES, MAX_OPTIONS, &mut state.text_bytes)?;
            }
            for (k, f) in from_row {
                if !valid_ident(k) || !valid_ident(f) {
                    return Err(format!("invalid fromRow mapping: {k} <- {f}"));
                }
                state.account_text(k)?;
                state.account_text(f)?;
            }
        }
        UiActionSpec::Copy { text } => state.account_text(text)?,
        UiActionSpec::Remote { action, send_keys, args, from_row, confirm } => {
            if !valid_ident(action) {
                return Err(format!("invalid remote action name: {action}"));
            }
            state.account_text(action)?;
            if send_keys.len() > MAX_STORE_KEYS {
                return Err(format!("sendKeys exceeds max {MAX_STORE_KEYS}"));
            }
            if args.len() > MAX_STORE_KEYS {
                return Err(format!("remote args exceeds max {MAX_STORE_KEYS}"));
            }
            if from_row.len() > MAX_STORE_KEYS {
                return Err(format!("remote fromRow exceeds max {MAX_STORE_KEYS}"));
            }
            for k in send_keys {
                if !valid_ident(k) {
                    return Err(format!("invalid sendKey: {k}"));
                }
                state.account_text(k)?;
            }
            for (k, v) in args {
                if !valid_ident(k) {
                    return Err(format!("invalid remote arg key: {k}"));
                }
                state.account_text(k)?;
                validate_json_value(v, 0, MAX_UI_TEXT_BYTES, MAX_OPTIONS, &mut state.text_bytes)?;
            }
            for (k, f) in from_row {
                if !valid_ident(k) || !valid_ident(f) {
                    return Err(format!("invalid remote fromRow mapping: {k} <- {f}"));
                }
                state.account_text(k)?;
                state.account_text(f)?;
            }
            if let Some(c) = confirm {
                state.account_text(&c.title)?;
                state.account_text(&c.message)?;
                state.account_opt(&c.confirm_label)?;
            }
        }
    }
    Ok(())
}

fn validate_node<'a>(node: &'a UiNode, depth: usize, state: &mut ValidationState<'a>) -> Result<(), String> {
    if depth > MAX_UI_DEPTH {
        return Err(format!("UI tree exceeds max depth {MAX_UI_DEPTH}"));
    }
    state.nodes += 1;
    if state.nodes > MAX_UI_NODES {
        return Err(format!("UI tree exceeds max node count {MAX_UI_NODES}"));
    }
    match node {
        UiNode::Column { spacing, children } => {
            check_spacing(*spacing)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::Row { spacing, justify, children } => {
            check_spacing(*spacing)?;
            if let Some(j) = justify
                && !matches!(j.as_str(), "start" | "between" | "end")
            {
                return Err(format!("invalid row justify: {j}"));
            }
            state.account_opt(justify)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::Grid { columns, spacing, children } => {
            if *columns == 0 || *columns > MAX_GRID_COLS {
                return Err(format!("grid columns must be 1..={MAX_GRID_COLS}"));
            }
            check_spacing(*spacing)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::Card { title, subtitle, children } => {
            state.account_opt(title)?;
            state.account_opt(subtitle)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::SettingsGroup { title, children } => {
            state.account_opt(title)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::ListTile { title, subtitle, leading_icon, trailing_text, action_id, action } => {
            state.account_text(title)?;
            state.account_opt(subtitle)?;
            state.account_opt(leading_icon)?;
            state.account_opt(trailing_text)?;
            state.account_opt(action_id)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::KvRow { label, value, value_key, .. } => {
            state.account_text(label)?;
            state.account_text(value)?;
            state.account_opt_ident("kvRow.valueKey", value_key)?;
        }
        UiNode::Stat { label, value, value_key, delta, delta_key, .. } => {
            state.account_text(label)?;
            state.account_text(value)?;
            state.account_opt_ident("stat.valueKey", value_key)?;
            state.account_opt(delta)?;
            state.account_opt_ident("stat.deltaKey", delta_key)?;
        }
        UiNode::Badge { text, text_key, icon, .. } => {
            state.account_text(text)?;
            state.account_opt_ident("badge.textKey", text_key)?;
            state.account_opt(icon)?;
        }
        UiNode::Text { text, text_key, style, .. } => {
            state.account_text(text)?;
            state.account_opt_ident("text.textKey", text_key)?;
            state.account_opt(style)?;
        }
        UiNode::Markdown { data } => state.account_text(data)?,
        UiNode::LogView { lines, lines_key } => {
            if lines.len() > MAX_LOG_LINES {
                return Err(format!("logView exceeds max lines {MAX_LOG_LINES}"));
            }
            for line in lines {
                state.account_text(line)?;
            }
            state.account_opt_ident("logView.linesKey", lines_key)?;
        }
        UiNode::Progress { value, value_key, label } => {
            if let Some(v) = value
                && !v.is_finite()
            {
                return Err("progress value must be finite".into());
            }
            state.account_opt_ident("progress.valueKey", value_key)?;
            state.account_opt(label)?;
        }
        UiNode::Button { id, label, icon, disabled_key, action, .. } => {
            state.account_text(id)?;
            state.account_text(label)?;
            state.account_opt(icon)?;
            state.account_opt_ident("button.disabledKey", disabled_key)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::Input { id, label, placeholder, value, bind, .. } => {
            if !state.input_ids.insert(id.as_str()) {
                return Err(format!("duplicate input id: {id}"));
            }
            state.account_text(id)?;
            state.account_opt(label)?;
            state.account_opt(placeholder)?;
            state.account_text(value)?;
            state.account_opt_ident("input.bind", bind)?;
        }
        UiNode::Switch { id, label, subtitle, bind, action, .. } => {
            state.account_text(id)?;
            state.account_text(label)?;
            state.account_opt(subtitle)?;
            state.account_opt_ident("switch.bind", bind)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::Table { columns, rows } => {
            if columns.is_empty() || columns.len() > MAX_TABLE_COLS {
                return Err(format!("table column count must be 1..={MAX_TABLE_COLS}"));
            }
            if rows.len() > MAX_TABLE_ROWS {
                return Err(format!("table exceeds max rows {MAX_TABLE_ROWS}"));
            }
            for col in columns {
                state.account_text(col)?;
            }
            for row in rows {
                if row.len() > columns.len() {
                    return Err(format!(
                        "table row length {} exceeds column count {}",
                        row.len(),
                        columns.len()
                    ));
                }
                for cell in row {
                    state.account_text(cell)?;
                }
            }
        }
        UiNode::Tabs { id, selected, bind, options, action } => {
            state.account_text(id)?;
            state.account_text(selected)?;
            state.account_opt_ident("tabs.bind", bind)?;
            validate_options(options, state)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::Select { id, label, value, bind, options, action } => {
            state.account_text(id)?;
            state.account_opt(label)?;
            state.account_text(value)?;
            state.account_opt_ident("select.bind", bind)?;
            validate_options(options, state)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::ChipGroup { id, selected, bind, multi, options, action } => {
            state.account_text(id)?;
            state.account_opt_ident("chipGroup.bind", bind)?;
            validate_options(options, state)?;
            if !*multi && selected.len() > 1 {
                return Err("single-select chipGroup accepts at most 1 selected value".into());
            }
            if selected.len() > MAX_OPTIONS {
                return Err(format!("chipGroup selected exceeds max {MAX_OPTIONS}"));
            }
            let valid_values: HashSet<&str> = options.iter().map(|o| o.value.as_str()).collect();
            let mut seen_sel = HashSet::with_capacity(selected.len());
            for s in selected {
                if !valid_values.contains(s.as_str()) {
                    return Err(format!("chipGroup selected unknown option: {s}"));
                }
                if !seen_sel.insert(s.as_str()) {
                    return Err(format!("chipGroup duplicate selected option: {s}"));
                }
                state.account_text(s)?;
            }
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::SearchBar { id, bind, placeholder } => {
            if !state.input_ids.insert(id.as_str()) {
                return Err(format!("duplicate input id: {id}"));
            }
            if !valid_ident(bind) {
                return Err(format!("invalid searchBar bind key: {bind}"));
            }
            state.account_text(id)?;
            state.account_text(bind)?;
            state.account_opt(placeholder)?;
        }
        UiNode::Sort { id, bind, desc_bind, value, options, action, .. } => {
            state.account_text(id)?;
            state.account_opt_ident("sort.bind", bind)?;
            state.account_opt_ident("sort.descBind", desc_bind)?;
            let field_key = bind.as_deref().unwrap_or(id.as_str());
            if !valid_ident(field_key) {
                return Err(format!("invalid sort field key: {field_key}"));
            }
            if desc_bind.as_deref() == Some(field_key) {
                return Err(format!("sort descBind collides with field key: {field_key}"));
            }
            state.account_opt(value)?;
            validate_sort_options(options, state)?;
            if let Some(v) = value
                && !options.iter().any(|o| o.value == *v)
            {
                return Err(format!("sort default value references unknown option: {v}"));
            }
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::DataTable {
            id,
            items_key,
            item_key,
            columns,
            sort_key_bind,
            sort_desc_bind,
            row_action,
            empty_text,
            ..
        } => {
            if !valid_ident(items_key) || !valid_ident(item_key) {
                return Err(format!("invalid dataTable keys: {items_key} / {item_key}"));
            }
            if columns.is_empty() || columns.len() > MAX_TABLE_COLS {
                return Err(format!("dataTable column count must be 1..={MAX_TABLE_COLS}"));
            }
            state.account_text(id)?;
            state.account_text(items_key)?;
            state.account_text(item_key)?;
            state.account_opt_ident("dataTable.sortKeyBind", sort_key_bind)?;
            state.account_opt_ident("dataTable.sortDescBind", sort_desc_bind)?;
            state.account_opt(empty_text)?;
            let mut seen_cols = HashSet::with_capacity(columns.len());
            for col in columns {
                if !valid_ident(&col.key) {
                    return Err(format!("invalid dataTable column key: {}", col.key));
                }
                if !seen_cols.insert(col.key.as_str()) {
                    return Err(format!("duplicate dataTable column key: {}", col.key));
                }
                if let Some(f) = col.flex
                    && f == 0
                {
                    return Err("dataTable column flex must be >= 1".into());
                }
                state.account_text(&col.key)?;
                state.account_text(&col.label)?;
            }
            if let Some(a) = row_action {
                validate_action(a, state)?;
            }
        }
        UiNode::Cond { key, equals, then, otherwise, .. } => {
            if !valid_ident(key) {
                return Err(format!("invalid cond key: {key}"));
            }
            state.account_text(key)?;
            if let Some(eq_val) = equals {
                validate_json_value(eq_val, 0, MAX_UI_TEXT_BYTES, MAX_OPTIONS, &mut state.text_bytes)?;
            }
            for child in then {
                validate_node(child, depth + 1, state)?;
            }
            for child in otherwise {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::SectionHeader { label, count_key } => {
            state.account_text(label)?;
            state.account_opt_ident("sectionHeader.countKey", count_key)?;
        }
        UiNode::Banner {
            icon,
            label,
            title,
            title_key,
            trailing,
            trailing_key,
            action,
            ..
        } => {
            state.account_opt(icon)?;
            state.account_text(label)?;
            state.account_text(title)?;
            state.account_opt_ident("banner.titleKey", title_key)?;
            state.account_opt(trailing)?;
            state.account_opt_ident("banner.trailingKey", trailing_key)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
        UiNode::Expand { title, subtitle, subtitle_key, icon, children } => {
            state.account_text(title)?;
            state.account_opt(subtitle)?;
            state.account_opt_ident("expand.subtitleKey", subtitle_key)?;
            state.account_opt(icon)?;
            for child in children {
                validate_node(child, depth + 1, state)?;
            }
        }
        UiNode::ItemList {
            id,
            items_key,
            item_key,
            title_field,
            subtitle_field,
            subtitle_prefix,
            badge_field,
            tag_field,
            meta_field,
            enabled_field,
            toggle_action,
            row_action,
            menu_actions,
            empty_text,
            empty_icon,
            ..
        } => {
            if !valid_ident(items_key) || !valid_ident(item_key) || !valid_ident(title_field) {
                return Err(format!(
                    "invalid itemList keys: {items_key} / {item_key} / {title_field}"
                ));
            }
            if menu_actions.len() > MAX_MENU_ACTIONS {
                return Err(format!("itemList menuActions exceeds max {MAX_MENU_ACTIONS}"));
            }
            state.account_text(id)?;
            state.account_text(items_key)?;
            state.account_text(item_key)?;
            state.account_text(title_field)?;
            state.account_opt_ident("itemList.subtitleField", subtitle_field)?;
            state.account_opt(subtitle_prefix)?;
            state.account_opt_ident("itemList.badgeField", badge_field)?;
            state.account_opt_ident("itemList.tagField", tag_field)?;
            state.account_opt_ident("itemList.metaField", meta_field)?;
            state.account_opt_ident("itemList.enabledField", enabled_field)?;
            state.account_opt(empty_text)?;
            state.account_opt(empty_icon)?;
            if let Some(a) = toggle_action {
                validate_action(a, state)?;
            }
            if let Some(a) = row_action {
                validate_action(a, state)?;
            }
            for item in menu_actions {
                state.account_text(&item.label)?;
                state.account_opt(&item.icon)?;
                validate_action(&item.action, state)?;
            }
        }
        UiNode::Sparkline {
            metric_key,
            labels,
            values,
            values_key,
            height,
            label,
            ..
        } => {
            if let Some(k) = metric_key {
                validate_metric_key(k, "sparkline.metricKey")?;
                state.account_text(k)?;
            }
            validate_metric_labels(labels, state)?;
            if values.len() > MAX_INLINE_CHART_POINTS {
                return Err(format!(
                    "sparkline values exceed max {MAX_INLINE_CHART_POINTS}"
                ));
            }
            for &v in values {
                if !v.is_finite() {
                    return Err("sparkline values must be finite".into());
                }
            }
            state.account_opt_ident("sparkline.valuesKey", values_key)?;
            if let Some(h) = height
                && (!h.is_finite() || !(12.0..=120.0).contains(h))
            {
                return Err("sparkline height must be finite and within 12..=120".into());
            }
            state.account_opt(label)?;
        }
        UiNode::TimeSeriesChart {
            title,
            series,
            unit,
            y_max,
            height,
            ..
        } => {
            if series.is_empty() || series.len() > MAX_CHART_SERIES {
                return Err(format!(
                    "timeSeriesChart series count must be 1..={MAX_CHART_SERIES}"
                ));
            }
            state.account_opt(title)?;
            if let Some(u) = unit {
                if u.len() > 32 {
                    return Err("timeSeriesChart unit too long".into());
                }
                state.account_text(u)?;
            }
            if let Some(max) = y_max
                && (!max.is_finite() || *max <= 0.0)
            {
                return Err("timeSeriesChart yMax must be finite and > 0".into());
            }
            if let Some(h) = height
                && (!h.is_finite() || !(80.0..=360.0).contains(h))
            {
                return Err("timeSeriesChart height must be finite and within 80..=360".into());
            }
            let mut seen_labels = HashSet::with_capacity(series.len());
            for s in series {
                if s.label.trim().is_empty() {
                    return Err("timeSeriesChart series label must not be empty".into());
                }
                if !seen_labels.insert(s.label.as_str()) {
                    return Err(format!("duplicate timeSeriesChart series label: {}", s.label));
                }
                state.account_text(&s.label)?;
                if let Some(ref k) = s.metric_key {
                    validate_metric_key(k, "timeSeriesChart.series.metricKey")?;
                    state.account_text(k)?;
                }
                validate_metric_labels(&s.labels, state)?;
                if s.values.len() > MAX_INLINE_CHART_POINTS {
                    return Err(format!(
                        "timeSeriesChart series values exceed max {MAX_INLINE_CHART_POINTS}"
                    ));
                }
                for &v in &s.values {
                    if !v.is_finite() {
                        return Err("timeSeriesChart series values must be finite".into());
                    }
                }
                state.account_opt_ident("timeSeriesChart.series.valuesKey", &s.values_key)?;
            }
        }
        UiNode::HeatGrid {
            title,
            cells,
            cells_key,
            metric_prefix,
            max_value,
            columns,
        } => {
            state.account_opt(title)?;
            if cells.len() > MAX_HEAT_CELLS {
                return Err(format!("heatGrid cells exceed max {MAX_HEAT_CELLS}"));
            }
            for cell in cells {
                if !cell.value.is_finite() || !(0.0..=1.0).contains(&cell.value) {
                    return Err("heatGrid cell value must be finite and within 0.0..=1.0".into());
                }
                state.account_text(&cell.label)?;
                state.account_opt(&cell.display)?;
            }
            state.account_opt_ident("heatGrid.cellsKey", cells_key)?;
            if let Some(p) = metric_prefix {
                if p.is_empty()
                    || p.len() > 128
                    || p.starts_with('.')
                    || p.contains("..")
                    || !p.bytes().all(|b| {
                        b.is_ascii_lowercase()
                            || b.is_ascii_digit()
                            || matches!(b, b'.' | b'_' | b'-')
                    })
                {
                    return Err(format!("invalid heatGrid.metricPrefix: {p}"));
                }
                state.account_text(p)?;
            }
            if let Some(max) = max_value
                && (!max.is_finite() || *max <= 0.0)
            {
                return Err("heatGrid maxValue must be finite and > 0".into());
            }
            if let Some(cols) = columns
                && (*cols == 0 || *cols > MAX_HEAT_GRID_COLS)
            {
                return Err(format!(
                    "heatGrid columns must be 1..={MAX_HEAT_GRID_COLS}"
                ));
            }
        }
        UiNode::Divider | UiNode::Hidden => {}
        UiNode::Empty {
            title,
            subtitle,
            subtitle_key,
            icon,
            action_label,
            action,
        } => {
            state.account_text(title)?;
            state.account_opt(subtitle)?;
            state.account_opt_ident("empty.subtitleKey", subtitle_key)?;
            state.account_opt(icon)?;
            state.account_opt(action_label)?;
            if let Some(a) = action {
                validate_action(a, state)?;
            }
        }
    }
    Ok(())
}

fn validate_metric_key(key: &str, field: &str) -> Result<(), String> {
    if key.is_empty()
        || key.len() > 128
        || key.starts_with('.')
        || key.ends_with('.')
        || key.contains("..")
        || !key.bytes().all(|b| {
            b.is_ascii_lowercase()
                || b.is_ascii_digit()
                || matches!(b, b'.' | b'_' | b'-')
        })
    {
        return Err(format!("invalid {field}: {key}"));
    }
    Ok(())
}

fn validate_metric_labels<'a>(
    labels: &'a [(String, String)],
    state: &mut ValidationState<'a>,
) -> Result<(), String> {
    if labels.len() > MAX_CHART_LABELS {
        return Err(format!("metric labels exceed max {MAX_CHART_LABELS}"));
    }
    let mut seen = HashSet::with_capacity(labels.len());
    for (k, v) in labels {
        if k.is_empty()
            || k.len() > 64
            || v.len() > 64
            || !k.bytes().all(|b| {
                b.is_ascii_lowercase() || b.is_ascii_digit() || matches!(b, b'_' | b'-')
            })
        {
            return Err(format!("invalid metric label: {k}={v}"));
        }
        if !seen.insert(k.as_str()) {
            return Err(format!("duplicate metric label key: {k}"));
        }
        state.account_text(k)?;
        state.account_text(v)?;
    }
    Ok(())
}

fn validate_options<'a>(options: &'a [UiOption], state: &mut ValidationState<'a>) -> Result<(), String> {
    if options.is_empty() || options.len() > MAX_OPTIONS {
        return Err(format!("options count must be 1..={MAX_OPTIONS}"));
    }
    let mut seen = HashSet::with_capacity(options.len());
    for opt in options {
        if !seen.insert(opt.value.as_str()) {
            return Err(format!("duplicate option value: {}", opt.value));
        }
        state.account_text(&opt.value)?;
        state.account_text(&opt.label)?;
    }
    Ok(())
}

fn validate_sort_options<'a>(
    options: &'a [UiSortOption],
    state: &mut ValidationState<'a>,
) -> Result<(), String> {
    if options.is_empty() || options.len() > MAX_OPTIONS {
        return Err(format!("sort options count must be 1..={MAX_OPTIONS}"));
    }
    let mut seen = HashSet::with_capacity(options.len());
    for opt in options {
        if !seen.insert(opt.value.as_str()) {
            return Err(format!("duplicate sort option value: {}", opt.value));
        }
        state.account_text(&opt.value)?;
        state.account_text(&opt.label)?;
        state.account_opt(&opt.icon)?;
    }
    Ok(())
}

/// Validates a reactive [`UiSpec`] including version, store key limits,
/// recursive JSON payload bounds, acyclic derived DAG, sheet/page target
/// integrity, polling bounds, and every contained [`UiNode`].
pub fn validate_spec(spec: &UiSpec) -> Result<(), String> {
    if spec.version != 1 {
        return Err(format!("unsupported UI spec version: {}", spec.version));
    }
    if spec.initial_state.len() > MAX_STORE_KEYS {
        return Err(format!("initialState exceeds max keys {MAX_STORE_KEYS}"));
    }
    let mut init_bytes = 0usize;
    for (k, v) in &spec.initial_state {
        if !valid_ident(k) {
            return Err(format!("invalid initialState key: {k}"));
        }
        validate_json_value(v, 0, MAX_UI_JSON_BYTES, MAX_DATA_ROWS, &mut init_bytes)?;
    }
    if spec.derived.len() > MAX_DERIVED_NODES {
        return Err(format!("derived exceeds max count {MAX_DERIVED_NODES}"));
    }
    if spec.sheets.len() > MAX_SHEETS {
        return Err(format!("sheets exceeds max count {MAX_SHEETS}"));
    }
    if spec.pages.len() > MAX_PAGES {
        return Err(format!("pages exceeds max count {MAX_PAGES}"));
    }
    if spec.header_actions.len() > MAX_HEADER_ACTIONS {
        return Err(format!("headerActions exceeds max count {MAX_HEADER_ACTIONS}"));
    }
    if let Some(poll) = &spec.poll {
        if !(MIN_POLL_MS..=MAX_POLL_MS).contains(&poll.interval_ms) {
            return Err(format!("poll.intervalMs must be within {MIN_POLL_MS}..={MAX_POLL_MS}"));
        }
        if !valid_ident(&poll.action) {
            return Err(format!("invalid poll action: {}", poll.action));
        }
    }
    if let Some(init) = &spec.init_action
        && !valid_ident(init)
    {
        return Err(format!("invalid initAction: {init}"));
    }
    if let Some(refresh) = &spec.refresh_action
        && !valid_ident(refresh)
    {
        return Err(format!("invalid refreshAction: {refresh}"));
    }

    validate_derived_dag(spec)?;

    let mut state = ValidationState {
        nodes: 0,
        text_bytes: 0,
        input_ids: HashSet::new(),
        sheets: Some(&spec.sheets),
        pages: Some(&spec.pages),
    };
    validate_node(&spec.root, 0, &mut state)?;
    let mut seen_header = HashSet::with_capacity(spec.header_actions.len());
    for ha in &spec.header_actions {
        if !valid_ident(&ha.id) {
            return Err(format!("invalid headerAction id: {}", ha.id));
        }
        if !seen_header.insert(ha.id.as_str()) {
            return Err(format!("duplicate headerAction id: {}", ha.id));
        }
        state.account_text(&ha.id)?;
        state.account_text(&ha.label)?;
        state.account_text(&ha.icon)?;
        validate_action(&ha.action, &mut state)?;
    }
    if let Some(fab) = &spec.fab {
        state.account_text(&fab.label)?;
        state.account_text(&fab.icon)?;
        validate_action(&fab.action, &mut state)?;
    }
    for (id, sheet) in &spec.sheets {
        if !valid_ident(id) {
            return Err(format!("invalid sheet id: {id}"));
        }
        let mut sheet_state = ValidationState {
            nodes: state.nodes,
            text_bytes: state.text_bytes,
            input_ids: HashSet::new(),
            sheets: Some(&spec.sheets),
            pages: Some(&spec.pages),
        };
        sheet_state.account_text(&sheet.title)?;
        sheet_state.account_opt(&sheet.submit_label)?;
        validate_node(&sheet.body, 0, &mut sheet_state)?;
        if let Some(act) = &sheet.submit_action {
            validate_action(act, &mut sheet_state)?;
        }
        state.nodes = sheet_state.nodes;
        state.text_bytes = sheet_state.text_bytes;
    }
    for (id, page) in &spec.pages {
        if !valid_ident(id) {
            return Err(format!("invalid page id: {id}"));
        }
        let mut page_state = ValidationState {
            nodes: state.nodes,
            text_bytes: state.text_bytes,
            input_ids: HashSet::new(),
            sheets: Some(&spec.sheets),
            pages: Some(&spec.pages),
        };
        page_state.account_text(&page.title)?;
        validate_node(&page.body, 0, &mut page_state)?;
        state.nodes = page_state.nodes;
        state.text_bytes = page_state.text_bytes;
    }
    Ok(())
}

fn validate_derived_dag(spec: &UiSpec) -> Result<(), String> {
    let mut by_id: HashMap<&str, &UiDerived> = HashMap::with_capacity(spec.derived.len());
    for d in &spec.derived {
        if !valid_ident(&d.id) {
            return Err(format!("invalid derived id: {}", d.id));
        }
        if spec.initial_state.contains_key(&d.id) {
            return Err(format!("derived id `{}` collides with initialState key", d.id));
        }
        if by_id.insert(d.id.as_str(), d).is_some() {
            return Err(format!("duplicate derived id: {}", d.id));
        }
        if !valid_ident(&d.source) {
            return Err(format!("invalid derived source: {}", d.source));
        }
        if d.ops.len() > MAX_DERIVED_OPS {
            return Err(format!("derived `{}` exceeds max {} ops", d.id, MAX_DERIVED_OPS));
        }
        for op in &d.ops {
            match op {
                UiDerivedOp::Search { query_key, fields } => {
                    if !valid_ident(query_key)
                        || fields.is_empty()
                        || fields.len() > MAX_TABLE_COLS
                        || !fields.iter().all(|f| valid_ident(f))
                    {
                        return Err(format!("invalid search op in derived `{}`", d.id));
                    }
                }
                UiDerivedOp::FilterEq { field, value_key, ignore_values, .. } => {
                    if !valid_ident(field) {
                        return Err(format!("invalid filterEq field in derived `{}`", d.id));
                    }
                    if let Some(k) = value_key
                        && !valid_ident(k)
                    {
                        return Err(format!("invalid filterEq valueKey in derived `{}`", d.id));
                    }
                    if ignore_values.len() > MAX_OPTIONS {
                        return Err(format!("filterEq ignoreValues exceeds max {MAX_OPTIONS}"));
                    }
                }
                UiDerivedOp::Sort { field, field_key, desc_key, .. } => {
                    if field.is_none() && field_key.is_none() {
                        return Err(format!("sort op in derived `{}` requires field or fieldKey", d.id));
                    }
                    if let Some(f) = field
                        && !valid_ident(f)
                    {
                        return Err(format!("invalid sort field in derived `{}`", d.id));
                    }
                    if let Some(k) = field_key
                        && !valid_ident(k)
                    {
                        return Err(format!("invalid sort fieldKey in derived `{}`", d.id));
                    }
                    if let Some(k) = desc_key
                        && !valid_ident(k)
                    {
                        return Err(format!("invalid sort descKey in derived `{}`", d.id));
                    }
                }
                UiDerivedOp::Count => {}
                UiDerivedOp::Sum { field } => {
                    if !valid_ident(field) {
                        return Err(format!("invalid sum field in derived `{}`", d.id));
                    }
                }
                UiDerivedOp::FindBy { field, value_key } => {
                    if !valid_ident(field) || !valid_ident(value_key) {
                        return Err(format!("invalid findBy in derived `{}`", d.id));
                    }
                }
            }
        }
    }

    let mut color: HashMap<&str, u8> = HashMap::with_capacity(spec.derived.len());
    fn visit<'a>(
        id: &'a str,
        by_id: &HashMap<&'a str, &'a UiDerived>,
        color: &mut HashMap<&'a str, u8>,
        depth: usize,
    ) -> Result<(), String> {
        if depth > MAX_DERIVED_NODES {
            return Err("derived dependency chain too deep".into());
        }
        match color.get(id).copied() {
            Some(1) => return Err(format!("cycle detected in derived node `{id}`")),
            Some(2) => return Ok(()),
            _ => {}
        }
        color.insert(id, 1);
        if let Some(d) = by_id.get(id) {
            let mut deps: Vec<&str> = vec![d.source.as_str()];
            for op in &d.ops {
                match op {
                    UiDerivedOp::Search { query_key, .. } => deps.push(query_key.as_str()),
                    UiDerivedOp::FilterEq { value_key: Some(k), .. } => deps.push(k.as_str()),
                    UiDerivedOp::Sort { field_key, desc_key, .. } => {
                        if let Some(k) = field_key {
                            deps.push(k.as_str());
                        }
                        if let Some(k) = desc_key {
                            deps.push(k.as_str());
                        }
                    }
                    UiDerivedOp::FindBy { value_key, .. } => deps.push(value_key.as_str()),
                    _ => {}
                }
            }
            for dep in deps {
                if by_id.contains_key(dep) {
                    visit(dep, by_id, color, depth + 1)?;
                }
            }
        }
        color.insert(id, 2);
        Ok(())
    }

    for d in &spec.derived {
        visit(d.id.as_str(), &by_id, &mut color, 0)?;
    }
    Ok(())
}

/// Validates a sparse [`UiActionResult`] returned by `ui.action`.
pub fn validate_action_result(res: &UiActionResult) -> Result<(), String> {
    if res.patch.len() > MAX_STORE_KEYS {
        return Err(format!("patch exceeds max keys {MAX_STORE_KEYS}"));
    }
    let mut patch_bytes = 0usize;
    for (k, v) in &res.patch {
        if !valid_ident(k) {
            return Err(format!("invalid patch key: {k}"));
        }
        validate_json_value(v, 0, MAX_ACTION_RESULT_BYTES, MAX_DATA_ROWS, &mut patch_bytes)?;
    }
    if res.effects.len() > MAX_EFFECTS {
        return Err(format!("effects exceeds max count {MAX_EFFECTS}"));
    }
    for eff in &res.effects {
        match eff {
            UiEffect::Toast { message, .. } => {
                if message.len() > 1024 {
                    return Err("toast message exceeds 1024 bytes".into());
                }
            }
            UiEffect::OpenSheet { sheet } => {
                if !valid_ident(sheet) {
                    return Err(format!("invalid openSheet target: {sheet}"));
                }
            }
            UiEffect::PushPage { page } => {
                if !valid_ident(page) {
                    return Err(format!("invalid pushPage target: {page}"));
                }
            }
            UiEffect::Copy { text } => {
                if text.len() > MAX_UI_TEXT_BYTES {
                    return Err("copy payload too large".into());
                }
            }
            UiEffect::Trigger { action } => {
                if !valid_ident(action) {
                    return Err(format!("invalid trigger action: {action}"));
                }
            }
            UiEffect::RunJob { method, args, title } => {
                if !valid_ident(method) {
                    return Err(format!("invalid runJob method: {method}"));
                }
                if let Some(t) = title
                    && t.len() > 256
                {
                    return Err("runJob title exceeds 256 bytes".into());
                }
                if let Some(a) = args {
                    if !a.is_object() {
                        return Err("runJob args must be a JSON object".into());
                    }
                    let mut acc = 0usize;
                    validate_json_value(a, 0, MAX_UI_TEXT_BYTES, MAX_DATA_ROWS, &mut acc)?;
                }
            }
            UiEffect::CloseSheet | UiEffect::PopPage => {}
        }
    }
    Ok(())
}

/// Parses and validates a JSON string returned from a plugin's UI function
/// directly into a [`UiNode`] without intermediate `Value` allocation.
pub fn parse_ui_tree_str(json_str: &str) -> Result<UiNode, String> {
    if json_str.len() > MAX_UI_JSON_BYTES {
        return Err(format!("UI JSON exceeds max size {MAX_UI_JSON_BYTES} bytes"));
    }
    let root: UiNode = serde_json::from_str(json_str).map_err(|e| format!("invalid UI node: {e}"))?;
    validate_tree(&root)?;
    Ok(root)
}

/// Parses and validates a JSON value returned from a plugin's UI function.
pub fn parse_ui_tree(value: &Value) -> Result<UiNode, String> {
    check_raw_value_bytes(value, MAX_UI_JSON_BYTES)?;
    let root: UiNode = serde_json::from_value(value.clone()).map_err(|e| format!("invalid UI node: {e}"))?;
    validate_tree(&root)?;
    Ok(root)
}

/// Parses and validates a reactive [`UiSpec`] JSON string returned by `ui.spec`.
pub fn parse_ui_spec_str(json_str: &str) -> Result<UiSpec, String> {
    if json_str.len() > MAX_UI_JSON_BYTES {
        return Err(format!("UI spec exceeds max size {MAX_UI_JSON_BYTES} bytes"));
    }
    let spec: UiSpec = serde_json::from_str(json_str).map_err(|e| format!("invalid UI spec: {e}"))?;
    validate_spec(&spec)?;
    Ok(spec)
}

/// Parses and validates a reactive [`UiSpec`] JSON value.
pub fn parse_ui_spec(value: &Value) -> Result<UiSpec, String> {
    check_raw_value_bytes(value, MAX_UI_JSON_BYTES)?;
    let spec: UiSpec = serde_json::from_value(value.clone()).map_err(|e| format!("invalid UI spec: {e}"))?;
    validate_spec(&spec)?;
    Ok(spec)
}

/// Parses and validates a [`UiActionResult`] JSON string returned by `ui.action`.
pub fn parse_ui_action_result_str(json_str: &str) -> Result<UiActionResult, String> {
    if json_str.len() > MAX_ACTION_RESULT_BYTES {
        return Err(format!("UI action result exceeds max size {MAX_ACTION_RESULT_BYTES} bytes"));
    }
    let res: UiActionResult =
        serde_json::from_str(json_str).map_err(|e| format!("invalid UI action result: {e}"))?;
    validate_action_result(&res)?;
    Ok(res)
}

/// Parses and validates a [`UiActionResult`] JSON value.
pub fn parse_ui_action_result(value: &Value) -> Result<UiActionResult, String> {
    check_raw_value_bytes(value, MAX_ACTION_RESULT_BYTES)?;
    let res: UiActionResult =
        serde_json::from_value(value.clone()).map_err(|e| format!("invalid UI action result: {e}"))?;
    validate_action_result(&res)?;
    Ok(res)
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn parses_and_roundtrips_camel_case_fields() {
        let json = json!({
            "type": "column",
            "spacing": 12.0,
            "children": [
                {
                    "type": "card",
                    "title": "System",
                    "children": [
                        { "type": "stat", "label": "CPU", "value": "12.5%", "tone": "success" },
                        { "type": "kvRow", "label": "Host", "value": "srv-1", "monospace": true },
                        {
                            "type": "listTile",
                            "title": "Restart",
                            "leadingIcon": "refresh",
                            "trailingText": "Now",
                            "actionId": "restart_svc"
                        }
                    ]
                },
                { "type": "button", "id": "refresh", "label": "Refresh", "primary": true }
            ]
        });
        let node = parse_ui_tree(&json).unwrap();
        assert_eq!(validate_tree(&node).unwrap(), 6);
        let serialized = serde_json::to_value(&node).unwrap();
        let tile = &serialized["children"][0]["children"][2];
        assert_eq!(tile["leadingIcon"], "refresh");
        assert_eq!(tile["trailingText"], "Now");
        assert_eq!(tile["actionId"], "restart_svc");
    }

    #[test]
    fn rejects_excessive_depth_and_unknown_fields() {
        let mut node = UiNode::Text {
            text: "leaf".into(),
            text_key: None,
            style: None,
            monospace: false,
            tone: None,
        };
        for _ in 0..=MAX_UI_DEPTH {
            node = UiNode::Column { spacing: None, children: vec![node] };
        }
        assert!(validate_tree(&node).is_err());

        let unknown = json!({
            "type": "listTile",
            "title": "Bad",
            "leading_icon": "wrong_case"
        });
        assert!(parse_ui_tree(&unknown).is_err());
    }

    #[test]
    fn validates_table_tabs_select_and_divider() {
        let valid = json!({
            "type": "column",
            "children": [
                {
                    "type": "tabs",
                    "id": "tab",
                    "selected": "a",
                    "options": [{ "value": "a", "label": "A" }, { "value": "b", "label": "B" }]
                },
                { "type": "divider" },
                {
                    "type": "table",
                    "columns": ["PID", "CMD"],
                    "rows": [["1", "init"]]
                },
                {
                    "type": "select",
                    "id": "sort",
                    "label": "Sort",
                    "value": "cpu",
                    "options": [{ "value": "cpu", "label": "CPU" }]
                }
            ]
        });
        let node = parse_ui_tree(&valid).unwrap();
        assert_eq!(validate_tree(&node).unwrap(), 5);

        assert!(parse_ui_tree(&json!({ "type": "table", "columns": [], "rows": [] })).is_err());
        assert!(parse_ui_tree(&json!({ "type": "table", "columns": ["A"], "rows": [["1", "2"]] })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "column",
            "children": [
                { "type": "input", "id": "dup", "value": "" },
                { "type": "input", "id": "dup", "value": "" }
            ]
        })).is_err());
        assert!(parse_ui_tree(&json!({ "type": "column", "spacing": -4.0, "children": [] })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "logView",
            "lines": (0..=MAX_LOG_LINES).map(|_| "x").collect::<Vec<_>>()
        })).is_err());
        let huge = format!(r#"{{"type":"text","text":"{}"}}"#, "a".repeat(MAX_UI_JSON_BYTES));
        assert!(parse_ui_tree_str(&huge).is_err());
        // Value path also enforces MAX_UI_JSON_BYTES.
        assert!(parse_ui_tree(&json!({ "type": "text", "text": "a".repeat(MAX_UI_JSON_BYTES) })).is_err());
    }

    #[test]
    fn validates_reactive_spec_derived_dag_and_action_result() {
        let spec = UiSpec::new(UiNode::column(
            10.0,
            vec![
                UiNode::search_bar("q", "query", "Search"),
                UiNode::DataTable {
                    id: "procs".into(),
                    items_key: "visibleRows".into(),
                    item_key: "pid".into(),
                    columns: vec![
                        UiDataColumn::new("pid", "PID").monospace().sortable(),
                        UiDataColumn::new("cpu", "CPU").progress().numeric().sortable(),
                    ],
                    sort_key_bind: Some("sortKey".into()),
                    sort_desc_bind: Some("sortDesc".into()),
                    row_action: Some(
                        UiActionSpec::open_sheet("detail").with_from_row("selectedPid", "pid"),
                    ),
                    empty_text: Some("Empty".into()),
                    dense: true,
                },
            ],
        ))
        .state("query", "")
        .state("sortKey", "cpu")
        .state("sortDesc", true)
        .state("rows", json!([]))
        .derived(UiDerived {
            id: "visibleRows".into(),
            source: "rows".into(),
            ops: vec![
                UiDerivedOp::Search { query_key: "query".into(), fields: vec!["pid".into()] },
                UiDerivedOp::Sort {
                    field: None,
                    field_key: Some("sortKey".into()),
                    desc: None,
                    desc_key: Some("sortDesc".into()),
                    numeric: true,
                },
            ],
        })
        .derived(UiDerived {
            id: "visibleCount".into(),
            source: "visibleRows".into(),
            ops: vec![UiDerivedOp::Count],
        })
        .sheet(
            "detail",
            UiSheetSpec {
                title: "Detail".into(),
                body: UiNode::kv_bound("PID", "selectedPid", true),
                submit_label: Some("Kill".into()),
                submit_action: Some(UiActionSpec::remote("kill").with_send_keys(["selectedPid"])),
                destructive: true,
            },
        )
        .poll(2000, "refresh");

        assert!(validate_spec(&spec).is_ok());

        // Cycle in derived DAG must be rejected.
        let mut cyclic = spec.clone();
        cyclic.derived = vec![
            UiDerived { id: "a".into(), source: "b".into(), ops: vec![] },
            UiDerived { id: "b".into(), source: "a".into(), ops: vec![] },
        ];
        assert!(validate_spec(&cyclic).unwrap_err().contains("cycle"));

        // Unknown sheet reference must be rejected.
        let mut missing_sheet = spec.clone();
        missing_sheet.sheets.clear();
        assert!(validate_spec(&missing_sheet).unwrap_err().contains("unknown sheet"));

        // Too-fast poll interval rejected.
        let mut fast_poll = spec.clone();
        fast_poll.poll = Some(UiPollSpec { interval_ms: 200, action: "refresh".into() });
        assert!(validate_spec(&fast_poll).is_err());

        // Nested oversized array in patch rejected.
        let nested_huge = UiActionResult::new().set(
            "rows",
            Value::Array(vec![Value::Array(
                (0..=MAX_DATA_ROWS).map(|i| json!(i)).collect(),
            )]),
        );
        assert!(validate_action_result(&nested_huge).is_err());

        // Invalid ident in valueKey rejected.
        assert!(parse_ui_tree(&json!({ "type": "text", "textKey": "bad key!" })).is_err());
    }

    #[test]
    fn validates_chart_and_heatgrid_primitives() {
        let tree = UiNode::column(
            12.0,
            vec![
                UiNode::Sparkline {
                    metric_key: Some("core.cpu.total".into()),
                    labels: vec![],
                    window_secs: Some(300),
                    values: vec![12.0, 24.5, 31.0],
                    values_key: None,
                    tone: Some(UiTone::Primary),
                    height: Some(28.0),
                    label: Some("CPU".into()),
                },
                UiNode::time_series_chart(
                    Some("Throughput"),
                    vec![
                        UiChartSeries::metric("RX", "core.net.rx_bps").with_tone(UiTone::Primary),
                        UiChartSeries::metric("TX", "core.net.tx_bps").with_tone(UiTone::Info),
                    ],
                    Some("B/s"),
                ),
                UiNode::HeatGrid {
                    title: Some("Disks".into()),
                    cells: vec![UiHeatCell::new("/", 0.45).with_display("45%")],
                    cells_key: None,
                    metric_prefix: Some("core.disk.usage".into()),
                    max_value: Some(1.0),
                    columns: Some(4),
                },
            ],
        );
        let raw = serde_json::to_string(&tree).unwrap();
        let parsed = parse_ui_tree_str(&raw).unwrap();
        assert_eq!(parsed, tree);

        // Reject invalid bounds: empty series, >6 series, bad height, out-of-range heat cell.
        assert!(parse_ui_tree(&json!({ "type": "timeSeriesChart", "series": [] })).is_err());
        assert!(parse_ui_tree(&json!({ "type": "sparkline", "height": 500 })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "heatGrid",
            "cells": [{ "label": "c0", "value": 1.5 }]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sparkline",
            "metricKey": "BAD KEY!"
        })).is_err());
        // Reject duplicate or empty series labels.
        assert!(parse_ui_tree(&json!({
            "type": "timeSeriesChart",
            "series": [
                { "label": "CPU", "values": [1.0] },
                { "label": "CPU", "values": [2.0] }
            ]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "timeSeriesChart",
            "series": [{ "label": "  ", "values": [1.0] }]
        })).is_err());

        // Permission check rejects core.* and broad plugin. prefix without `status`.
        assert!(validate_tree_metric_permissions(&parsed, "acme.demo", false).is_err());
        assert!(validate_tree_metric_permissions(&parsed, "acme.demo", true).is_ok());
        let broad_heat = UiNode::HeatGrid {
            title: None,
            cells: vec![],
            cells_key: None,
            metric_prefix: Some("plugin.".into()),
            max_value: None,
            columns: None,
        };
        assert!(validate_tree_metric_permissions(&broad_heat, "acme.demo", false).is_err());
        let own_spark = UiNode::sparkline("plugin.acme.demo.latency");
        assert!(validate_tree_metric_permissions(&own_spark, "acme.demo", false).is_ok());
    }

    #[test]
    fn validates_sort_primitive_bounds() {
        let node = UiNode::Sort {
            id: "proc_sort".into(),
            bind: Some("sortField".into()),
            desc_bind: Some("sortDesc".into()),
            value: Some("cpu".into()),
            descending: true,
            options: vec![UiSortOption::desc("cpu", "CPU"), UiSortOption::asc("name", "Name")],
            action: None,
        };
        let raw = serde_json::to_string(&node).unwrap();
        assert_eq!(parse_ui_tree_str(&raw).unwrap(), node);

        // Reject empty options, duplicate values, unknown default value, and invalid bind keys.
        assert!(parse_ui_tree(&json!({ "type": "sort", "id": "s", "options": [] })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sort",
            "id": "s",
            "options": [
                { "value": "cpu", "label": "CPU" },
                { "value": "cpu", "label": "CPU 2" }
            ]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sort",
            "id": "s",
            "value": "missing",
            "options": [{ "value": "cpu", "label": "CPU" }]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sort",
            "id": "s",
            "descBind": "bad key!",
            "options": [{ "value": "cpu", "label": "CPU" }]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sort",
            "id": "s",
            "bind": "sortKey",
            "descBind": "sortKey",
            "options": [{ "value": "cpu", "label": "CPU" }]
        })).is_err());
        assert!(parse_ui_tree(&json!({
            "type": "sort",
            "id": "bad id!",
            "options": [{ "value": "cpu", "label": "CPU" }]
        })).is_err());
    }

    #[test]
    fn golden_fixture_validates_all_variants() {
        let raw: Value = serde_json::from_str(include_str!("../tests/fixtures/ui_node_golden.json"))
            .expect("valid golden fixture JSON");
        let spec = parse_ui_spec(&raw["spec"]).expect("golden spec validates");
        let result = parse_ui_action_result(&raw["actionResult"]).expect("golden actionResult validates");
        assert_eq!(spec.init_action.as_deref(), Some("init"));
        assert_eq!(spec.refresh_action.as_deref(), Some("refresh"));
        assert_eq!(result.effects.len(), 8);
    }
}
