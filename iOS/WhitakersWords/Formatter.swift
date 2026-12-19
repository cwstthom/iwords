import Foundation

public enum WordsOutputMode: Sendable { case ada, meaningsOnly, json, jsonLines }
public struct WordsFormatOptions: Sendable {
    public var showDictionaryForms=true, showAge=false, showFrequency=false, uppercaseCodes=true
    public var showPearseCodes=false, showDictionaryCodes=true, showInflectionFlags=false
    public var lineWidth=79, outputMode: WordsOutputMode = .ada
    public var trimOutput=true
    public init() {}
    public static let ada = WordsFormatOptions()
}
public enum PearseSymbol: Int, Sendable { case unknown=0, inflection=1, citationForm=2, gloss=3, unknowns2=4, affix=5, trick=6
    var formatted:String { String(format:"%02d ",rawValue) }
}

public enum WordsFormatter {
    private static let ages=["A":"Archaic","B":"Early","C":"Classic","D":"Late","E":"Later","F":"Medieval","G":"NeoLatin","H":"Modern"]
    private static let frequencies=["A":"veryfreq","B":"frequent","C":"common","D":"lesser","E":"uncommon","F":"veryrare","I":"inscript","J":"graffiti","N":"Pliny"]
    public static func text(_ result:LookupResult, options:WordsFormatOptions = .ada)->String {
        if options.outputMode == .json { return json(result) }
        if options.outputMode == .jsonLines { return jsonLines(result) }
        if options.outputMode == .meaningsOnly { return result.analyses.map { $0.entry.meaning }.uniqued().joined(separator:"\n") }
        var lines:[String]=[], previous:DictionaryEntry?
        for a in result.analyses {
            if let i=a.inflection { lines.append(inflectionLine(a,i,options)) }
            if options.showDictionaryForms && previous != a.entry {
                lines.append(dictionaryLine(a.entry,options))
                lines += wrap(a.entry.meaning,width:options.lineWidth,prefix:options.showPearseCodes ? PearseSymbol.gloss.formatted : "")
                previous=a.entry
            }
            for note in a.notes {
                let symbol = note.contains("PREFIX") || note.contains("SUFFIX") || note.contains("TACKON") || note.contains("PACKON") ? PearseSymbol.affix : PearseSymbol.trick
                lines.append((options.showPearseCodes ? symbol.formatted : "") + note)
            }
            lines.append("")
        }
        for m in result.messages { lines.append((options.showPearseCodes ? PearseSymbol.unknowns2.formatted : "")+"UNKNOWN: "+m.replacingOccurrences(of:"No match for ",with:"")) }
        let rendered = lines.joined(separator:"\n")
        return options.trimOutput ? rendered.trimmingCharacters(in:.whitespacesAndNewlines) : rendered
    }
    private static func inflectionLine(_ a:Analysis,_ i:Inflection,_ o:WordsFormatOptions)->String {
        let code: PearseSymbol = a.notes.isEmpty ? .inflection : (a.notes.contains(where:{$0.contains("PREFIX") || $0.contains("SUFFIX") || $0.contains("TACKON")}) ? .affix : .trick)
        let surface=a.surface.lowercased(), stem=surface.hasSuffix(i.ending.lowercased()) ? String(surface.dropLast(i.ending.count)) : surface
        let dotted=i.ending.isEmpty ? stem : stem+"."+i.ending.lowercased()
        var line=(o.showPearseCodes ? code.formatted : "")+dotted
        line=pad(line,to:o.showPearseCodes ? 25 : 22)+i.partOfSpeech.padding(toLength:6,withPad:" ",startingAt:0)+i.attributes.joined(separator:" ")
        if o.showInflectionFlags {
            if let age=ages[i.age] { line += "  "+age }; if let f=frequencies[i.frequency] { line += "  "+f }
        }
        return line
    }
    private static func dictionaryLine(_ e:DictionaryEntry,_ o:WordsFormatOptions)->String {
        var line=(o.showPearseCodes ? PearseSymbol.citationForm.formatted : "")+CitationForm.make(e)+"  "
        if o.showDictionaryCodes { line += e.partOfSpeech+" "+e.attributes.joined(separator:" ") }
        let m=e.metadata+Array(repeating:"X",count:max(0,5-e.metadata.count))
        if o.showAge || m[0] != "X", let v=ages[m[0]] { line += "  "+v }
        if o.showFrequency || ["D","E","F","I","J","N"].contains(m[3]), let v=frequencies[m[3]] { line += "  "+v }
        return line
    }
    private static func wrap(_ value:String,width:Int,prefix:String)->[String] {
        var out:[String]=[], line=prefix
        for word in value.split(separator:" ").map(String.init) {
            let separator=line.isEmpty || line==prefix ? "":" "
            if line.count+separator.count+word.count > width { out.append(line); line=String(repeating:" ",count:prefix.count)+word }
            else { line += separator+word }
        }
        if !line.isEmpty { out.append(line) }; return out
    }
    private static func pad(_ s:String,to n:Int)->String { s.count>=n ? s+" " : s+String(repeating:" ",count:n-s.count) }
    private static func encoder(pretty: Bool) -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.prettyPrinted, .sortedKeys] : [.sortedKeys]
        return encoder
    }
    private static func json(_ result: LookupResult) -> String {
        guard let data = try? encoder(pretty: true).encode(LookupEnvelope(result)) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
    private static func jsonLines(_ result: LookupResult) -> String {
        guard let data = try? encoder(pretty: false).encode(LookupEnvelope(result)) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
private extension Array where Element:Hashable { func uniqued()->[Element] { var s=Set<Element>(); return filter{s.insert($0).inserted} } }
