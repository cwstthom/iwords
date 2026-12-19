import Foundation

public enum CLIParseError: LocalizedError, Equatable {
    case unknownOption(String, suggestion: String?)
    case missingValue(String)
    case invalidValue(option: String, value: String, expected: String)
    case conflictingOptions(String, String)

    public var errorDescription: String? {
        switch self {
        case let .unknownOption(option, suggestion):
            var text = "unknown option '\(option)'"
            if let suggestion { text += "\nDid you mean '\(suggestion)'?" }
            return text + "\nRun 'words-swift --help' for usage."
        case let .missingValue(option):
            return "option '\(option)' requires a value\nRun 'words-swift --help' for usage."
        case let .invalidValue(option, value, expected):
            return "invalid value '\(value)' for \(option); expected \(expected)"
        case let .conflictingOptions(a, b):
            return "options '\(a)' and '\(b)' cannot be used together"
        }
    }
}

public enum CLIInputMode: Sendable, Equatable {
    case automatic
    case interactive
    case standardInput
    case batchFile(String)
    case phrase(String)
    case positional
}

public struct CLIConfiguration: Sendable {
    public var english = false
    public var inputMode: CLIInputMode = .automatic
    public var outputProfile: OutputProfile = .ada
    public var format = WordsFormatOptions.ada
    public var lookup = LookupOptions()
    public var failOnUnknown = false
    public var printConfig = false
    public var printVersion = false
    public var printChecksums = false
    public var terms: [String] = []
    public var showHeadings = false
    public init() {}
}

public struct CLIParser: Sendable {
    private static let options = [
        "--english", "-e", "--interactive", "-i", "--stdin", "--batch", "--phrase", "--headings", "--no-headings", "--format", "--fail-on-unknown", "--fixes", "--uncommon", "--trim", "--print-config", "--version", "--data-checksums",
        "--no-dictionary-forms", "--show-age", "--show-frequency",
        "--show-inflection-flags", "--width", "--age", "--area", "--geo", "--source",
        "--max-frequency", "--no-addons", "--no-tricks", "--no-syncope",
        "--no-two-words", "--help", "-h", "--"
    ]

    public init() {}

