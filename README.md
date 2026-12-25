# raison

Every test needs a reason to exist. The name comes from "raison d'être".

> No tool code yet. The [spec](docs/spec.md) says what gets built, in what order, and what each step has to prove first.

## Goal

Limit coding agents when they write tests, and keep the suite clean and maintainable.

1. **Gate:** a new test must catch a small code break that no other test catches.
2. **Upkeep:** when code changes, flag tests that lost their purpose.

It suggests deletions and never makes them.
