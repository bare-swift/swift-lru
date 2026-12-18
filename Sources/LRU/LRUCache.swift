// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
// Copyright (c) 2026 The bare-swift Project Authors.

/// A bounded cache that evicts the least recently used entry when full.
///
/// Every operation is O(1) on average. Reads that count as a use (``get(_:)``,
/// ``getKeyValue(_:)``, ``modify(_:_:)``, ``getOrInsert(_:_:)``) move the
/// entry to the most-recently-used end; ``peek(_:)`` and the other `peek`
/// methods do not.
///
/// `LRUCache` is a value type with copy-on-write storage, so copying a cache
/// is cheap and the copies are independent. It is `Sendable` when its keys
/// and values are. It has no internal lock: to share one cache between
/// tasks, keep it inside an actor or behind your own mutex.
///
/// ```swift
/// var cache = LRUCache<String, Int>(capacity: 2)
/// cache.put("apple", 3)
/// cache.put("banana", 2)
/// cache.get("apple")          // 3, and "apple" becomes most recent
/// cache.put("pear", 4)        // evicts "banana"
/// ```
///
/// Translated from the Rust crate `lru` (`LruCache`).
public struct LRUCache<Key: Hashable, Value> {
    struct Node {
        var key: Key
        var value: Value
        var prev: Int  // towards most recent; -1 = none
        var next: Int  // towards least recent; -1 = none
    }

    var nodes: [Node?] = []
    var free: [Int] = []
    var index: [Key: Int] = [:]
    var head = -1  // most recently used
    var tail = -1  // least recently used

    /// The maximum number of entries. `Int.max` for an unbounded cache.
    public private(set) var capacity: Int

    /// Create a cache that holds at most `capacity` entries.
    ///
    /// - Precondition: `capacity > 0` (the crate takes a `NonZeroUsize`).
    public init(capacity: Int) {
        precondition(capacity > 0, "LRUCache capacity must be greater than zero")
        self.capacity = capacity
    }

    /// A cache with no capacity limit (`LruCache::unbounded`). Entries leave
    /// only when you remove them.
    public static func unbounded() -> LRUCache {
        LRUCache(capacity: .max)
    }

    /// The number of entries.
    public var count: Int { index.count }

    /// Whether the cache has no entries.
    public var isEmpty: Bool { index.isEmpty }

    // MARK: - Inserting

    /// Insert or update an entry and make it the most recently used.
    ///
    /// If the cache is full and `key` is new, the least recently used entry is
    /// evicted first.
    ///
    /// - Returns: The previous value for `key`, or `nil` if `key` was not
    ///   present. An evicted entry is not returned; use ``push(_:_:)`` for that.
    @discardableResult
    public mutating func put(_ key: Key, _ value: Value) -> Value? {
        if let i = index[key] {
            let old = nodes[i]!.value
            nodes[i]!.value = value
            moveToFront(i)
            return old
        }
        _ = insertNew(key, value)
        return nil
    }

    /// Insert or update an entry, returning whatever it displaced.
    ///
    /// - Returns: `(key, oldValue)` if `key` was already present; the evicted
    ///   least-recently-used entry if the cache was full; otherwise `nil`.
    @discardableResult
    public mutating func push(_ key: Key, _ value: Value) -> (key: Key, value: Value)? {
        if let i = index[key] {
            let old = nodes[i]!.value
            nodes[i]!.value = value
            moveToFront(i)
            return (key, old)
        }
        return insertNew(key, value)
    }

    /// Return the value for `key`, inserting `make()` first if it is absent.
    /// Either way the entry becomes the most recently used.
    ///
    /// If `make` throws, the cache is unchanged and the error propagates.
    /// This covers the crate's `get_or_insert` and `try_get_or_insert`.
    public mutating func getOrInsert<E: Error>(
        _ key: Key,
        _ make: () throws(E) -> Value
    ) throws(E) -> Value {
        if let i = index[key] {
            moveToFront(i)
            return nodes[i]!.value
        }
        let value = try make()
        _ = insertNew(key, value)
        return value
    }

    // MARK: - Reading

    /// The value for `key`, marking it most recently used.
    public mutating func get(_ key: Key) -> Value? {
        guard let i = index[key] else { return nil }
        moveToFront(i)
        return nodes[i]!.value
    }

    /// The stored key and value for `key`, marking it most recently used.
    public mutating func getKeyValue(_ key: Key) -> (key: Key, value: Value)? {
        guard let i = index[key] else { return nil }
        moveToFront(i)
        let n = nodes[i]!
        return (n.key, n.value)
    }

    /// Mutate the value for `key` in place and mark it most recently used
    /// (`get_mut`). Returns `nil` without calling `body` if `key` is absent.
    @discardableResult
    public mutating func modify<R, E: Error>(
        _ key: Key,
        _ body: (inout Value) throws(E) -> R
    ) throws(E) -> R? {
        guard let i = index[key] else { return nil }
        moveToFront(i)
        return try body(&nodes[i]!.value)
    }

    /// Mutate the value for `key` in place without changing its position
    /// (`peek_mut`). Returns `nil` without calling `body` if `key` is absent.
    @discardableResult
    public mutating func peekModify<R, E: Error>(
        _ key: Key,
        _ body: (inout Value) throws(E) -> R
    ) throws(E) -> R? {
        guard let i = index[key] else { return nil }
        return try body(&nodes[i]!.value)
    }

