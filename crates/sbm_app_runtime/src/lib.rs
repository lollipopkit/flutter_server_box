//! Shared WebAssembly Component Model plugin runtime for ServerBox App and
//! ServerBox Monitor.

use serde::{Deserialize, Serialize};

pub mod background;
pub mod clock;
pub mod engine;
pub mod hooks;
pub mod manager;
pub mod metrics;
pub mod package;
pub mod probes;
pub mod runtime;
pub mod sign;
pub mod ui;
pub mod value;

/// Target operating system family shared by `sbm:app/probes` and
/// `sbm:monitor/background` (mirrors WIT `sbm:app/types.os`).
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "kebab-case")]
pub enum TargetOs {
    Linux,
    Darwin,
    Windows,
    Freebsd,
    Other,
}

impl TargetOs {
    /// Normalizes a runtime OS label (such as `std::env::consts::OS`,
    /// `"macos"`, or `"darwin"`) into a [`TargetOs`].
    pub fn from_str_lossy(raw: &str) -> Self {
        match raw.trim().to_ascii_lowercase().as_str() {
            "linux" => Self::Linux,
            "darwin" | "macos" => Self::Darwin,
            "windows" => Self::Windows,
            "freebsd" => Self::Freebsd,
            _ => Self::Other,
        }
    }

    /// Parses a strict WIT `enum os` label.
    pub fn from_wit_enum(raw: &str) -> Result<Self, String> {
        match raw {
            "linux" => Ok(Self::Linux),
            "darwin" => Ok(Self::Darwin),
            "windows" => Ok(Self::Windows),
            "freebsd" => Ok(Self::Freebsd),
            "other" => Ok(Self::Other),
            other => Err(format!("unknown os enum `{other}`")),
        }
    }

    /// Returns whether [declared] matches [target_os] (empty slice matches all).
    pub fn matches_str(declared: &[Self], target_os: &str) -> bool {
        if declared.is_empty() {
            return true;
        }
        if target_os.trim().eq_ignore_ascii_case("bsd") {
            return declared.contains(&Self::Freebsd) || declared.contains(&Self::Other);
        }
        let target = Self::from_str_lossy(target_os);
        declared.contains(&target)
    }
}

#[cfg(test)]
mod tests {
    use super::TargetOs;

    #[test]
    fn target_os_bsd_matches_freebsd_without_matching_other_bsds() {
        assert!(TargetOs::matches_str(&[TargetOs::Freebsd], "bsd"));
        assert!(TargetOs::matches_str(&[TargetOs::Freebsd], "freebsd"));
        assert!(!TargetOs::matches_str(&[TargetOs::Freebsd], "openbsd"));
        assert!(!TargetOs::matches_str(&[TargetOs::Freebsd], "netbsd"));
        assert!(!TargetOs::matches_str(&[TargetOs::Darwin], "bsd"));
    }

    #[test]
    fn wit_matches_monitor_copy() {
        let crate_wit = include_str!("../wit/app.wit");
        let monitor_wit = include_str!("../../../monitor/wit/app.wit");
        assert_eq!(crate_wit, monitor_wit, "crates/sbm_app_runtime/wit/app.wit drifted from monitor/wit/app.wit");
    }

    #[test]
    fn monitor_wit_matches_monitor_copy() {
        let crate_wit = include_str!("../wit-monitor/monitor.wit");
        let monitor_wit = include_str!("../../../monitor/wit-monitor/monitor.wit");
        assert_eq!(
            crate_wit, monitor_wit,
            "crates/sbm_app_runtime/wit-monitor/monitor.wit drifted from monitor/wit-monitor/monitor.wit"
        );
    }
}
