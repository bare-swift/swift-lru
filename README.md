# swift-lru

A Sendable, Foundation-free least-recently-used cache for Swift 6: O(1) `get`, `put`, `pop`, `promote` and `demote`, copy-on-write value semantics, and no unsafe code.

Part of the [bare-swift](https://github.com/bare-swift) ecosystem.

## Install

```swift
.package(url: "https://github.com/bare-swift/swift-lru.git", from: "0.1.0")
```

```swift
.product(name: "LRU", package: "swift-lru")
```

## Usage

```swift
import LRU

var cache = LRUCache<String, Int>(capacity: 2)
cache.put("apple", 3)
cache.put("banana", 2)

cache.get("apple")            // 3 — "apple" is now most recently used
cache.put("pear", 4)          // evicts "banana"
cache.peek("pear")            // 4, without changing the order
cache.push("kiwi", 1)         // returns the evicted ("apple", 3)

cache.modify("pear") { $0 += 1 }
let n = cache.getOrInsert("fig") { 7 }

for (key, value) in cache {   // most recent first
    print(key, value)
}
```

`getOrInsert` takes a typed-throws closure, so a failed load leaves the cache unchanged and rethrows your error.

`LRUCache` has no internal lock. Share one between tasks by keeping it in an actor.

## Documentation

Full DocC documentation: <https://bare-swift.github.io/swift-lru/>

## Source

Translated from the Rust crate [`lru`](https://crates.io/crates/lru). See [NOTICE](NOTICE).

## License

Apache License 2.0 with LLVM exceptions. See [LICENSE](LICENSE).
