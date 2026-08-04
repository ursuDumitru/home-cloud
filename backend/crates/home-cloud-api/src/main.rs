mod config;
mod http;
mod shutdown;

use std::{io, process::ExitCode};

use config::{Config, ConfigError};
use thiserror::Error;
use tokio::net::TcpListener;
use tracing_subscriber::filter::EnvFilter;

#[tokio::main]
async fn main() -> ExitCode {
    match run().await {
        Ok(()) => ExitCode::SUCCESS,
        Err(error) => {
            tracing::error!(event = "api_failed", category = error.category());
            eprintln!("{error}");
            ExitCode::FAILURE
        }
    }
}

async fn run() -> Result<(), AppError> {
    load_local_dotenv().map_err(|source| AppError::Dotenv { source })?;
    let config = Config::from_env()?;
    initialize_logging(config.log_filter())?;

    tracing::info!(event = "api_starting");

    let application = http::router();
    let listener = TcpListener::bind(config.bind_address())
        .await
        .map_err(|source| AppError::Bind { source })?;

    tracing::info!(event = "api_started");

    axum::serve(listener, application)
        .with_graceful_shutdown(shutdown::wait())
        .await
        .map_err(|source| AppError::Serve { source })?;

    tracing::info!(event = "api_stopped");
    Ok(())
}

fn initialize_logging(log_filter: &str) -> Result<(), AppError> {
    let filter = EnvFilter::try_new(log_filter).map_err(|_| AppError::Logging)?;

    tracing_subscriber::fmt()
        .with_env_filter(filter)
        .json()
        .with_current_span(true)
        .with_span_list(false)
        .try_init()
        .map_err(|_| AppError::Logging)
}

/// Loads local development values without overriding variables already supplied
/// by a regression command or service manager. A missing `.env` is acceptable;
/// malformed or unreadable files are not.
fn load_local_dotenv() -> Result<(), dotenvy::Error> {
    match dotenvy::dotenv() {
        Ok(_) => Ok(()),
        Err(error) if error.not_found() => Ok(()),
        Err(error) => Err(error),
    }
}

#[derive(Debug, Error)]
enum AppError {
    #[error("failed to load local environment configuration")]
    Dotenv {
        #[source]
        source: dotenvy::Error,
    },

    #[error("configuration error: {0}")]
    Config(#[from] ConfigError),

    #[error("failed to initialize structured logging")]
    Logging,

    #[error("server error: unable to bind the configured address")]
    Bind {
        #[source]
        source: io::Error,
    },

    #[error("server error: HTTP serving failed")]
    Serve {
        #[source]
        source: io::Error,
    },
}

impl AppError {
    const fn category(&self) -> &'static str {
        match self {
            Self::Dotenv { .. } => "dotenv",
            Self::Config(_) => "configuration",
            Self::Logging => "logging",
            Self::Bind { .. } => "bind",
            Self::Serve { .. } => "serve",
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bind_errors_are_sanitized_and_categorized() {
        const PRIVATE_DETAIL: &str = "private-test-address";
        let error = AppError::Bind {
            source: io::Error::new(io::ErrorKind::AddrInUse, PRIVATE_DETAIL),
        };

        assert_eq!(error.category(), "bind");
        assert_eq!(
            error.to_string(),
            "server error: unable to bind the configured address"
        );
        assert!(!error.to_string().contains(PRIVATE_DETAIL));
    }

    #[test]
    fn serving_errors_are_sanitized_and_categorized() {
        const PRIVATE_DETAIL: &str = "private-server-detail";
        let error = AppError::Serve {
            source: io::Error::other(PRIVATE_DETAIL),
        };

        assert_eq!(error.category(), "serve");
        assert_eq!(error.to_string(), "server error: HTTP serving failed");
        assert!(!error.to_string().contains(PRIVATE_DETAIL));
    }
}
