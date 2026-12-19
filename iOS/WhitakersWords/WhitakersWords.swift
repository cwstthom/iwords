import Foundation

public final class WhitakersWords: @unchecked Sendable {
    public let entries: [DictionaryEntry]
    public let inflections: [Inflection]
    private let uniques: [String: Analysis]
    let addons: [Addon]
    private var entriesByStem: [String: [Int: [String: [DictionaryEntry]]]] = [:]
    private var entriesByHeadword: [String: [DictionaryEntry]] = [:]
    private var indexedInflections: [(ending: String, inflection: Inflection)] = []
    private var englishIndex: EnglishIndex!

    public init(bundle: Bundle = .main) throws {
        func load(_ name: String, _ ext: String) throws -> String {
            guard let url = bundle.url(forResource: name, withExtension: ext) else { throw WordsError.missingResource("\(name).\(ext)") }
            guard let value = try? String(contentsOf: url, encoding: .utf8) else { throw WordsError.unreadableResource("\(name).\(ext)") }
            return value
        }
        entries = DataParsers.parseDictionary(try load("DICTLINE", "GEN"))
        inflections = DataParsers.parseInflections(try load("INFLECTS", "LAT"))
        uniques = DataParsers.parseUniques(try load("UNIQUES", "LAT"))
        addons = AddonParser.parse(try load("ADDONS", "LAT"))
        for entry in entries {
            entriesByHeadword[normalize(entry.headword), default: []].append(entry)
            for (stemIndex, stem) in entry.stems.enumerated() {
                let normalizedStem = normalize(stem)
                guard !normalizedStem.isEmpty else { continue }
                entriesByStem[entry.partOfSpeech, default: [:]][stemIndex + 1, default: [:]][normalizedStem, default: []].append(entry)
            }
        }
        indexedInflections = inflections.map { (normalize($0.ending), $0) }
        englishIndex = EnglishIndex(entries: entries, normalize: { value in
            value.lowercased().folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
                .replacingOccurrences(of: "j", with: "i").replacingOccurrences(of: "v", with: "u")
        })
    }

    public func lookup(_ query: String, direction: LookupDirection = .latinToEnglish, options: LookupOptions = .init()) -> LookupResult {
        switch direction {
        case .latinToEnglish: return latinLookup(query, options: options)
        case .englishToLatin: return englishLookup(query)
        }
    }

    public func latinLookup(_ query: String, options: LookupOptions = .init()) -> LookupResult {
        let words = tokenize(query)
        var all: [Analysis] = []
        var messages: [String] = []
        for word in words {
            let normalized = normalize(word)
            if let unique = uniques[normalized] { all.append(unique); continue }
            var found = analyze(normalized, input: word)
            let directFound = found
            if options.fixMode != .disabled && (found.isEmpty || options.fixMode == .always || options.fixMode == .only || options.preserveAllCorrectionHits) {
                var corrections: [Analysis] = []
                if options.enableSyncope {
                    corrections += AdaSpelling.syncopes(for: normalized).flatMap { variant in
                        analyze(variant.value, input: word).filter { $0.inflection?.stemIndex == 3 }.map {
                            Analysis(input: word, surface: normalized, entry: $0.entry, inflection: $0.inflection, notes: $0.notes + [variant.explanation])
                        }
                    }
                }
                if options.enableSpellingTricks {
                    corrections += AdaSpelling.controlledVariants(for: normalized).flatMap { variant in
                        analyze(variant.value, input: word).map {
                            Analysis(input: word, surface: normalized, entry: $0.entry, inflection: $0.inflection, notes: $0.notes + [variant.explanation])
                        }
                    }
                }
                switch options.fixMode {
                case .only: found = corrections
                case .always: found = directFound + corrections
                case .normal: if found.isEmpty || options.preserveAllCorrectionHits { found += corrections }
                case .disabled: break
                }
            }
            if found.isEmpty && options.enableAddons { found = derivedAnalyses(normalized, input: word) }
            if found.isEmpty && options.enableTwoWordFallback { found = analyzeTwoWords(normalized, input: word) }
            found = filter(found, options: options)
                .filter { options.metadata.accepts(entry: $0.entry, inflection: $0.inflection) }
                .filter { analysis in
                    let uncommon = isUncommon(analysis)
                    switch options.uncommonMode { case .include: return true; case .omit: return !uncommon; case .only: return uncommon }
                }
            if found.isEmpty { messages.append("No match for \(word)") }
            all.append(contentsOf: found)
        }
        return LookupResult(query: query, analyses: sortLikeAda(deduplicate(all)), messages: messages)
    }

    public func englishLookup(_ query: String, limit: Int = 50) -> LookupResult {
        let matches = englishIndex.matches(query, entries: entries, normalize: normalize, limit: limit)
        let analyses = matches.map { Analysis(input: query, surface: $0.headword, entry: $0, inflection: nil, notes: ["English index match"]) }
        return LookupResult(query: query, analyses: analyses, messages: analyses.isEmpty ? ["No English gloss match"] : [])
    }

    func analyze(_ word: String, input: String) -> [Analysis] {
        var output: [Analysis] = []
        for (ending, inflection) in indexedInflections where word.hasSuffix(ending) {
            let endingCount = ending.count
            let surfaceStem = String(word.dropLast(endingCount))
            for entry in candidateEntries(for: inflection, stem: surfaceStem) {
                guard compatible(entry, inflection) else { continue }
                output.append(Analysis(input: input, surface: word, entry: entry, inflection: inflection, notes: []))
            }
        }
        // Uninflected dictionary words, especially PREP/CONJ/INTERJ/ADV.
        for entry in entriesByHeadword[word] ?? [] {
            output.append(Analysis(input: input, surface: word, entry: entry, inflection: nil, notes: ["dictionary form"]))
        }
        return output
    }

