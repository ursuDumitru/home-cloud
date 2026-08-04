use std::future::pending;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum ShutdownSignal {
    Interrupt,
    Terminate,
}

impl ShutdownSignal {
    const fn as_str(self) -> &'static str {
        match self {
            Self::Interrupt => "SIGINT",
            Self::Terminate => "SIGTERM",
        }
    }
}

/// Waits for an operator or service-manager shutdown request.
pub(crate) async fn wait() {
    let signal = wait_for_signal().await;
    tracing::info!(event = "shutdown_requested", signal = signal.as_str());
}

#[cfg(unix)]
async fn wait_for_signal() -> ShutdownSignal {
    use tokio::signal::unix::{SignalKind, signal};

    let interrupt = async {
        match tokio::signal::ctrl_c().await {
            Ok(()) => ShutdownSignal::Interrupt,
            Err(_) => {
                tracing::error!(
                    event = "shutdown_listener_failed",
                    signal = ShutdownSignal::Interrupt.as_str()
                );
                pending::<ShutdownSignal>().await
            }
        }
    };

    let terminate = async {
        match signal(SignalKind::terminate()) {
            Ok(mut stream) => match stream.recv().await {
                Some(()) => ShutdownSignal::Terminate,
                None => {
                    tracing::error!(
                        event = "shutdown_listener_failed",
                        signal = ShutdownSignal::Terminate.as_str()
                    );
                    pending::<ShutdownSignal>().await
                }
            },
            Err(_) => {
                tracing::error!(
                    event = "shutdown_listener_failed",
                    signal = ShutdownSignal::Terminate.as_str()
                );
                pending::<ShutdownSignal>().await
            }
        }
    };

    tokio::select! {
        signal = interrupt => signal,
        signal = terminate => signal,
    }
}

#[cfg(not(unix))]
async fn wait_for_signal() -> ShutdownSignal {
    match tokio::signal::ctrl_c().await {
        Ok(()) => ShutdownSignal::Interrupt,
        Err(_) => {
            tracing::error!(
                event = "shutdown_listener_failed",
                signal = ShutdownSignal::Interrupt.as_str()
            );
            pending::<ShutdownSignal>().await
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn shutdown_signal_names_are_stable() {
        assert_eq!(ShutdownSignal::Interrupt.as_str(), "SIGINT");
        assert_eq!(ShutdownSignal::Terminate.as_str(), "SIGTERM");
    }
}
