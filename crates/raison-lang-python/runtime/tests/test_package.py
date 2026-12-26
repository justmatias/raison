import raison


def test_package_imports_when_installed() -> None:
    assert raison.__name__ == "raison"
