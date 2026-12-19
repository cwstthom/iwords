import Foundation

public enum LookupDirection: Sendable { case latinToEnglish, englishToLatin }
public enum FixMode: String, Codable, Sendable { case normal, only, always, disabled }
public enum UncommonMode: String, Codable, Sendable { case include, omit, only }

public struct LookupOptions: Sendable {
    public var minDictionaryFrequency: String? = nil
    public var allowedAges: Set<String>? = nil
    public var enableTwoWordFallback = true
    public var enableAddons = true
    public var enableSpellingTricks = true
    public var enableSyncope = true
    public var preserveAllCorrectionHits = true
    public var fixMode: FixMode = .normal
    public var uncommonMode: UncommonMode = .include
    public var metadata = MetadataFilter()
    public init() {}
}

public struct DictionaryEntry: Sendable, Hashable, Codable {
    public let stems: [String]
    public let partOfSpeech: String
    public let attributes: [String]
    public let metadata: [String]
    public let meaning: String

    public var headword: String { stems.first(where: { !$0.isEmpty }) ?? "" }
    public var dictionaryForm: String {
        let parts = stems.filter { !$0.isEmpty }
        return parts.isEmpty ? headword : parts.joined(separator: ", ")
    }
}

public struct Inflection: Sendable, Hashable, Codable {
    public let partOfSpeech: String
    public let attributes: [String]
    public let stemIndex: Int
    public let ending: String
    public let age: String
    public let frequency: String
}

public struct Analysis: Sendable, Hashable, Codable {
    public let input: String
    public let surface: String
    public let entry: DictionaryEntry
    public let inflection: Inflection?
    public let notes: [String]
}

public struct LookupResult: Sendable, Hashable, Codable {
    public let query: String
    public let analyses: [Analysis]
    public let messages: [String]
}

public enum WordsError: LocalizedError {
    case missingResource(String)
    case unreadableResource(String)
    public var errorDescription: String? {
        switch self {
        case .missingResource(let name): return "Missing resource: \(name)"
        case .unreadableResource(let name): return "Unable to read resource: \(name)"
        }
    }
}

struct ParseIdentity: Hashable {
    let stems: [String]
    let partOfSpeech: String
    let dictionaryAttributes: [String]
    let dictionaryMetadata: [String]
    let inflectionPartOfSpeech: String
    let inflectionAttributes: [String]
    let stemIndex: Int
    let ending: String
    let transformations: [String]

    init(_ analysis: Analysis) {
        stems = analysis.entry.stems
        partOfSpeech = analysis.entry.partOfSpeech
        dictionaryAttributes = analysis.entry.attributes
        dictionaryMetadata = analysis.entry.metadata
        inflectionPartOfSpeech = analysis.inflection?.partOfSpeech ?? ""
        inflectionAttributes = analysis.inflection?.attributes ?? []
        stemIndex = analysis.inflection?.stemIndex ?? 0
        ending = analysis.inflection?.ending ?? ""
        transformations = analysis.notes
    }
}
