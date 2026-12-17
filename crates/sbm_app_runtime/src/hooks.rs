//! Typed host lifecycle hooks for `sbm:app/hooks@0.1.0`.

use serde::{Deserialize, Serialize};
use wasmtime::component::Val;

/// Supported lifecycle hook kinds declared by `sbm:app/hooks.subscribed()`.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum HookKind {
    ServerConnected,
    ServerStatus,
}

impl HookKind {
    pub fn from_wit_enum(name: &str) -> Result<Self, String> {
        match name {
            "server-connected" => Ok(Self::ServerConnected),
            "server-status" => Ok(Self::ServerStatus),
            other => Err(format!("unknown hook-kind `{other}`")),
        }
    }
}

/// Payload carried by server lifecycle events.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ServerEvent {
    pub server_id: String,
    pub transport: String,
}

/// Typed lifecycle event delivered to `sbm:app/hooks.on-event`.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "kebab-case")]
pub enum HookEvent {
    ServerConnected(ServerEvent),
    ServerStatus(ServerEvent),
}

impl HookEvent {
    pub const fn kind(&self) -> HookKind {
        match self {
            Self::ServerConnected(_) => HookKind::ServerConnected,
            Self::ServerStatus(_) => HookKind::ServerStatus,
        }
    }
}

/// Decodes `list<hook-kind>` returned by `sbm:app/hooks.subscribed()`.
pub fn decode_subscribed_hooks_val(val: &Val) -> Result<Vec<HookKind>, String> {
    let Val::List(items) = val else {
        return Err("hooks.subscribed did not return list<hook-kind>".into());
    };
    let mut out = Vec::with_capacity(items.len());
    for item in items {
        let Val::Enum(name) = item else {
            return Err("hook-kind must be an enum".into());
        };
        let kind = HookKind::from_wit_enum(name)?;
        if !out.contains(&kind) {
            out.push(kind);
        }
    }
    Ok(out)
}

/// Encodes a [`HookEvent`] into the WIT `Val` expected by `sbm:app/hooks.on-event`.
pub fn encode_hook_event_val(event: &HookEvent) -> Val {
    match event {
        HookEvent::ServerConnected(ev) => Val::Variant(
            "server-connected".into(),
            Some(Box::new(encode_server_event_val(ev))),
        ),
        HookEvent::ServerStatus(ev) => Val::Variant(
            "server-status".into(),
            Some(Box::new(encode_server_event_val(ev))),
        ),
    }
}

fn encode_server_event_val(ev: &ServerEvent) -> Val {
    Val::Record(vec![
        ("server-id".into(), Val::String(ev.server_id.clone())),
        ("transport".into(), Val::String(ev.transport.clone())),
    ])
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn decodes_and_dedups_subscribed_hooks() {
        let val = Val::List(vec![
            Val::Enum("server-connected".into()),
            Val::Enum("server-status".into()),
            Val::Enum("server-connected".into()),
        ]);
        assert_eq!(
            decode_subscribed_hooks_val(&val).unwrap(),
            vec![HookKind::ServerConnected, HookKind::ServerStatus]
        );
    }

    #[test]
    fn encodes_hook_event_variant() {
        let ev = HookEvent::ServerConnected(ServerEvent {
            server_id: "srv-1".into(),
            transport: "ssh".into(),
        });
        assert_eq!(ev.kind(), HookKind::ServerConnected);
        let Val::Variant(tag, Some(inner)) = encode_hook_event_val(&ev) else {
            panic!("expected variant");
        };
        assert_eq!(tag, "server-connected");
        let Val::Record(fields) = inner.as_ref() else {
            panic!("expected record");
        };
        assert_eq!(fields[0], ("server-id".into(), Val::String("srv-1".into())));
        assert_eq!(fields[1], ("transport".into(), Val::String("ssh".into())));
    }
}
