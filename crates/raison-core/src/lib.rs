pub const VERSION: &str = env!("CARGO_PKG_VERSION");

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct LanguageDescriptor {
    pub id: &'static str,
}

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
