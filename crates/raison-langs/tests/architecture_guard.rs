use std::collections::BTreeMap;
use std::error::Error;
use std::process::Command;

use serde_json::Value;

struct Dependency {
    name: String,
    kind: Option<String>,
}

fn load_workspace_dependencies() -> Result<BTreeMap<String, Vec<Dependency>>, Box<dyn Error>> {
    let cargo = std::env::var("CARGO").unwrap_or_else(|_| "cargo".to_owned());
    let output = Command::new(cargo)
        .args(["metadata", "--no-deps", "--format-version", "1"])
        .output()?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(format!("cargo metadata failed: {stderr}").into());
    }

    let metadata: Value = serde_json::from_slice(&output.stdout)?;
    let packages = metadata
        .get("packages")
        .and_then(Value::as_array)
        .ok_or("cargo metadata missing packages array")?;

    let mut result = BTreeMap::new();
    for package in packages {
        let name = package
            .get("name")
            .and_then(Value::as_str)
            .ok_or("package missing name")?
            .to_owned();
        let deps = package
            .get("dependencies")
            .and_then(Value::as_array)
            .ok_or("package missing dependencies array")?;

        let mut parsed = Vec::with_capacity(deps.len());
        for dep in deps {
            let dep_name = dep
                .get("name")
                .and_then(Value::as_str)
                .ok_or("dependency missing name")?
                .to_owned();
            let kind = dep.get("kind").and_then(Value::as_str).map(str::to_owned);
            parsed.push(Dependency {
                name: dep_name,
                kind,
            });
        }
        result.insert(name, parsed);
    }

    Ok(result)
}

#[test]
fn workspace_crate_dependencies_respect_language_isolation() -> Result<(), Box<dyn Error>> {
    let workspace = load_workspace_dependencies()?;

    let core_deps = workspace
        .get("raison-core")
        .ok_or("raison-core package not found in workspace")?;
    for dep in core_deps {
        assert!(
            !dep.name.starts_with("tree-sitter-")
                && !dep.name.starts_with("raison-lang-")
                && dep.name != "raison-langs",
            "forbidden language dependency `{}` in raison-core",
            dep.name
        );
    }

    let catalog_deps = workspace
        .get("raison-langs")
        .ok_or("raison-langs package not found in workspace")?;
    for dep in catalog_deps {
        if dep.kind.as_deref() == Some("dev") {
            continue;
        }
        assert!(
            dep.name == "raison-core" || dep.name.starts_with("raison-lang-"),
            "unexpected dependency `{}` in raison-langs",
            dep.name
        );
    }

    let cli_deps = workspace
        .get("raison-cli")
        .ok_or("raison-cli package not found in workspace")?;
    for dep in cli_deps {
        assert!(
            !dep.name.starts_with("tree-sitter-") && !dep.name.starts_with("raison-lang-"),
            "forbidden direct language dependency `{}` in raison-cli",
            dep.name
        );
    }

    let mut lang_crate_count = 0usize;
    for (crate_name, deps) in &workspace {
        if !crate_name.starts_with("raison-lang-") {
            continue;
        }
        lang_crate_count += 1;
        assert!(
            deps.iter()
                .any(|dep| dep.kind.is_none() && dep.name == "raison-core"),
            "{crate_name} must depend on raison-core"
        );
        for dep in deps {
            assert!(
                !dep.name.starts_with("raison-lang-") && dep.name != "raison-langs",
                "{crate_name} must not depend on `{}`",
                dep.name
            );
        }
    }
    assert!(
        lang_crate_count >= 1,
        "expected at least one raison-lang-* crate in workspace"
    );

    Ok(())
}
