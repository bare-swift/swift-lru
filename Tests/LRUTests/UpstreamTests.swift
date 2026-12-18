// SPDX-License-Identifier: Apache-2.0

import Testing
import LRU

/// Ported from the `tests` module of the `lru` crate 0.12.5 (`src/lib.rs`).
/// Rust's `get_mut` / `peek_mut` / `*_mut` variants map to `modify` /
/// `peekModify`; `try_*` variants map to the typed-throws `getOrInsert`.
@Suite("lru crate tests")
struct UpstreamTests {
    struct Failed: Error, Equatable { let message: String }

    static func entries<K, V>(_ c: LRUCache<K, V>) -> [(K, V)] { c.map { ($0.key, $0.value) } }

    @Test func test_unbounded() {
        var cache = LRUCache<Int, Void>.unbounded()
        for i in 0..<13370 { cache.put(i, ()) }
        #expect(cache.count == 13370)
    }

    @Test func test_put_and_get() {
        var cache = LRUCache<String, String>(capacity: 2)
        #expect(cache.isEmpty)
        #expect(cache.put("apple", "red") == nil)
        #expect(cache.put("banana", "yellow") == nil)
        #expect(cache.capacity == 2)
        #expect(cache.count == 2)
        #expect(!cache.isEmpty)
        #expect(cache.get("apple") == "red")
        #expect(cache.get("banana") == "yellow")
    }

    @Test func test_put_and_get_or_insert() {
        var cache = LRUCache<String, String>(capacity: 2)
        #expect(cache.put("apple", "red") == nil)
        #expect(cache.put("banana", "yellow") == nil)
        #expect(cache.getOrInsert("apple") { "orange" } == "red")
        #expect(cache.getOrInsert("banana") { "orange" } == "yellow")
        #expect(cache.getOrInsert("lemon") { "orange" } == "orange")
        #expect(cache.getOrInsert("lemon") { "red" } == "orange")
    }

    @Test func test_try_get_or_insert() throws {
        var cache = LRUCache<String, String>(capacity: 2)
        let ok = { (v: String) in { () throws(Failed) -> String in v } }
        let fail = { () throws(Failed) -> String in throw Failed(message: "failed") }
        #expect(try cache.getOrInsert("apple", ok("red")) == "red")
        #expect(try cache.getOrInsert("apple", fail) == "red")
        #expect(try cache.getOrInsert("banana", ok("orange")) == "orange")
        #expect(throws: Failed(message: "failed")) { try cache.getOrInsert("lemon", fail) }
        #expect(try cache.getOrInsert("banana", fail) == "orange")
        #expect(!cache.contains("lemon"))
    }

