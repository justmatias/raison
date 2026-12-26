use std::collections::BTreeSet;
use std::error::Error;
use std::fs;
use std::path::Path;

fn parse_dependencies(manifest_path: &Path) -> Result<BTreeSet<String>, Box<dyn Error>> {
    let raw = fs::read_to_string(manifest_path)?;
    let mut deps = BTreeSet::new();
    let mut in_dependencies = false;

    for raw_line in raw.lines() {
        let line = raw_line.split('#').next().unwrap_or("").trim();
        if line.is_empty() {
            continue;
        }
        if line.starts_with('[') && line.ends_with(']') {
            in_dependencies = line == "[dependencies]";
            continue;
        }
        if !in_dependencies {
            continue;
        }
        if let Some((lhs, _)) = line.split_once('=') {
            let key = lhs.trim();
            let crate_name = key.split('.').next().unwrap_or(key).trim();
            if !crate_name.is_empty() {
                deps.insert(crate_name.to_owned());
            }
        }
    }

    Ok(deps)
}

#[test]
fn workspace_crate_dependencies_respect_language_isolation() -> Result<(), Box<dyn Error>> {
    let manifest_dir = Path::new(env!("CARGO_MANIFEST_DIR"));
    let crates_dir = manifest_dir
        .parent()
        .ok_or("expected raison-langs to live inside crates/")?;

    // 1. raison-core stays completely language-agnostic.
    let core_deps = parse_dependencies(&crates_dir.join("raison-core/Cargo.toml"))?;
    for dep in &core_deps {
        assert!(
            !dep.starts_with("tree-sitter-")
                && !dep.starts_with("raison-lang-")
                && dep != "raison-langs",
            "forbidden language dependency `{dep}` in raison-core"
        );
    }

    // 2. raison-langs only depends on raison-core and raison-lang-* crates.
    let catalog_deps = parse_dependencies(&manifest_dir.join("Cargo.toml"))?;
    for dep in &catalog_deps {
        assert!(
            dep == "raison-core" || dep.starts_with("raison-lang-"),
            "unexpected dependency `{dep}` in raison-langs"
        );
    }

    // 3. raison-cli never imports language crates or tree-sitter grammars directly.
    let cli_deps = parse_dependencies(&crates_dir.join("raison-cli/Cargo.toml"))?;
    for dep in &cli_deps {
        assert!(
            !dep.starts_with("tree-sitter-") && !dep.starts_with("raison-lang-"),
            "forbidden direct language dependency `{dep}` in raison-cli"
        );
    }

    // 4. Each raison-lang-* crate depends on raison-core and never on sibling lang crates or raison-langs.
    let mut lang_crate_count = 0usize;
    for entry in fs::read_dir(crates_dir)? {
        let path = entry?.path();
        let Some(name) = path.file_name().and_then(|value| value.to_str()) else {
            continue;
        };
        if !name.starts_with("raison-lang-") {
            continue;
        }
        lang_crate_count += 1;
        let deps = parse_dependencies(&path.join("Cargo.toml"))?;
        assert!(
            deps.contains("raison-core"),
            "{name} must depend on raison-core"
        );
        for dep in &deps {
            assert!(
                !dep.starts_with("raison-lang-") && dep != "raison-langs",
                "{name} must not depend on `{dep}`"
            );
        }
    }
    assert!(
        lang_crate_count >= 1,
        "expected at least one raison-lang-* crate in crates/"
    );

    Ok(())
}
