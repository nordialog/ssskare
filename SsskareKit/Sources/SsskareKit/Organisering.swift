import Foundation

/// Regler for tagger.
public enum Tagger {

    /// Renser en liste tagger: fjerner luft rundt og #-tegn foran, slår sammen
    /// mellomrom, fjerner tomme og duplikater (uten hensyn til store/små
    /// bokstaver – første skrivemåte beholdes). Rekkefølgen beholdes.
    public static func rens(_ tagger: [String]) -> [String] {
        var sett: Set<String> = []
        var ut: [String] = []
        for tagg in tagger {
            var t = tagg.trimmingCharacters(in: .whitespacesAndNewlines)
            while t.hasPrefix("#") { t.removeFirst() }
            t = t.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
            guard !t.isEmpty else { continue }
            let nøkkel = nøkkel(t)
            if sett.insert(nøkkel).inserted { ut.append(t) }
        }
        return ut
    }

    /// Sammenligningsnøkkel: små bokstaver, NFC.
    public static func nøkkel(_ tagg: String) -> String {
        tagg.precomposedStringWithCanonicalMapping.lowercased()
    }

    /// Alle tagger, mest brukte først, deretter alfabetisk (norsk).
    public static func mestBrukte(_ lister: [[String]]) -> [String] {
        var antall: [String: Int] = [:]
        var visning: [String: String] = [:]
        for liste in lister {
            for t in rens(liste) {
                let n = nøkkel(t)
                antall[n, default: 0] += 1
                if visning[n] == nil { visning[n] = t }
            }
        }
        let norsk = Locale(identifier: "nb_NO")
        return antall.keys.sorted {
            if antall[$0]! != antall[$1]! { return antall[$0]! > antall[$1]! }
            return $0.compare($1, locale: norsk) == .orderedAscending
        }.map { visning[$0]! }
    }
}

public enum Tittel {
    /// nil eller bare luft → ingen tittel. Ellers trimmet (tittelen er ikke en del av diktet).
    public static func rens(_ tittel: String?) -> String? {
        guard let t = tittel?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }
}

/// Filter og fritekstsøk i listen. Alt skjer lokalt på enheten.
public struct DiktFilter: Equatable, Sendable {
    public var søk: String = ""
    public var bareFavoritter = false
    /// nil = alle tagger
    public var tagg: String?
    /// nil = alle
    public var status: DiktStatus?

    public init(søk: String = "", bareFavoritter: Bool = false, tagg: String? = nil, status: DiktStatus? = nil) {
        self.søk = søk; self.bareFavoritter = bareFavoritter; self.tagg = tagg; self.status = status
    }

    public var erAktivt: Bool {
        bareFavoritter || tagg != nil || status != nil || !Tekst.normalisert(søk).isEmpty
    }

    /// Søket matcher tekst, tittel og tagger. Alle ord i søket må finnes
    /// (i vilkårlig rekkefølge). Store/små bokstaver og ekstra luft spiller ingen rolle.
    public func passer(_ d: DiktData) -> Bool {
        if bareFavoritter && !d.favoritt { return false }
        if let status, d.status != status { return false }
        if let tagg, !d.tagger.contains(where: { Tagger.nøkkel($0) == Tagger.nøkkel(tagg) }) { return false }
        let ord = Tekst.normalisert(søk).split(separator: " ")
        guard !ord.isEmpty else { return true }
        let høystakk = Tekst.normalisert(([d.tittel ?? "", d.tekst] + d.tagger).joined(separator: " "))
        return ord.allSatisfy { høystakk.contains($0) }
    }

    public func bruk(på dikt: [DiktData]) -> [DiktData] {
        dikt.filter(passer)
    }
}