    public func parse(_ arguments: [String]) throws -> CLIConfiguration {
        var config = CLIConfiguration()
        var index = 0
        var optionsEnded = false

        func requireValue(for option: String) throws -> String {
            guard index + 1 < arguments.count else { throw CLIParseError.missingValue(option) }
            let candidate = arguments[index + 1]
            guard candidate != "--" && !candidate.hasPrefix("-") else { throw CLIParseError.missingValue(option) }
            index += 1
            return candidate
        }



        func selectInput(_ mode: CLIInputMode, option: String, config: inout CLIConfiguration) throws {
            if config.inputMode != .automatic {
                throw CLIParseError.conflictingOptions(inputOptionName(config.inputMode), option)
            }
            config.inputMode = mode
        }

        func inputOptionName(_ mode: CLIInputMode) -> String {
            switch mode {
            case .interactive: return "--interactive"
            case .standardInput: return "--stdin"
            case .batchFile: return "--batch"
            case .phrase: return "--phrase"
            case .positional: return "positional input"
            case .automatic: return "automatic input"
            }
        }

        while index < arguments.count {
            let argument = arguments[index]
            if optionsEnded { config.terms.append(argument); index += 1; continue }
            if argument == "--" { optionsEnded = true; index += 1; continue }

            switch argument {
            case "--english", "-e": config.english = true
            case "--interactive", "-i": try selectInput(.interactive, option: argument, config: &config)
            case "--stdin": try selectInput(.standardInput, option: argument, config: &config)
            case "--batch":
                let path = try requireValue(for: argument)
                try selectInput(.batchFile(path), option: argument, config: &config)
            case "--phrase":
                let phrase = try requireValue(for: argument)
                guard !phrase.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    throw CLIParseError.invalidValue(option: argument, value: phrase, expected: "nonempty text")
                }
                try selectInput(.phrase(phrase), option: argument, config: &config)
            case "--headings": config.showHeadings = true
            case "--no-headings": config.showHeadings = false
            case "--format":
                let value = try requireValue(for: argument).lowercased()
                guard let profile = OutputProfile(rawValue: value) else {
                    throw CLIParseError.invalidValue(option: argument, value: value, expected: OutputProfile.acceptedNames)
                }
                config.outputProfile = profile
                config.format = profile.options()
            case "--fail-on-unknown": config.failOnUnknown = true
            case "--fixes":
                let value = try requireValue(for: argument).lowercased()
                guard let mode = FixMode(rawValue: value) else { throw CLIParseError.invalidValue(option: argument, value: value, expected: "normal, only, always, disabled") }
                config.lookup.fixMode = mode
            case "--uncommon":
                let value = try requireValue(for: argument).lowercased()
                guard let mode = UncommonMode(rawValue: value) else { throw CLIParseError.invalidValue(option: argument, value: value, expected: "include, omit, only") }
                config.lookup.uncommonMode = mode
            case "--trim":
                let value = try requireValue(for: argument).lowercased()
                guard ["on","off"].contains(value) else { throw CLIParseError.invalidValue(option: argument, value: value, expected: "on or off") }
                config.format.trimOutput = value == "on"
            case "--print-config": config.printConfig = true
            case "--version": config.printVersion = true
            case "--data-checksums": config.printChecksums = true
            case "--no-dictionary-forms": config.format.showDictionaryForms = false
            case "--show-age": config.format.showAge = true
            case "--show-frequency": config.format.showFrequency = true
            case "--show-inflection-flags": config.format.showInflectionFlags = true
            case "--width":
                let raw = try requireValue(for: argument)
                guard let value = Int(raw), (40...240).contains(value) else {
                    throw CLIParseError.invalidValue(option: argument, value: raw, expected: "an integer from 40 through 240")
                }
                config.format.lineWidth = value
            case "--age":
                config.lookup.metadata.ages = try codes(try requireValue(for: argument), option: argument, allowed: Set("ABCDEFGHX".map(String.init)))
            case "--area":
                config.lookup.metadata.areas = try codes(try requireValue(for: argument), option: argument, allowed: Set("ABCDEFGHILMPSTWX".map(String.init)))
            case "--geo":
                config.lookup.metadata.geographies = try codes(try requireValue(for: argument), option: argument, allowed: Set("ABCDEFIJKNPQRSUWX".map(String.init)))
            case "--source":
                config.lookup.metadata.sources = try codes(try requireValue(for: argument), option: argument, allowed: Set("ABCDEFGHIKMNOPQRSTUVWX".map(String.init)))
            case "--max-frequency":
                let value = try requireValue(for: argument).uppercased()
                let allowed: Set<String> = ["A", "B", "C", "D", "E", "F", "I", "J", "N", "X"]
                guard allowed.contains(value) else {
                    throw CLIParseError.invalidValue(option: argument, value: value, expected: allowed.sorted().joined(separator: ","))
                }
                config.lookup.metadata.maximumFrequencyRank = value
            case "--no-addons": config.lookup.enableAddons = false
            case "--no-tricks": config.lookup.enableSpellingTricks = false
            case "--no-syncope": config.lookup.enableSyncope = false
            case "--no-two-words": config.lookup.enableTwoWordFallback = false
            case "--help", "-h": break
            default:
                if argument.hasPrefix("-") {
                    throw CLIParseError.unknownOption(argument, suggestion: nearestOption(to: argument))
                }
                config.terms.append(argument)
            }
            index += 1
        }
        if !config.terms.isEmpty {
            if config.inputMode == .automatic { config.inputMode = .positional }
            else if config.inputMode != .positional {
                throw CLIParseError.conflictingOptions(inputOptionName(config.inputMode), "positional input")
            }
        }
        return config
    }

    private func codes(_ raw: String, option: String, allowed: Set<String>) throws -> Set<String> {
        let pieces = raw.split(separator: ",", omittingEmptySubsequences: false).map { String($0).trimmingCharacters(in: .whitespaces).uppercased() }
        guard !pieces.isEmpty, pieces.allSatisfy({ !$0.isEmpty && $0.count == 1 && allowed.contains($0) }) else {
            throw CLIParseError.invalidValue(option: option, value: raw, expected: "a comma-separated subset of " + allowed.sorted().joined(separator: ","))
        }
        return Set(pieces)
    }

    private func nearestOption(to input: String) -> String? {
        let candidates = Self.options.filter { $0.hasPrefix("--") && $0 != "--" }
        guard let best = candidates.min(by: { distance(input, $0) < distance(input, $1) }), distance(input, best) <= 3 else { return nil }
        return best
    }

    private func distance(_ a: String, _ b: String) -> Int {
        let lhs = Array(a), rhs = Array(b)
        var previous = Array(0...rhs.count)
        for (i, left) in lhs.enumerated() {
            var current = [i + 1] + Array(repeating: 0, count: rhs.count)
            for (j, right) in rhs.enumerated() {
                current[j + 1] = min(current[j] + 1, previous[j + 1] + 1, previous[j] + (left == right ? 0 : 1))
            }
            previous = current
        }
        return previous[rhs.count]
    }
}
