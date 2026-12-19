import Foundation

enum DataParsers {
    static func fields(_ line: String) -> [String] {
        line.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    }

    static func parseDictionary(_ text: String) -> [DictionaryEntry] {
        text.split(whereSeparator: { $0.isNewline }).compactMap { raw in
            let line = String(raw).replacingOccurrences(of: "\r", with: "")
            guard !line.trimmingCharacters(in: .whitespaces).isEmpty, !line.hasPrefix("--") else { return nil }
            let padded = line.padding(toLength: max(76, line.count), withPad: " ", startingAt: 0)
            func slice(_ a: Int, _ b: Int) -> String {
                let s = padded.index(padded.startIndex, offsetBy: min(a, padded.count))
                let e = padded.index(padded.startIndex, offsetBy: min(b, padded.count))
                return String(padded[s..<e]).trimmingCharacters(in: .whitespaces)
            }
            let stems = [slice(0,19), slice(19,38), slice(38,57), slice(57,76)]
            let tailStart = line.index(line.startIndex, offsetBy: min(76, line.count))
            let tail = String(line[tailStart...]).trimmingCharacters(in: .whitespaces)
            let tokens = fields(tail)
            guard let pos = tokens.first else { return nil }
            let grammarCount: Int
            switch pos {
            case "N": grammarCount = 5
            case "PRON", "PACK": grammarCount = 2
            case "ADJ": grammarCount = 3
            case "V": grammarCount = 3
            case "ADV": grammarCount = 1
            case "PREP": grammarCount = 1
            case "NUM": grammarCount = 3
            default: grammarCount = 0
            }
            let attrEnd = min(tokens.count, 1 + grammarCount)
            let attributes = Array(tokens.dropFirst().prefix(grammarCount))
            let metaEnd = min(tokens.count, attrEnd + 5)
            let metadata = attrEnd < metaEnd ? Array(tokens[attrEnd..<metaEnd]) : []
            let meaning = metaEnd < tokens.count ? tokens[metaEnd...].joined(separator: " ") : ""
            return DictionaryEntry(stems: stems, partOfSpeech: pos, attributes: attributes, metadata: metadata, meaning: meaning)
        }
    }

    static func parseInflections(_ text: String) -> [Inflection] {
        text.split(whereSeparator: { $0.isNewline }).compactMap { raw in
            var line = String(raw).replacingOccurrences(of: "\r", with: "")
            if let comment = line.range(of: "--") { line = String(line[..<comment.lowerBound]) }
            let t = fields(line)
            guard !t.isEmpty else { return nil }
            let pos = t[0]
            let attributeCount: Int
            switch pos {
            case "N": attributeCount = 7
            case "ADJ": attributeCount = 8
            case "V": attributeCount = 9
            case "VPAR": attributeCount = 10
            case "PRON", "PACK": attributeCount = 7
            case "SUPINE": attributeCount = 7
            case "NUM": attributeCount = 8
            case "ADV", "PREP": attributeCount = 3
            default: attributeCount = 2
            }
            guard t.count >= attributeCount + 3 else { return nil }
            let attrs = Array(t[1..<(attributeCount - 1)])
            guard let stemIndex = Int(t[attributeCount - 1]) else { return nil }
            guard let endingLength = Int(t[attributeCount]) else { return nil }
            let ending: String
            let ageIndex: Int
            if endingLength == 0 {
                ending = ""
                ageIndex = attributeCount + 1
            } else {
                guard t.count > attributeCount + 3 else { return nil }
                ending = t[attributeCount + 1]
                ageIndex = attributeCount + 2
            }
            guard t.count > ageIndex + 1 else { return nil }
            let age = t[ageIndex]
            let frequency = t[ageIndex + 1]
            return Inflection(partOfSpeech: pos, attributes: attrs, stemIndex: stemIndex, ending: ending == "0" ? "" : ending, age: age, frequency: frequency)
        }
    }

    static func parseUniques(_ text: String) -> [String: Analysis] {
        let lines = text.split(whereSeparator: { $0.isNewline }).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty && !$0.hasPrefix("--") }
        var result: [String: Analysis] = [:]
        var i = 0
        while i + 2 < lines.count {
            let word = lines[i].lowercased()
            let grammar = fields(lines[i + 1])
            let meaning = lines[i + 2]
            if !word.isEmpty, let pos = grammar.first {
                let entry = DictionaryEntry(stems: [word, "", "", ""], partOfSpeech: pos, attributes: Array(grammar.dropFirst()), metadata: [], meaning: meaning)
                result[word] = Analysis(input: word, surface: word, entry: entry, inflection: nil, notes: ["unique form"])
            }
            i += 3
        }
        return result
    }
}
