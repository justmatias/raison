/// Package version reported by the CLI.
pub const VERSION: &str = env!("CARGO_PKG_VERSION");

/// Static metadata describing a supported target language crate.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LanguageDescriptor {
    /// Short identifier used in configuration and diagnostics (for example `"python"`).
    pub id: &'static str,
}

/// Format the name and version string for CLI output.
#[must_use]
pub fn version_banner() -> String {
    format!("raison {VERSION}")
}

#[cfg(test)]
mod tests {
    use super::{VERSION, version_banner};

    #[test]
    fn version_banner_includes_package_version() {
        let banner = version_banner();
        assert_eq!(banner, format!("raison {VERSION}"));
    }
}
