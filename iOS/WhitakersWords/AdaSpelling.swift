import Foundation

struct SpellingVariant: Sendable, Hashable { let value: String; let explanation: String }

enum AdaSpelling {
    private static let rules: [(Bool, String, String)] = [
        (true, "adgn", "agn"),
        (true, "adsc", "asc"),
        (true, "adsp", "asp"),
        (true, "arqui", "arci"),
        (true, "arqu", "arcu"),
        (false, "ae", "e"),
        (false, "al", "hal"),
        (false, "am", "ham"),
        (false, "ar", "har"),
        (false, "aur", "or"),
        (false, "dampn", "damn"),
        (true, "dij", "disj"),
        (true, "dir", "disr"),
        (true, "dir", "der"),
        (true, "del", "dil"),
        (true, "ecf", "eff"),
        (true, "ecs", "exs"),
        (true, "es", "ess"),
        (true, "ex", "exs"),
        (false, "eid", "id"),
        (false, "el", "hel"),
        (false, "e", "ae"),
        (true, "faen", "fen"),
        (true, "faen", "foen"),
        (true, "fed", "foed"),
        (true, "fet", "foet"),
        (false, "f", "ph"),
        (false, "gna", "na"),
        (false, "har", "ar"),
        (false, "hal", "al"),
        (false, "ham", "am"),
        (false, "hel", "el"),
        (false, "hol", "ol"),
        (false, "hum", "um"),
        (false, "k", "c"),
        (false, "c", "k"),
        (true, "lub", "lib"),
        (true, "mani", "manu"),
        (false, "na", "gna"),
        (true, "nihil", "nil"),
        (true, "obt", "opt"),
        (true, "obs", "ops"),
        (false, "ol", "hol"),
        (false, "opp", "op"),
        (false, "or", "aur"),
        (false, "ph", "f"),
        (true, "pre", "prae"),
        (true, "subsc", "susc"),
        (true, "subsp", "susp"),
        (true, "subc", "susc"),
        (true, "succ", "susc"),
        (true, "subt", "supt"),
        (true, "subt", "sust"),
        (true, "transv", "trav"),
        (false, "ul", "hul"),
        (false, "uol", "vul"),
        (false, "y", "i"),
        (false, "z", "di"),
        (true, "abs", "aps"),
        (true, "acq", "adq"),
        (true, "ante", "anti"),
        (true, "auri", "aure"),
        (true, "auri", "auru"),
        (false, "circum", "circun"),
        (true, "con", "com"),
        (false, "co", "com"),
        (false, "co", "con"),
        (true, "conl", "coll"),
        (true, "inb", "imb"),
        (true, "inp", "imp"),
        (false, "nun", "non"),
        (true, "quadri", "quadru"),
        (false, "se", "ce"),
    ]

    static func tricks(for word: String) -> [SpellingVariant] {
        var result: [SpellingVariant] = []
        for (prefixOnly, a, b) in rules {
            for (from, to) in [(a,b),(b,a)] where !from.isEmpty {
                if prefixOnly, word.hasPrefix(from) {
                    result.append(.init(value: to + word.dropFirst(from.count), explanation: "TRICK: \(from) may be written \(to)"))
                } else if !prefixOnly, let range = word.range(of: from) {
                    var value = word; value.replaceSubrange(range, with: to)
                    result.append(.init(value: value, explanation: "TRICK: \(from) may be written \(to)"))
                }
            }
        }
        // Orthographic equivalences applied by WORDS around the table-driven rules.
        let simple = [("qu","cu"),("cu","qu"),("ti","ci"),("ci","ti"),("y","i"),("i","y")]
        for (a,b) in simple where word.contains(a) {
            result.append(.init(value: word.replacingOccurrences(of: a, with: b), explanation: "TRICK: \(a) may be written \(b)"))
        }
        return unique(result)
    }

    static func syncopes(for word: String) -> [SpellingVariant] {
        var result: [SpellingVariant] = []
        // Direct ports of Words_Engine.Tricks.Syncope.
        result += replacingEach(word, needle: "ii", replacement: "ivi", note: "SYNCOPE: -ivi- may lose v")
        for fragment in ["as","es","is","os"] {
            result += replacingEach(word, needle: fragment, replacement: String(fragment.first!) + "vi" + String(fragment.last!), note: "SYNCOPE: contracted perfect restores vi")
        }
        for fragment in ["ar","er","or"] {
            result += replacingEach(word, needle: fragment, replacement: String(fragment.first!) + "ve" + String(fragment.last!), note: "SYNCOPE: contracted perfect restores ve")
        }
        result += replacingEach(word, needle: "ier", replacement: "iver", note: "SYNCOPE: ier restores iver")
        for i in word.indices where word[i] == "s" || word[i] == "x" {
            let next = word.index(after: i)
            result.append(.init(value: String(word[...i]) + "is" + String(word[next...]), explanation: "SYNCOPE: perfect may drop is after s/x"))
        }
        return unique(result)
    }

    private static func replacingEach(_ word: String, needle: String, replacement: String, note: String) -> [SpellingVariant] {
        var output: [SpellingVariant] = [], start = word.startIndex
        while start < word.endIndex, let r = word.range(of: needle, range: start..<word.endIndex) {
            var v = word; v.replaceSubrange(r, with: replacement)
            output.append(.init(value: v, explanation: note)); start = word.index(after: r.lowerBound)
        }
        return output
    }
    private static func unique(_ values: [SpellingVariant]) -> [SpellingVariant] {
        var seen=Set<String>(); return values.filter { seen.insert($0.value).inserted }
    }
    static func controlledVariants(for word: String) -> [SpellingVariant] {
        var stages = tricks(for: word)
        if word.contains("qvae") { stages.append(.init(value: word.replacingOccurrences(of: "qvae", with: "quae"), explanation: "TRICK: QVAE normalized to QUAE")) }
        let letters=Array(word)
        for i in 1..<letters.count where letters[i] == letters[i-1] {
            var copy=letters; copy.remove(at:i)
            stages.append(.init(value:String(copy), explanation:"TRICK: doubled consonant may be single"))
        }
        let consonants=Set("bcdfghklmnpqrstxz")
        for i in letters.indices where consonants.contains(letters[i]) {
            var copy=letters; copy.insert(letters[i],at:i)
            stages.append(.init(value:String(copy), explanation:"TRICK: consonant may be doubled"))
        }
        // Flip-flop-flip: allow two ordered table corrections, but cap growth.
        for first in tricks(for: word).prefix(24) {
            for second in tricks(for:first.value).prefix(12) where second.value != word {
                stages.append(.init(value:second.value, explanation:first.explanation+"; "+second.explanation))
            }
        }
        return unique(stages)
    }

}
