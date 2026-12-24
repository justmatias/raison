# raison

Every test needs a reason to exist. The name comes from "raison d'être".

> No tool code yet: a trial on rulepack decides whether this gets built.

## Goal

Limit coding agents when they write tests, and keep the suite clean and maintainable.

1. **Gate:** a new test must catch a small code break that no other test catches.
2. **Upkeep:** when code changes, flag tests that lost their purpose.

It suggests deletions and never makes them.

## Decided

- Start fresh, with no dependency on BeTell or test-reducer.
- Rust is preferred, with Python as the fallback.
- Support several languages if possible. Otherwise start with Python and Rust.

## Open

- How fast must the gate be?
- Which false-alarm rate is acceptable before the gate may block instead of warn?
- Is the first version Python-only?

## Trial

The trial runs against rulepack, using [rulepack#679](https://github.com/justmatias/rulepack/issues/679) as the answer key. Of its 14 deletions, 13 can be judged on Windows. The trial passes if most of those are flagged and almost none of the 30 kept tests are.
