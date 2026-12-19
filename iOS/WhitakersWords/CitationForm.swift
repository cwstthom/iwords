import Foundation

enum CitationForm {
    static func make(_ e: DictionaryEntry) -> String {
        let s=e.stems.map { clean($0)=="zzz" ? "-" : clean($0) }, pos=e.partOfSpeech
        let major=Int(e.attributes.first ?? "0") ?? 0, variant=Int(e.attributes.dropFirst().first ?? "0") ?? 0
        func x(_ i:Int)->String { s.indices.contains(i) ? s[i] : "" }
        if pos == "V", let irregular=irregularVerb(e, s:s) { return irregular }
        switch pos {
        case "N":
            let gender=e.attributes.dropFirst(2).first ?? ""
            if major >= 6 || major == 9 { return join([x(0),x(1),gender]) }
            if major == 3 { return join([x(0), x(1)=="-" ? "-" : x(1)+"is", gender]) }
            let nom:[Int:String]=[1:x(0)+"a",2:x(0)+(gender=="N" ? "um":"us"),4:x(0)+"us",5:x(0)+"es"]
            let gen:[Int:String]=[1:x(1)+"ae",2:x(1)+"i",4:x(1)+"us",5:x(1)+"ei"]
            return join([nom[major] ?? x(0), gen[major] ?? x(1), gender])
        case "ADJ":
            let degree=e.attributes.dropFirst(2).first ?? "POS"
            if degree == "COMP" { return join([x(0)+"ior",x(0)+"ius"]) }
            if degree == "SUPER" { return join([x(0)+"issimus",x(0)+"issima",x(0)+"issimum"]) }
            if major == 1 { return join([x(0)+"us",x(0)+"a",x(0)+"um"]) }
            if major == 3 { return variant == 1 ? join([x(0),x(1)+"is"]) : join([x(0)+"is",x(0)+"e"]) }
            return join(s)
        case "V":
            let kind=e.attributes.dropFirst(2).first ?? ""
            let passive = ["DEP","SEMIDEP"].contains(kind)
            let first=x(0)+(passive ? (major==2 ? "eor":"or") : (major==2 ? "eo":major==4 ? "io":"o"))
            let infinitive=x(1)+(passive ? (major==3 ? "i":major==4 ? "iri":"ari") : (major==1 ? "are":major==4 ? "ire":"ere"))
            let perfect=x(2)=="-" ? "-" : x(2)+(passive ? "us sum":"i")
            let supine=x(3)=="-" ? "-" : x(3)+"um"
            return join([first,infinitive,perfect,supine])
        case "PRON","PACK": return pronoun(e,s:s,major:major,variant:variant)
        case "ADV","PREP","CONJ","INTERJ": return x(0)
        default:return join(s)
        }
    }
    private static func irregularVerb(_ e:DictionaryEntry,s:[String])->String? {
        let key=s.first ?? ""
        let table:[String:String] = ["s":"sum, esse, fui, futurus","poss":"possum, posse, potui, -","fer":"fero, ferre, tuli, latum","uol":"volo, velle, volui, -","nol":"nolo, nolle, nolui, -","mal":"malo, malle, malui, -","e":"eo, ire, ii/ivi, itum","fi":"fio, fieri, factus sum, -","coep":"coepi, coepisse, coeptum","od":"odi, odisse, osus"]
        if let v=table[key] { return v }
        if e.attributes.dropFirst(2).first == "IMPERS" { return join([key, s.count>1 ? s[1]:"", s.count>2 && s[2] != "-" ? s[2]+"it":"-"]) }
        return nil
    }
    private static func pronoun(_ e:DictionaryEntry,s:[String],major:Int,variant:Int)->String {
        let kind=e.attributes.dropFirst(2).first ?? ""
        if kind=="PERS" { return join(s) }
        if major==1 { return "qui, quae, quod" }
        if major==3 { return variant==2 ? "hic, haec, hoc" : "hic, haec, hoc" }
        if major==4 && variant==2 { return "is, ea, id" }
        if major==5 { return join(s) }
        return join(s)
    }
    private static func clean(_ x:String)->String { x.trimmingCharacters(in:.whitespaces) }
    private static func join(_ xs:[String])->String { xs.filter { !$0.isEmpty }.joined(separator:", ") }
}