    /// The value for `key`, without changing its position.
    public func peek(_ key: Key) -> Value? {
        guard let i = index[key] else { return nil }
        return nodes[i]!.value
    }

    /// The least recently used entry (the next to be evicted), without
    /// changing its position.
    public func peekLRU() -> (key: Key, value: Value)? {
        guard tail >= 0, let n = nodes[tail] else { return nil }
        return (n.key, n.value)
    }

    /// The most recently used entry, without changing its position.
    public func peekMRU() -> (key: Key, value: Value)? {
        guard head >= 0, let n = nodes[head] else { return nil }
        return (n.key, n.value)
    }

    /// Whether `key` is present. Does not change its position.
    public func contains(_ key: Key) -> Bool {
        index[key] != nil
    }

    // MARK: - Removing and reordering

    /// Remove `key` and return its value.
    @discardableResult
    public mutating func pop(_ key: Key) -> Value? {
        popEntry(key)?.value
    }

    /// Remove `key` and return the stored key and value.
    @discardableResult
    public mutating func popEntry(_ key: Key) -> (key: Key, value: Value)? {
        guard let i = index.removeValue(forKey: key) else { return nil }
        return release(i)
    }

    /// Remove and return the least recently used entry.
    @discardableResult
    public mutating func popLRU() -> (key: Key, value: Value)? {
        guard tail >= 0 else { return nil }
        let i = tail
        index.removeValue(forKey: nodes[i]!.key)
        return release(i)
    }

    /// Make `key` the most recently used entry. Does nothing if it is absent.
    public mutating func promote(_ key: Key) {
        if let i = index[key] { moveToFront(i) }
    }

    /// Make `key` the least recently used entry, so it is evicted next.
    /// Does nothing if it is absent.
    public mutating func demote(_ key: Key) {
        guard let i = index[key], i != tail else { return }
        unlink(i)
        linkBack(i)
    }

    /// Change the capacity, evicting least recently used entries if the cache
    /// now holds too many.
    ///
    /// - Precondition: `capacity > 0`.
    public mutating func resize(_ capacity: Int) {
        precondition(capacity > 0, "LRUCache capacity must be greater than zero")
        if capacity == self.capacity { return }
        while count > capacity { popLRU() }
        self.capacity = capacity
        if count == 0 {
            nodes.removeAll()
            free.removeAll()
        }
    }

    /// Remove every entry. The capacity is unchanged.
    public mutating func clear() {
        nodes.removeAll()
        free.removeAll()
        index.removeAll()
        head = -1
        tail = -1
    }

    // MARK: - Internals

    /// Insert a key known to be absent; evicts and returns the LRU entry if full.
    mutating func insertNew(_ key: Key, _ value: Value) -> (key: Key, value: Value)? {
        var evicted: (key: Key, value: Value)?
        if count == capacity {
            evicted = popLRU()
        }
        let node = Node(key: key, value: value, prev: -1, next: -1)
        let i: Int
        if let slot = free.popLast() {
            nodes[slot] = node
            i = slot
        } else {
            nodes.append(node)
            i = nodes.count - 1
        }
        index[key] = i
        linkFront(i)
        return evicted
    }

    mutating func release(_ i: Int) -> (key: Key, value: Value) {
        unlink(i)
        let n = nodes[i]!
        nodes[i] = nil
        free.append(i)
        return (n.key, n.value)
    }

    mutating func moveToFront(_ i: Int) {
        guard i != head else { return }
        unlink(i)
        linkFront(i)
    }

    mutating func unlink(_ i: Int) {
        let p = nodes[i]!.prev
        let n = nodes[i]!.next
        if p >= 0 { nodes[p]!.next = n } else { head = n }
        if n >= 0 { nodes[n]!.prev = p } else { tail = p }
        nodes[i]!.prev = -1
        nodes[i]!.next = -1
    }

    mutating func linkFront(_ i: Int) {
        nodes[i]!.prev = -1
        nodes[i]!.next = head
        if head >= 0 { nodes[head]!.prev = i } else { tail = i }
        head = i
    }

    mutating func linkBack(_ i: Int) {
        nodes[i]!.next = -1
        nodes[i]!.prev = tail
        if tail >= 0 { nodes[tail]!.next = i } else { head = i }
        tail = i
    }
}

extension LRUCache: Sendable where Key: Sendable, Value: Sendable {}

extension LRUCache.Node: Sendable where Key: Sendable, Value: Sendable {}

// MARK: - Iteration

extension LRUCache: Sequence {
    /// Iterates entries from most to least recently used (`iter`). Iterating
    /// does not change the order. For least-recent first, use `reversed()`.
    public struct Iterator: IteratorProtocol {
        let nodes: [Node?]
        var cursor: Int

        public mutating func next() -> (key: Key, value: Value)? {
            guard cursor >= 0, let n = nodes[cursor] else { return nil }
            cursor = n.next
            return (n.key, n.value)
        }
    }

    public func makeIterator() -> Iterator {
        Iterator(nodes: nodes, cursor: head)
    }

    public var underestimatedCount: Int { count }
}

extension LRUCache.Iterator: Sendable where Key: Sendable, Value: Sendable {}

extension LRUCache: CustomStringConvertible {
    /// Entries from most to least recently used, e.g. `LRUCache(2/3)[c: 3, b: 2]`.
    public var description: String {
        let cap = capacity == .max ? "∞" : String(capacity)
        let items = self.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        return "LRUCache(\(count)/\(cap))[\(items)]"
    }
}
