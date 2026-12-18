// SPDX-License-Identifier: Apache-2.0

import Testing
import LRU

@Suite("Behaviour beyond the crate tests")
struct BehaviourTests {
    @Test("push returns the evicted entry or the replaced value")
    func push() {
        var cache = LRUCache<String, Int>(capacity: 2)
        #expect(cache.push("a", 1) == nil)
        #expect(cache.push("b", 2) == nil)
        #expect(cache.push("a", 10)! == ("a", 1))     // update: same key, old value
        #expect(cache.push("c", 3)! == ("b", 2))      // eviction of LRU
        #expect(cache.count == 2)
    }

    @Test("copies are independent (copy-on-write)")
    func valueSemantics() {
        var a = LRUCache<Int, Int>(capacity: 3)
        a.put(1, 1)
        var b = a
        b.put(2, 2)
        a.modify(1) { $0 = 100 }
        #expect(a.count == 1 && b.count == 2)
        #expect(b.peek(1) == 1)
        #expect(a.peek(1) == 100)
    }

    @Test("peek does not change order; get does")
    func peekVsGet() {
        var c = LRUCache<String, Int>(capacity: 2)
        c.put("a", 1)
        c.put("b", 2)
        _ = c.peek("a")
        c.put("c", 3)
        #expect(!c.contains("a"))
        _ = c.get("b")
        c.put("d", 4)
        #expect(c.contains("b") && !c.contains("c"))
    }

    @Test("peekMRU and description")
    func mruAndDescription() {
        var c = LRUCache<String, Int>(capacity: 3)
        #expect(c.peekMRU() == nil)
        c.put("a", 1)
        c.put("b", 2)
        #expect(c.peekMRU()! == ("b", 2))
        #expect(c.description == "LRUCache(2/3)[b: 2, a: 1]")
        #expect(LRUCache<Int, Int>.unbounded().description == "LRUCache(0/∞)[]")
    }

    @Test("slots are reused after removals")
    func churn() {
        var c = LRUCache<Int, Int>(capacity: 8)
        var model: [Int] = []  // MRU first
        var state: UInt64 = 1
        for _ in 0..<5_000 {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let k = Int(state >> 60)
            switch state >> 58 & 3 {
            case 0, 1:
                c.put(k, k)
                model.removeAll { $0 == k }
                model.insert(k, at: 0)
                if model.count > 8 { model.removeLast() }
            case 2:
                if c.get(k) != nil {
                    model.removeAll { $0 == k }
                    model.insert(k, at: 0)
                }
            default:
                c.pop(k)
                model.removeAll { $0 == k }
            }
            #expect(c.map(\.key) == model)
        }
    }

    @Test("resize to the same capacity is a no-op; shrinking to fewer than count evicts LRU")
    func resize() {
        var c = LRUCache<Int, Int>(capacity: 3)
        for i in 0..<3 { c.put(i, i) }
        c.resize(3)
        #expect(c.count == 3)
        c.resize(1)
        #expect(c.map(\.key) == [2])
        c.put(9, 9)
        #expect(c.map(\.key) == [9])
    }
}
