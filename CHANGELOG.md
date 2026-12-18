# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [0.1.0] - 2026-12-18

### Added
- `LRUCache<Key, Value>`: a bounded (or `unbounded()`) least-recently-used cache with copy-on-write value semantics, `Sendable` when its keys and values are.
- `put`, `push`, `getOrInsert` (typed throws), `get`, `getKeyValue`, `modify`, `peek`, `peekModify`, `peekLRU`, `peekMRU`, `contains`, `pop`, `popEntry`, `popLRU`, `promote`, `demote`, `resize` and `clear`.
- `Sequence` conformance, most recently used first.
- Tests port the `lru` crate's test module.

### Notes
- This package has no error enum: no operation can fail except a capacity of zero, which is a precondition (the crate takes a `NonZeroUsize`).
