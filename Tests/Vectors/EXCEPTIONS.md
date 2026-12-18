# Test-parity exceptions

Per [RFC-0002](https://github.com/bare-swift/bare-swift/blob/main/rfcs/0002-test-parity-policy.md), this file documents how the upstream tests map to this package and which are not ported.

## Source: `lru` 0.12.5, `src/lib.rs` test module (44 tests)

Ported in `Tests/LRUTests/UpstreamTests.swift`, keeping the upstream names. API mapping:

- `get_mut`, `get_key_value_mut`, `get_or_insert_mut` → `modify(_:_:)` (plus `getOrInsert`)
- `peek_mut` → `peekModify(_:_:)`
- `try_get_or_insert`, `try_get_or_insert_mut` → `getOrInsert(_:_:)` with a throwing closure
- `iter().next_back()` → `reversed()`; `into_iter` (drains least recent first) → repeated `popLRU()`
- `NonZeroUsize` → `Int` with a `capacity > 0` precondition

Not ported, with reasons:

- `test_with_hasher`: custom hash builders are a Rust feature; Swift uses `Hashable`.
- `test_get_or_insert_ref`, `test_try_get_or_insert_ref`, `test_get_or_insert_mut_ref`, `test_try_get_or_insert_mut_ref`, `test_get_with_borrow`, `test_get_mut_with_borrow`: these test Rust's `Borrow` / `Rc` reference-count behaviour, which has no Swift equivalent.
- `test_multiple_threads`, `test_iter_multiple_threads`: `scoped_threadpool` borrowing. `test_send` covers moving a cache into a detached task.
- `test_iter_forwards_and_backwards`: Swift iterators are single-direction; forward and backward order are covered separately.
- `test_no_memory_leaks_with_clear`, `_with_resize`, `_with_pop`: `Drop`-counting variants of `test_no_memory_leaks`; Swift frees values by ARC, and the one ported variant checks every value is released.
- The `compile_fail` lifetime doctests: Rust-only.

## Additional tests

`BehaviourTests.swift` covers `push` return values, copy-on-write independence, `peek` versus `get` ordering, `description`, and a 5,000-step randomized comparison against a simple array model.

## Refresh

- `lru`: 0.12.5 (crates.io), 2026-12-18