    @Test func test_put_and_get_or_insert_mut() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.getOrInsert("apple") { "orange" } == "red")
        cache.modify("apple") { $0 = "blue" }
        #expect(cache.getOrInsert("apple") { "orange" } == "blue")
        #expect(cache.getOrInsert("banana") { "orange" } == "yellow")
        #expect(cache.getOrInsert("lemon") { "orange" } == "orange")
        #expect(cache.getOrInsert("lemon") { "red" } == "orange")
    }

    @Test func test_try_get_or_insert_mut() {
        var cache = LRUCache<Int, String>(capacity: 2)
        cache.put(1, "a")
        cache.put(2, "b")
        cache.put(2, "c")
        let fail = { () throws(Failed) -> String in throw Failed(message: "failed") }
        _ = cache.getOrInsert(2) { "a" }
        cache.modify(2) { $0 = "d" }
        #expect(cache.getOrInsert(2) { "a" } == "d")
        #expect(throws: Failed(message: "failed")) { try cache.getOrInsert(3, fail) }
        #expect(cache.getOrInsert(4) { "b" } == "b")
        #expect(cache.getOrInsert(4) { "a" } == "b")
    }

    @Test func test_put_and_get_mut() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.modify("apple") { $0 } == "red")
        #expect(cache.modify("banana") { $0 } == "yellow")
    }

    @Test func test_get_mut_and_update() {
        var cache = LRUCache<String, Int>(capacity: 2)
        cache.put("apple", 1)
        cache.put("banana", 3)
        cache.modify("apple") { $0 = 4 }
        #expect(cache.count == 2)
        #expect(cache.get("apple") == 4)
        #expect(cache.get("banana") == 3)
    }

    @Test func test_put_update() {
        var cache = LRUCache<String, String>(capacity: 2)
        #expect(cache.put("apple", "red") == nil)
        #expect(cache.put("apple", "green") == "red")
        #expect(cache.count == 1)
        #expect(cache.get("apple") == "green")
    }

    @Test func test_put_removes_oldest() {
        var cache = LRUCache<String, String>(capacity: 2)
        #expect(cache.put("apple", "red") == nil)
        #expect(cache.put("banana", "yellow") == nil)
        #expect(cache.put("pear", "green") == nil)
        #expect(cache.get("apple") == nil)
        #expect(cache.get("banana") == "yellow")
        #expect(cache.get("pear") == "green")
        #expect(cache.put("apple", "green") == nil)
        #expect(cache.put("tomato", "red") == nil)
        #expect(cache.get("pear") == nil)
        #expect(cache.get("apple") == "green")
        #expect(cache.get("tomato") == "red")
    }

    @Test func test_peek() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.peek("banana") == "yellow")
        #expect(cache.peek("apple") == "red")
        cache.put("pear", "green")
        #expect(cache.peek("apple") == nil)
        #expect(cache.peek("banana") == "yellow")
        #expect(cache.peek("pear") == "green")
    }

    @Test func test_peek_mut() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.peekModify("banana") { $0 } == "yellow")
        #expect(cache.peekModify("apple") { $0 } == "red")
        #expect(cache.peekModify("pear") { $0 } == nil)
        cache.put("pear", "green")
        #expect(cache.peekModify("apple") { $0 } == nil)
        #expect(cache.peekModify("banana") { $0 } == "yellow")
        #expect(cache.peekModify("pear") { $0 } == "green")
        cache.peekModify("banana") { $0 = "green" }
        #expect(cache.peekModify("banana") { $0 } == "green")
    }

    @Test func test_peek_lru() {
        var cache = LRUCache<String, String>(capacity: 2)
        #expect(cache.peekLRU() == nil)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.peekLRU()! == ("apple", "red"))
        _ = cache.get("apple")
        #expect(cache.peekLRU()! == ("banana", "yellow"))
        cache.clear()
        #expect(cache.peekLRU() == nil)
    }

    @Test func test_contains() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        cache.put("pear", "green")
        #expect(!cache.contains("apple"))
        #expect(cache.contains("banana"))
        #expect(cache.contains("pear"))
    }

    @Test func test_pop() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.count == 2)
        #expect(cache.get("apple") == "red")
        #expect(cache.get("banana") == "yellow")
        #expect(cache.pop("apple") == "red")
        #expect(cache.count == 1)
        #expect(cache.get("apple") == nil)
        #expect(cache.get("banana") == "yellow")
    }

    @Test func test_pop_entry() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.popEntry("apple")! == ("apple", "red"))
        #expect(cache.count == 1)
        #expect(cache.get("apple") == nil)
        #expect(cache.get("banana") == "yellow")
    }

    @Test func test_pop_lru() {
        var cache = LRUCache<Int, String>(capacity: 200)
        for i in 0..<75 { cache.put(i, "A") }
        for i in 0..<75 { cache.put(i + 100, "B") }
        for i in 0..<75 { cache.put(i + 200, "C") }
        #expect(cache.count == 200)
        for i in 0..<75 { #expect(cache.get(74 - i + 100) == "B") }
        #expect(cache.get(25) == "A")
        for i in 26..<75 { #expect(cache.popLRU()! == (i, "A")) }
        for i in 0..<75 { #expect(cache.popLRU()! == (i + 200, "C")) }
        for i in 0..<75 { #expect(cache.popLRU()! == (74 - i + 100, "B")) }
        #expect(cache.popLRU()! == (25, "A"))
        for _ in 0..<50 { #expect(cache.popLRU() == nil) }
    }

    @Test func test_clear() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.put("banana", "yellow")
        #expect(cache.count == 2)
        cache.clear()
        #expect(cache.count == 0)
    }

    @Test func test_resize_larger() {
        var cache = LRUCache<Int, String>(capacity: 2)
        cache.put(1, "a")
        cache.put(2, "b")
        cache.resize(4)
        cache.put(3, "c")
        cache.put(4, "d")
        #expect(cache.count == 4)
        #expect(cache.get(1) == "a")
        #expect(cache.get(2) == "b")
        #expect(cache.get(3) == "c")
        #expect(cache.get(4) == "d")
    }

    @Test func test_resize_smaller() {
        var cache = LRUCache<Int, String>(capacity: 4)
        cache.put(1, "a")
        cache.put(2, "b")
        cache.put(3, "c")
        cache.put(4, "d")
        cache.resize(2)
        #expect(cache.count == 2)
        #expect(cache.get(1) == nil)
        #expect(cache.get(2) == nil)
        #expect(cache.get(3) == "c")
        #expect(cache.get(4) == "d")
    }

    @Test func test_send() async {
        var cache = LRUCache<Int, String>(capacity: 4)
        cache.put(1, "a")
        let moved = cache
        let value = await Task.detached { moved.peek(1) }.value
        #expect(value == "a")
    }

    @Test func test_iter_forwards() {
        var cache = LRUCache<String, Int>(capacity: 3)
        cache.put("a", 1)
        cache.put("b", 2)
        cache.put("c", 3)
        var it = cache.makeIterator()
        #expect(it.next()! == ("c", 3))
        #expect(it.next()! == ("b", 2))
        #expect(it.next()! == ("a", 1))
        #expect(it.next() == nil)
    }

    @Test func test_iter_backwards() {
        var cache = LRUCache<String, Int>(capacity: 3)
        cache.put("a", 1)
        cache.put("b", 2)
        cache.put("c", 3)
        let back = cache.reversed()
        #expect(back.count == 3)
        #expect(back[0] == ("a", 1))
        #expect(back[1] == ("b", 2))
        #expect(back[2] == ("c", 3))
    }

    @Test func test_iter_clone() {
        var cache = LRUCache<String, Int>(capacity: 3)
        cache.put("a", 1)
        cache.put("b", 2)
        var it = cache.makeIterator()
        var clone = it
        #expect(it.next()! == ("b", 2))
        #expect(clone.next()! == ("b", 2))
        #expect(it.next()! == ("a", 1))
        #expect(clone.next()! == ("a", 1))
        #expect(it.next() == nil)
        #expect(clone.next() == nil)
    }

    @Test func test_into_iter() {
        // `into_iter` drains least recent first.
        var cache = LRUCache<String, Int>(capacity: 3)
        cache.put("a", 1)
        cache.put("b", 2)
        cache.put("c", 3)
        #expect(cache.popLRU()! == ("a", 1))
        #expect(cache.popLRU()! == ("b", 2))
        #expect(cache.popLRU()! == ("c", 3))
        #expect(cache.popLRU() == nil)
    }

    @Test func test_that_pop_actually_detaches_node() {
        var cache = LRUCache<String, Int>(capacity: 5)
        for (k, v) in [("a", 1), ("b", 2), ("c", 3), ("d", 4), ("e", 5)] { cache.put(k, v) }
        #expect(cache.pop("c") == 3)
        cache.put("f", 6)
        let all = Self.entries(cache)
        #expect(all.map(\.0) == ["f", "e", "d", "b", "a"])
        #expect(all.map(\.1) == [6, 5, 4, 2, 1])
    }

    @Test func test_no_memory_leaks() {
        final class DropCounter: @unchecked Sendable {
            nonisolated(unsafe) static var drops = 0
            deinit { Self.drops += 1 }
        }
        DropCounter.drops = 0
        let n = 100
        for _ in 0..<n {
            var cache = LRUCache<Int, DropCounter>(capacity: 1)
            for i in 0..<n { cache.put(i, DropCounter()) }
            cache.clear()
        }
        #expect(DropCounter.drops == n * n)
    }

    @Test func test_promote_and_demote() {
        var cache = LRUCache<Int, Int>(capacity: 5)
        for i in 0..<5 { cache.push(i, i) }
        cache.promote(1)
        cache.promote(0)
        cache.demote(3)
        cache.demote(4)
        #expect(cache.popLRU()! == (4, 4))
        #expect(cache.popLRU()! == (3, 3))
        #expect(cache.popLRU()! == (2, 2))
        #expect(cache.popLRU()! == (1, 1))
        #expect(cache.popLRU()! == (0, 0))
        #expect(cache.popLRU() == nil)
    }

    @Test func test_get_key_value() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        #expect(cache.getKeyValue("apple")! == ("apple", "red"))
        #expect(cache.getKeyValue("banana") == nil)
    }

    @Test func test_get_key_value_mut() {
        var cache = LRUCache<String, String>(capacity: 2)
        cache.put("apple", "red")
        cache.modify("apple") { $0 = "green" }
        #expect(cache.getKeyValue("apple")! == ("apple", "green"))
    }

    @Test func test_clone() {
        var cache = LRUCache<String, Int>(capacity: 3)
        cache.put("a", 1)
        cache.put("b", 2)
        cache.put("c", 3)
        var cloned = cache
        #expect(cache.popLRU()! == ("a", 1))
        #expect(cloned.popLRU()! == ("a", 1))
        #expect(cache.popLRU()! == ("b", 2))
        #expect(cloned.popLRU()! == ("b", 2))
        #expect(cache.popLRU()! == ("c", 3))
        #expect(cloned.popLRU()! == ("c", 3))
        #expect(cache.popLRU() == nil)
        #expect(cloned.popLRU() == nil)
    }
}
