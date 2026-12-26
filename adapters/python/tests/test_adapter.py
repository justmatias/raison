from raison_adapter import PROTOCOL_VERSION, get_protocol_version


def test_protocol_version_matches_constant_when_queried() -> None:
    assert get_protocol_version() == PROTOCOL_VERSION
    assert get_protocol_version() >= 1
