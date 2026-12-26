/// Package version reported by the CLI.
pub const VERSION: &str = env!("CARGO_PKG_VERSION");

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
