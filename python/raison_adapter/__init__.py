PROTOCOL_VERSION = 1


def get_protocol_version() -> int:
    """Return the wire protocol version spoken with the Rust CLI."""
    return PROTOCOL_VERSION
