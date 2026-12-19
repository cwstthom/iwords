import Foundation

extension WhitakersWords {
    func derivedAnalyses(_ word: String, input: String) -> [Analysis] {
        var output: [Analysis] = []
        let tackonCandidates = stripTackons(word)
        for candidate in tackonCandidates {
            output += analyzePrefixSuffix(candidate.form, original: word, input: input, inheritedNotes: candidate.notes)
        }
        return output
    }

    private func stripTackons(_ word: String) -> [(form: String, notes: [String])] {
        var result: [(String,[String])] = [(word,[])]
        for a in addons where a.kind == .tackon && word.hasSuffix(a.surface) && word.count > a.surface.count + 1 {
            let base = String(word.dropLast(a.surface.count))
            if a.isPackon && !base.hasPrefix("qu") { continue }
            let direct = analyze(base, input: base)
            if a.isPackon {
                let compatible = direct.filter { packonCompatible($0, addon: a) }
                if !compatible.isEmpty { result.append((base,["PACKON -\(a.surface): \(a.meaning)"])) }
            } else if direct.contains(where: { tackonCompatible($0, addon: a) }) || a.sourcePOS == "X" {
                result.append((base,["TACKON -\(a.surface): \(a.meaning)"]))
            }
        }
        return result
    }

    private func analyzePrefixSuffix(_ form: String, original: String, input: String, inheritedNotes: [String]) -> [Analysis] {
        var variants: [(String, Addon?)] = [(form,nil)]
        for p in addons where p.kind == .prefix && form.hasPrefix(p.surface) {
            var base = String(form.dropFirst(p.surface.count))
            if let c = p.connector, !c.isEmpty { base = c + base }
            variants.append((base,p))
        }
        var result: [Analysis] = []
        for (base,prefix) in variants {
            if let prefix {
                result += analyze(base, input: input).filter { prefix.permitsSource($0.entry) }.map {
                    Analysis(input: input, surface: original, entry: $0.entry, inflection: $0.inflection,
                             notes: inheritedNotes + ["PREFIX \(prefix.surface)-: \(prefix.meaning)"])
                }
            }
            result += analyzeSuffixes(base, original: original, input: input, prefix: prefix, notes: inheritedNotes)
        }
        return result
    }

    private func analyzeSuffixes(_ form: String, original: String, input: String, prefix: Addon?, notes: [String]) -> [Analysis] {
        var result: [Analysis] = []
        // A suffix belongs to the derived stem, before the ordinary inflection ending.
        for inflection in inflections {
            let ending = normalize(inflection.ending)
            guard form.hasSuffix(ending) else { continue }
            let derivedStem = String(form.dropLast(ending.count))
            for suffix in addons where suffix.kind == .suffix && derivedStem.hasSuffix(suffix.surface) {
                guard targetCompatible(suffix, inflection: inflection) else { continue }
                var sourceStem = String(derivedStem.dropLast(suffix.surface.count))
                if let connector = suffix.connector, !connector.isEmpty { sourceStem += connector }
                for source in sourceEntries(matching: sourceStem, addon: suffix) {
                    if let prefix, !prefix.permitsSource(source) { continue }
                    let virtual = derivedEntry(from: source, suffix: suffix, derivedStem: derivedStem)
                    let addonNotes = notes
                        + (prefix.map { ["PREFIX \($0.surface)-: \($0.meaning)"] } ?? [])
                        + ["SUFFIX -\(suffix.surface): \(suffix.meaning)"]
                    result.append(Analysis(input: input, surface: original, entry: virtual, inflection: inflection, notes: addonNotes))
                }
            }
        }
        return result
    }

    private func sourceEntries(matching stem: String, addon: Addon) -> [DictionaryEntry] {
        entries.filter { entry in
            guard addon.permitsSource(entry) else { return false }
            if let key = addon.sourceType, key > 0, key <= entry.stems.count {
                return normalize(entry.stems[key - 1]) == stem
            }
            return entry.stems.contains { normalize($0) == stem }
        }
    }

    private func targetCompatible(_ addon: Addon, inflection: Inflection) -> Bool {
        let expected = addon.targetPOS
        let actual = inflection.partOfSpeech
        guard expected == "X" || expected == actual || (expected == "V" && ["V","VPAR","SUPINE"].contains(actual)) else { return false }
        let a = addon.targetAttributes, b = inflection.attributes
        switch expected {
        case "N", "ADJ", "PRON", "PACK", "NUM", "V":
            for i in 0..<min(2, min(a.count,b.count)) where a[i] != "0" && a[i] != "X" && a[i] != b[i] { return false }
        case "ADV":
            if let degree = a.first, degree != "X", degree != "0", b.first != degree { return false }
        default: break
        }
        if let key = addon.stemKey, key > 0, inflection.stemIndex != key { return false }
        return true
    }

    private func derivedEntry(from source: DictionaryEntry, suffix: Addon, derivedStem: String) -> DictionaryEntry {
        var stems = [String](repeating: "", count: 4)
        let key = max(1, min(4, suffix.stemKey ?? 1)); stems[key - 1] = derivedStem
        // Populate adjacent keys for regular derived paradigms so citation reconstruction remains useful.
        if suffix.targetPOS == "N" || suffix.targetPOS == "ADJ" { stems[0] = derivedStem; stems[1] = derivedStem }
        if suffix.targetPOS == "V" { stems[0] = derivedStem; stems[1] = derivedStem }
        let attrs = suffix.targetAttributes.isEmpty ? source.attributes : suffix.targetAttributes
        let gloss = suffix.meaning.isEmpty ? source.meaning : "\(suffix.meaning) [from \(source.headword): \(source.meaning)]"
        return DictionaryEntry(stems: stems, partOfSpeech: suffix.targetPOS, attributes: attrs, metadata: source.metadata, meaning: gloss)
    }

    private func packonCompatible(_ analysis: Analysis, addon: Addon) -> Bool {
        guard analysis.entry.partOfSpeech == "PACK" || analysis.entry.partOfSpeech == "PRON" else { return false }
        let required = addon.targetAttributes
        let actual = analysis.entry.attributes
        if required.count > 1, required[1] != "0", actual.count > 1, actual[1] != required[1] { return false }
        if required.count > 2, !["X","0"].contains(required[2]), actual.count > 2, actual[2] != required[2] { return false }
        if addon.surface == "cum", let inflection = analysis.inflection { return inflection.attributes.contains("ABL") }
        return true
    }

    private func tackonCompatible(_ analysis: Analysis, addon: Addon) -> Bool {
        if addon.sourcePOS == "X" { return true }
        guard analysis.entry.partOfSpeech == addon.sourcePOS else { return false }
        let required = addon.targetAttributes
        for i in 0..<min(required.count, analysis.entry.attributes.count) where !["0","X"].contains(required[i]) && required[i] != analysis.entry.attributes[i] { return false }
        return true
    }
}
