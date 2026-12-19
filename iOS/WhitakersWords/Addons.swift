import Foundation

struct Addon: Sendable, Hashable {
    enum Kind: String, Sendable { case prefix = "PREFIX", suffix = "SUFFIX", tackon = "TACKON" }
    let kind: Kind
    let surface: String
    let connector: String?
    let sourcePOS: String
    let sourceType: Int?
    let targetPOS: String
    let targetAttributes: [String]
    let stemKey: Int?
    let meaning: String
    var isPackon: Bool { targetPOS == "PACK" || sourcePOS == "PACK" }

    func permitsSource(_ entry: DictionaryEntry) -> Bool {
        if sourcePOS == "X" { return ["N","ADJ","ADV","V"].contains(entry.partOfSpeech) }
        guard entry.partOfSpeech == sourcePOS || (sourcePOS == "PACK" && entry.partOfSpeech == "PACK") else { return false }
        return true
    }
}

enum AddonParser {
    static func parse(_ text: String) -> [Addon] {
        let lines = text.split(omittingEmptySubsequences: false, whereSeparator: { $0.isNewline }).map {
            String($0).replacingOccurrences(of: "\r", with: "").trimmingCharacters(in: .whitespaces)
        }
        var result: [Addon] = [], i = 0
        while i < lines.count {
            let header = tokens(lines[i])
            guard let name = header.first, let kind = Addon.Kind(rawValue: name), header.count >= 2 else { i += 1; continue }
            let surface = header[1].lowercased()
            let connector = header.count > 2 ? header[2].lowercased() : nil
            var j = i + 1
            while j < lines.count && (lines[j].isEmpty || lines[j].hasPrefix("--")) { j += 1 }
            guard j < lines.count else { break }
            let grammar = tokens(lines[j]); j += 1
            var meaningParts: [String] = []
            while j < lines.count {
                let t = tokens(lines[j])
                if let first = t.first, Addon.Kind(rawValue: first) != nil { break }
                if !lines[j].isEmpty && !lines[j].hasPrefix("--") { meaningParts.append(lines[j]) }
                j += 1
            }
            let parsed = parseGrammar(kind: kind, grammar: grammar)
            result.append(Addon(kind: kind, surface: surface, connector: connector,
                                sourcePOS: parsed.sourcePOS, sourceType: parsed.sourceType,
                                targetPOS: parsed.targetPOS, targetAttributes: parsed.targetAttributes,
                                stemKey: parsed.stemKey, meaning: meaningParts.joined(separator: " ")))
            i = j
        }
        return result
    }

    private static func parseGrammar(kind: Addon.Kind, grammar: [String]) -> (sourcePOS: String, sourceType: Int?, targetPOS: String, targetAttributes: [String], stemKey: Int?) {
        guard let source = grammar.first else { return ("X", nil, "X", [], nil) }
        if kind == .prefix { return (source, nil, grammar.dropFirst().first ?? source, [], nil) }
        if kind == .tackon { return (source, Int(grammar.dropFirst().first ?? ""), source, Array(grammar.dropFirst()), nil) }
        // SUFFIX syntax: FROM_POS FROM_STEM_KEY TO_POS TO_ENTRY_FIELDS... NEW_STEM_KEY
        let sourceKey = Int(grammar.dropFirst().first ?? "")
        let target = grammar.dropFirst(2).first ?? "X"
        let remainder = Array(grammar.dropFirst(3))
        let newStemKey = remainder.last.flatMap(Int.init)
        return (source, sourceKey, target, newStemKey == nil ? remainder : Array(remainder.dropLast()), newStemKey)
    }

    private static func tokens(_ line: String) -> [String] {
        let body = line.components(separatedBy: "--").first ?? line
        return body.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }
}
