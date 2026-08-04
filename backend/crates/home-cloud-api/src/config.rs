use std::{
    env::{self, VarError},
    fmt,
    net::{AddrParseError, SocketAddr},
};

use thiserror::Error;
use tracing_subscriber::filter::{EnvFilter, ParseError};

const DEFAULT_LOG_FILTER: &str = "home_cloud_api=info,tower_http=info";

/// Validated configuration required to start the Home Cloud API process.
pub(crate) struct Config {
    bind_address: SocketAddr,
    log_filter: String,
}

impl Config {
    /// Reads configuration from the real process environment.
    pub(crate) fn from_env() -> Result<Self, ConfigError> {
        Self::from_lookup(env::var)
    }

    /// Reads raw values through the supplied lookup function, then applies the
    /// same defaults and validation in production and tests.
    fn from_lookup<F>(lookup: F) -> Result<Self, ConfigError>
    where
        F: Fn(&'static str) -> Result<String, VarError>,
    {
        let bind_address = Self::read_required(EnvVar::BindAddress, &lookup)?
            .parse()
            .map_err(|source| ConfigError::InvalidBindAddress {
                name: EnvVar::BindAddress,
                source,
            })?;

        let log_filter = Self::read_log_filter(&lookup)?;
        EnvFilter::try_new(&log_filter).map_err(|source| ConfigError::InvalidLogFilter {
            name: EnvVar::LogFilter,
            source,
        })?;

        Ok(Self {
            bind_address,
            log_filter,
        })
    }

    fn read_required<F>(name: EnvVar, lookup: &F) -> Result<String, ConfigError>
    where
        F: Fn(&'static str) -> Result<String, VarError>,
    {
        match lookup(name.as_str()) {
            Ok(value) => Ok(value),
            Err(VarError::NotPresent) => Err(ConfigError::Missing { name }),
            Err(VarError::NotUnicode(_)) => Err(ConfigError::NotUnicode { name }),
        }
    }

    fn read_log_filter<F>(lookup: &F) -> Result<String, ConfigError>
    where
        F: Fn(&'static str) -> Result<String, VarError>,
    {
        match lookup(EnvVar::LogFilter.as_str()) {
            Ok(value) if !value.trim().is_empty() => Ok(value),
            Ok(_) | Err(VarError::NotPresent) => Ok(DEFAULT_LOG_FILTER.to_owned()),
            Err(VarError::NotUnicode(_)) => Err(ConfigError::NotUnicode {
                name: EnvVar::LogFilter,
            }),
        }
    }

    pub(crate) const fn bind_address(&self) -> SocketAddr {
        self.bind_address
    }

    pub(crate) fn log_filter(&self) -> &str {
        &self.log_filter
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum EnvVar {
    BindAddress,
    LogFilter,
}

impl EnvVar {
    const fn as_str(self) -> &'static str {
        match self {
            Self::BindAddress => "HOME_CLOUD_API_BIND_ADDRESS",
            Self::LogFilter => "HOME_CLOUD_LOG_FILTER",
        }
    }
}

impl fmt::Display for EnvVar {
    fn fmt(&self, formatter: &mut fmt::Formatter<'_>) -> fmt::Result {
        formatter.write_str(self.as_str())
    }
}

#[derive(Debug, Error)]
pub(crate) enum ConfigError {
    #[error("required environment variable {name} is missing")]
    Missing { name: EnvVar },

    #[error("environment variable {name} contains non-Unicode data")]
    NotUnicode { name: EnvVar },

    #[error("environment variable {name} is not a valid socket address")]
    InvalidBindAddress {
        name: EnvVar,
        #[source]
        source: AddrParseError,
    },

    #[error("environment variable {name} is not a valid log filter")]
    InvalidLogFilter {
        name: EnvVar,
        #[source]
        source: ParseError,
    },
}

#[cfg(test)]
mod tests {
    use super::*;

    const VALID_BIND_ADDRESS: &str = "127.0.0.1:8080";
    const VALID_LOG_FILTER: &str = "home_cloud_api=debug,tower_http=info";

    fn lookup(
        bind_address: Option<&'static str>,
        log_filter: Option<&'static str>,
    ) -> impl Fn(&'static str) -> Result<String, VarError> {
        move |name| match name {
            name if name == EnvVar::BindAddress.as_str() => {
                bind_address.map(str::to_owned).ok_or(VarError::NotPresent)
            }
            name if name == EnvVar::LogFilter.as_str() => {
                log_filter.map(str::to_owned).ok_or(VarError::NotPresent)
            }
            _ => Err(VarError::NotPresent),
        }
    }

    fn expect_config_error(result: Result<Config, ConfigError>, message: &str) -> ConfigError {
        match result {
            Ok(_) => panic!("{message}"),
            Err(error) => error,
        }
    }

    #[test]
    fn parses_valid_required_and_optional_values() {
        let config = Config::from_lookup(lookup(Some(VALID_BIND_ADDRESS), Some(VALID_LOG_FILTER)))
            .expect("valid configuration should parse");

        assert_eq!(
            config.bind_address(),
            VALID_BIND_ADDRESS.parse::<SocketAddr>().unwrap()
        );
        assert_eq!(config.log_filter(), VALID_LOG_FILTER);
    }

    #[test]
    fn rejects_a_missing_bind_address() {
        let error = expect_config_error(
            Config::from_lookup(lookup(None, Some(VALID_LOG_FILTER))),
            "missing bind address should fail",
        );

        assert!(matches!(
            error,
            ConfigError::Missing {
                name: EnvVar::BindAddress
            }
        ));
    }

    #[test]
    fn rejects_an_invalid_bind_address_without_exposing_its_value() {
        const INVALID_VALUE: &str = "private-invalid-bind-address";

        let error = expect_config_error(
            Config::from_lookup(lookup(Some(INVALID_VALUE), Some(VALID_LOG_FILTER))),
            "invalid bind address should fail",
        );
        let message = error.to_string();

        assert!(matches!(
            error,
            ConfigError::InvalidBindAddress {
                name: EnvVar::BindAddress,
                ..
            }
        ));
        assert!(message.contains(EnvVar::BindAddress.as_str()));
        assert!(!message.contains(INVALID_VALUE));
    }

    #[test]
    fn uses_the_default_log_filter_when_missing() {
        let config = Config::from_lookup(lookup(Some(VALID_BIND_ADDRESS), None))
            .expect("missing optional log filter should use the default");

        assert_eq!(config.log_filter(), DEFAULT_LOG_FILTER);
    }

    #[test]
    fn uses_the_default_log_filter_when_blank() {
        let config = Config::from_lookup(lookup(Some(VALID_BIND_ADDRESS), Some("  ")))
            .expect("blank optional log filter should use the default");

        assert_eq!(config.log_filter(), DEFAULT_LOG_FILTER);
    }

    #[test]
    fn rejects_an_invalid_log_filter_without_exposing_its_value() {
        const INVALID_VALUE: &str = "home_cloud_api==private-invalid-filter";

        let error = expect_config_error(
            Config::from_lookup(lookup(Some(VALID_BIND_ADDRESS), Some(INVALID_VALUE))),
            "invalid log filter should fail",
        );
        let message = error.to_string();

        assert!(matches!(
            error,
            ConfigError::InvalidLogFilter {
                name: EnvVar::LogFilter,
                ..
            }
        ));
        assert!(message.contains(EnvVar::LogFilter.as_str()));
        assert!(!message.contains(INVALID_VALUE));
    }
}
