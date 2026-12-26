use raison_core::LanguageDescriptor;

/// Return descriptors for all feature-enabled target-language crates.
#[must_use]
pub fn builtin_languages() -> Vec<LanguageDescriptor> {
    vec![
        #[cfg(feature = "lang-python")]
        raison_lang_python::descriptor(),
    ]
}

#[cfg(test)]
mod tests {
    use super::builtin_languages;

    #[test]
    fn default_build_registers_python() {
        let ids: Vec<&str> = builtin_languages()
            .into_iter()
            .map(|lang| lang.id)
            .collect();
        assert!(ids.contains(&"python"));
    }
}
