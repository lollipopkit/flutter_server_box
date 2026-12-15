//! Shared WebAssembly Component Model plugin runtime for ServerBox App and
//! ServerBox Monitor.

pub mod background;
pub mod clock;
pub mod engine;
pub mod manager;
pub mod metrics;
pub mod package;
pub mod probes;
pub mod runtime;
pub mod sign;
pub mod ui;
pub mod value;

#[cfg(test)]
mod tests {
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
