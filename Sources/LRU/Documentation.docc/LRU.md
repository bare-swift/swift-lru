# ``LRU``

A Sendable, Foundation-free least-recently-used cache for Swift 6, with O(1) operations and value semantics.

## Overview

```swift
import LRU

var jwks = LRUCache<String, [UInt8]>(capacity: 64)
jwks.put("kid-1", keyBytes)
if let key = jwks.get("kid-1") { /* use key; it is now most recent */ }

let value = try jwks.getOrInsert("kid-2") { () throws(FetchError) in try fetchKey("kid-2") }
```

``LRUCache`` is a value type. To share a cache between tasks, keep it in an actor:

```swift
actor KeyCache {
    private var cache = LRUCache<String, [UInt8]>(capacity: 64)
    func key(_ id: String) -> [UInt8]? { cache.get(id) }
    func store(_ id: String, _ key: [UInt8]) { cache.put(id, key) }
}
```

## Topics

### Cache

- ``LRUCache``
