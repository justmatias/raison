use raison_core::LanguageDescriptor;

pub const PYTHON_LANGUAGE: LanguageDescriptor = LanguageDescriptor { id: "python" };

#[must_use]
pub const fn descriptor() -> LanguageDescriptor {
    PYTHON_LANGUAGE
}

#[cfg(test)]
mod tests {
    use super::descriptor;

    #[test]
    fn descriptor_identifies_python() {
        assert_eq!(descriptor().id, "python");
    }
}
