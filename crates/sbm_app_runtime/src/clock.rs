//! Guest-only CPU accounting across async polls and host calls.

use std::future::Future;
use std::pin::Pin;
use std::sync::{Arc, Mutex};
use std::task::{Context, Poll};
use std::time::{Duration, Instant};

/// Tracks time spent running guest Wasm code on a thread, excluding time
/// waiting to be polled again and time spent inside host calls.
#[derive(Default)]
pub struct Clock {
    ran: Duration,
    since: Option<Instant>,
    polled: bool,
    in_host: bool,
}

impl Clock {
    fn run(&mut self) {
        if self.polled && !self.in_host && self.since.is_none() {
            self.since = Some(Instant::now());
        }
    }

    fn stop(&mut self) {
        if let Some(at) = self.since.take() {
            self.ran += at.elapsed();
        }
    }

    pub fn enter_host(&mut self) {
        self.stop();
        self.in_host = true;
    }

    pub fn leave_host(&mut self) {
        self.in_host = false;
        self.run();
    }

    pub fn guest(&self) -> Duration {
        self.ran + self.since.map_or(Duration::ZERO, |at| at.elapsed())
    }
}

/// Future wrapper that ticks [Clock] only while [inner] is actively polled.
pub struct Timed<F> {
    pub inner: Pin<Box<F>>,
    pub clock: Arc<Mutex<Clock>>,
}

impl<F: Future> Future for Timed<F> {
    type Output = F::Output;

    fn poll(self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Self::Output> {
        let this = self.get_mut();
        let _guard = PollGuard::enter(&this.clock);
        this.inner.as_mut().poll(cx)
    }
}

struct PollGuard<'a>(&'a Mutex<Clock>);

impl<'a> PollGuard<'a> {
    fn enter(clock: &'a Mutex<Clock>) -> Self {
        let mut c = clock.lock().unwrap_or_else(|e| e.into_inner());
        c.polled = true;
        c.run();
        Self(clock)
    }
}

impl Drop for PollGuard<'_> {
    fn drop(&mut self) {
        let mut c = self.0.lock().unwrap_or_else(|e| e.into_inner());
        c.stop();
        c.polled = false;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[tokio::test]
    async fn only_running_on_a_thread_counts_as_the_guests_time() {
        let clock = Arc::new(Mutex::new(Clock::default()));
        let c = clock.clone();
        Timed {
            inner: Box::pin(async move {
                std::thread::sleep(Duration::from_millis(80));
                tokio::time::sleep(Duration::from_millis(200)).await;
                c.lock().unwrap_or_else(|e| e.into_inner()).enter_host();
                std::thread::sleep(Duration::from_millis(200));
                c.lock().unwrap_or_else(|e| e.into_inner()).leave_host();
            }),
            clock: clock.clone(),
        }
        .await;
        let guest = clock.lock().unwrap_or_else(|e| e.into_inner()).guest();
        assert!(guest >= Duration::from_millis(80) && guest < Duration::from_millis(250), "{guest:?}");
    }
}