    private func analyzeTwoWords(_ word: String, input: String) -> [Analysis] {
        guard word.count >= 5 else { return [] }
        let forbidden: Set<String> = ["dis","ex","in","per","prae","pro","re","si","sub","super","trans"]
        let midpoint = word.count / 2
        let offsets = (2...(word.count-2)).sorted { abs($0-midpoint) < abs($1-midpoint) }
        var output: [Analysis] = []
        for offset in offsets {
            let cut=word.index(word.startIndex,offsetBy:offset), left=String(word[..<cut]), right=String(word[cut...])
            if forbidden.contains(left) { continue }
            let a=analyze(left,input:left), b=analyze(right,input:right)
            guard !a.isEmpty && !b.isEmpty else { continue }
            let note="TRICK: May be 2 words combined (\(left)+\(right)); if not obvious, probably incorrect"
            output += (a+b).filter { $0.entry.partOfSpeech != "NUM" || !$0.entry.meaning.isEmpty }.map {
                Analysis(input:input,surface:$0.surface,entry:$0.entry,inflection:$0.inflection,notes:$0.notes+[note])
            }
        }
        return output
    }

    private func isUncommon(_ analysis: Analysis) -> Bool {
        let rare: Set<String> = ["D","E","F","I","J","N"]
        let dictionaryFrequency = analysis.entry.metadata.dropFirst(3).first ?? "X"
        return rare.contains(dictionaryFrequency) || rare.contains(analysis.inflection?.frequency ?? "X")
    }

    private func filter(_ values: [Analysis], options: LookupOptions) -> [Analysis] {
        let ranks = ["A":0,"B":1,"C":2,"D":3,"E":4,"F":5,"I":6,"J":7,"N":8,"X":9]
        return values.filter { a in
            if let ages = options.allowedAges, let age = a.entry.metadata.first, age != "X", !ages.contains(age) { return false }
            if let minimum = options.minDictionaryFrequency, a.entry.metadata.count > 3 {
                let actual = a.entry.metadata[3]
                if (ranks[actual] ?? 9) > (ranks[minimum] ?? 9) { return false }
            }
            return true
        }
    }



    private func candidateEntries(for inflection: Inflection, stem: String) -> [DictionaryEntry] {
        let partOfSpeech = ["VPAR", "SUPINE"].contains(inflection.partOfSpeech) ? "V" : inflection.partOfSpeech
        return entriesByStem[partOfSpeech]?[inflection.stemIndex]?[stem] ?? []
    }

    private func compatible(_ entry: DictionaryEntry, _ inflection: Inflection) -> Bool {
        func number(_ string: String?) -> Int? { string.flatMap(Int.init) }
        switch inflection.partOfSpeech {
        case "N", "ADJ", "PRON", "PACK", "NUM":
            let entryMajor = number(entry.attributes.first)
            let entryMinor = number(entry.attributes.dropFirst().first)
            let inflMajor = number(inflection.attributes.first)
            let inflMinor = number(inflection.attributes.dropFirst().first)
            return (inflMajor == 0 || entryMajor == inflMajor) && (inflMinor == 0 || entryMinor == inflMinor)
        case "V", "VPAR", "SUPINE":
            let entryMajor = number(entry.attributes.first)
            let entryMinor = number(entry.attributes.dropFirst().first)
            let inflMajor = number(inflection.attributes.first)
            let inflMinor = number(inflection.attributes.dropFirst().first)
            return (inflMajor == 0 || entryMajor == inflMajor) && (inflMinor == 0 || entryMinor == inflMinor)
        default: return true
        }
    }

    private func tokenize(_ value: String) -> [String] {
        value.split { !$0.isLetter && $0 != "'" }.map(String.init)
    }

    func normalize(_ value: String) -> String {
        value.lowercased().folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX")).replacingOccurrences(of: "j", with: "i").replacingOccurrences(of: "v", with: "u")
    }

    private func sortLikeAda(_ values: [Analysis]) -> [Analysis] {
        let frequencyRank = ["A":0,"B":1,"C":2,"D":3,"E":4,"F":5,"I":6,"J":7,"N":8,"X":9]
        let ageRank = ["A":0,"B":1,"C":2,"D":3,"E":4,"F":5,"G":6,"H":7,"X":8]
        return values.enumerated().sorted { lhs, rhs in
            let l = lhs.element, r = rhs.element
            let lf = frequencyRank[l.entry.metadata.dropFirst(3).first ?? "X"] ?? 9
            let rf = frequencyRank[r.entry.metadata.dropFirst(3).first ?? "X"] ?? 9
            if lf != rf { return lf < rf }
            let la = ageRank[l.entry.metadata.first ?? "X"] ?? 8
            let ra = ageRank[r.entry.metadata.first ?? "X"] ?? 8
            if la != ra { return la < ra }
            let lAddon = l.notes.isEmpty ? 0 : 1, rAddon = r.notes.isEmpty ? 0 : 1
            if lAddon != rAddon { return lAddon < rAddon }
            if l.entry.headword != r.entry.headword { return l.entry.headword < r.entry.headword }
            return lhs.offset < rhs.offset
        }.map { $0.element }
    }

    private func deduplicate(_ values: [Analysis]) -> [Analysis] {
        var seen = Set<ParseIdentity>()
        return values.filter { seen.insert(ParseIdentity($0)).inserted }
    }

}
