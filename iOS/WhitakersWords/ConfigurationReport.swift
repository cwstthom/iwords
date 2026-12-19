import Foundation

public struct ConfigurationReport: Codable, Sendable {
    public let direction: String
    public let inputMode: String
    public let outputProfile: String
    public let failOnUnknown: Bool
    public let fixes: String
    public let uncommon: String
    public let trimOutput: Bool
    public let addons: Bool
    public let spellingTricks: Bool
    public let syncope: Bool
    public let twoWordFallback: Bool
    public let ages, areas, geographies, sources: [String]?
    public let maximumFrequency: String?

    public init(_ config: CLIConfiguration) {
        direction = config.english ? "english-to-latin" : "latin-to-english"
        switch config.inputMode {
        case .automatic: inputMode="automatic"; case .interactive: inputMode="interactive"; case .standardInput: inputMode="stdin"
        case .batchFile(let p): inputMode="batch:\(p)"; case .phrase: inputMode="phrase"; case .positional: inputMode="positional"
        }
        outputProfile=config.outputProfile.rawValue; failOnUnknown=config.failOnUnknown
        fixes=config.lookup.fixMode.rawValue; uncommon=config.lookup.uncommonMode.rawValue; trimOutput=config.format.trimOutput
        addons=config.lookup.enableAddons; spellingTricks=config.lookup.enableSpellingTricks; syncope=config.lookup.enableSyncope; twoWordFallback=config.lookup.enableTwoWordFallback
        ages=config.lookup.metadata.ages?.sorted(); areas=config.lookup.metadata.areas?.sorted(); geographies=config.lookup.metadata.geographies?.sorted(); sources=config.lookup.metadata.sources?.sorted(); maximumFrequency=config.lookup.metadata.maximumFrequencyRank
    }
    public func json() -> String {
        let encoder=JSONEncoder(); encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        return (try? encoder.encode(self)).flatMap { String(data:$0,encoding:.utf8) } ?? "{}"
    }
}
