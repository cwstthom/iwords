import Foundation

public struct MetadataFilter: Sendable {
    public var ages: Set<String>? = nil
    public var areas: Set<String>? = nil
    public var geographies: Set<String>? = nil
    public var sources: Set<String>? = nil
    public var maximumFrequencyRank: String? = nil
    public var includeUnknownCodes = true
    public init() {}

    func accepts(entry: DictionaryEntry, inflection: Inflection?) -> Bool {
        let m = entry.metadata + Array(repeating: "X", count: max(0, 5-entry.metadata.count))
        if !accept(m[0], in: ages) || !accept(m[1], in: areas) || !accept(m[2], in: geographies) || !accept(m[4], in: sources) { return false }
        if let maximumFrequencyRank {
            let rank = ["A":0,"B":1,"C":2,"D":3,"E":4,"F":5,"I":6,"J":7,"N":8,"X":9]
            if (rank[m[3]] ?? 9) > (rank[maximumFrequencyRank] ?? 9) { return false }
            if let inflection, (rank[inflection.frequency] ?? 9) > (rank[maximumFrequencyRank] ?? 9) { return false }
        }
        if let ages, let inflection, inflection.age != "X", !ages.contains(inflection.age) { return false }
        return true
    }
    private func accept(_ code: String, in set: Set<String>?) -> Bool {
        guard let set else { return true }; return (code == "X" && includeUnknownCodes) || set.contains(code)
    }
}

struct EnglishIndex {
    private let postings: [String: [Int]]
    init(entries: [DictionaryEntry], normalize: (String)->String) {
        var p: [String:Set<Int>] = [:]
        for (i,e) in entries.enumerated() {
            for token in EnglishIndex.tokens(e.meaning, normalize: normalize) where !EnglishIndex.stop.contains(token) { p[token,default:[]].insert(i) }
        }
        postings = p.mapValues { $0.sorted() }
    }
    func matches(_ query: String, entries: [DictionaryEntry], normalize: (String)->String, limit: Int) -> [DictionaryEntry] {
        let terms = Self.tokens(query, normalize: normalize).filter { !Self.stop.contains($0) }
        guard !terms.isEmpty else { return [] }
        var scores: [Int:Int] = [:]
        for term in terms {
            for (key,ids) in postings where key == term || key.hasPrefix(term) {
                let weight = key == term ? 100 : 30
                for id in ids { scores[id,default:0] += weight }
            }
        }
        return scores.sorted {
            if $0.value != $1.value { return $0.value > $1.value }
            let a=entries[$0.key], b=entries[$1.key]
            let ar=Self.frequency(a), br=Self.frequency(b); return ar == br ? a.headword < b.headword : ar < br
        }.prefix(limit).map { entries[$0.key] }
    }
    private static let stop:Set<String> = ["a","an","and","as","at","be","by","for","from","in","of","on","or","the","to","with"]
    private static func tokens(_ s:String, normalize:(String)->String)->[String] { normalize(s).split { !$0.isLetter }.map(String.init) }
    private static func frequency(_ e:DictionaryEntry)->Int { ["A":0,"B":1,"C":2,"D":3,"E":4,"F":5,"I":6,"J":7,"N":8,"X":9][e.metadata.dropFirst(3).first ?? "X"] ?? 9 }
}
