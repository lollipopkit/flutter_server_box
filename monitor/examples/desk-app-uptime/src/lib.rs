//! The backend of an example desk app (`kind: wasm`, docs/src/content/docs/development/desk-app-reference.md):
//! a component exporting `api` (`wit/uptime.wit`). `status` answers the
//! machine's name, uptime and CPU use from `sbm:app/metrics` (`status`
//! permission), `who` runs `who` as the agent's account (`process` permission).

wit_bindgen::generate!({ path: ["../../wit", "wit"], world: "example:uptime/uptime", generate_all });

use exports::example::uptime::api::{Guest, Sample};
use sbm::app::{metrics, shell};
use sbm::app::types::Error;

struct Uptime;

impl Guest for Uptime {
    fn status() -> Result<Sample, Error> {
        let samples = metrics::query_latest("core.")?;
        let mut host = None;
        let mut uptime = None;
        let mut cpu = None;
        for s in samples {
            match (s.key.as_str(), s.value) {
                ("core.host.name", metrics::MetricValue::Text(v)) => host = Some(v),
                ("core.host.uptime", metrics::MetricValue::Text(v)) => uptime = Some(v),
                ("core.cpu.total", metrics::MetricValue::Gauge(v)) => cpu = Some(v),
                _ => {}
            }
        }
        Ok(Sample { host, uptime, cpu })
    }

    fn who() -> Result<String, Error> {
        let out = shell::exec("who", None)?;
        Ok(String::from_utf8_lossy(&out.stdout).into_owned())
    }
}

export!(Uptime);
