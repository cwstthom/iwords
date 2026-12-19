import Foundation

public enum OutputProfile: String, CaseIterable, Sendable {
    case ada
    case adaPearse = "ada-pearse"
    case meanings
    case json
    case jsonl

    public static var acceptedNames: String { allCases.map(\.rawValue).joined(separator: ", ") }

    public func options() -> WordsFormatOptions {
        var options = WordsFormatOptions.ada
        switch self {
        case .ada:
            options.outputMode = .ada
            options.showPearseCodes = false
        case .adaPearse:
            options.outputMode = .ada
            options.showPearseCodes = true
            options.lineWidth = 79
            options.showDictionaryForms = true
            options.showDictionaryCodes = true
        case .meanings:
            options.outputMode = .meaningsOnly
        case .json:
            options.outputMode = .json
        case .jsonl:
            options.outputMode = .jsonLines
        }
        return options
    }
}

public struct LookupEnvelope: Codable, Sendable {
    public enum Status: String, Codable, Sendable { case found, unknown }
    public let query: String
    public let status: Status
    public let analyses: [Analysis]
    public let messages: [String]

    public init(_ result: LookupResult) {
        query = result.query
        analyses = result.analyses
        messages = result.messages
        status = result.analyses.isEmpty ? .unknown : .found
    }
}
