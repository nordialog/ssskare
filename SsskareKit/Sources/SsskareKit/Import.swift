import Foundation

/// Et dikt fra import eller innliming, klart for forhåndsvisning.
/// Ingenting lagres før Linda har godkjent forhåndsvisningen.
public struct ImportDikt: Equatable, Sendable, Identifiable {
    public var id = UUID()
    public var tittel: String?
    public var tekst: String
    /// nil = dato ukjent (settes til importtidspunktet ved lagring, med datoUkjent = true)
    public var dato: Date?
    public var tagger: [String]
    /// Navn på samlinger diktet skal i. Finnes de ikke, opprettes de.
    public var samlinger: [String]
    public var kilde: DiktKilde

    public var datoUkjent: Bool { dato == nil }

    public init(tittel: String? = nil, tekst: String, dato: Date? = nil, tagger: [String] = [],
                samlinger: [String] = [], kilde: DiktKilde) {
        self.tittel = tittel; self.tekst = tekst; self.dato = dato; self.tagger = tagger
        self.samlinger = samlinger; self.kilde = kilde
    }
}

/// Noe Linda bør se i forhåndsvisningen, men som ikke stopper importen.
public struct ImportAdvarsel: Equatable, Sendable, CustomStringConvertible {
    public let nummer: Int   // diktets nummer i filen, fra 1
    public let melding: String
    public var description: String { "Dikt \(nummer): \(melding)" }
}

public enum ImportInnhold: Equatable, Sendable {
    /// Vanlig import: dikt som skal forhåndsvises.
    case dikt([ImportDikt], advarsler: [ImportAdvarsel])
    /// En full backup («ssskare-backup») som kan gjenopprettes.
    case backup(Backup)
}

public enum ImportFeil: Error, Equatable, Sendable, CustomStringConvertible {
    case ugyldigJSON(JSONFeil)
    case ingenDikt
    case backup(BackupFeil)

    public var description: String {
        switch self {
        case .ugyldigJSON(let f): f.description
        case .ingenDikt: "Fant ingen dikt. Hvert dikt må ha feltet \"tekst\"."
        case .backup(let f): f.description
        }
    }
}

/// JSON-import etter reglene i planen:
/// - Bare `tekst` er påkrevd; ukjente felter ignoreres.
/// - En ren liste `[ {...} ]` godtas, i tillegg til `{ "dikt": [ ... ] }` og ett enkelt `{ "tekst": ... }`.
/// - `dato` kan være dato eller dato+klokkeslett; mangler den, blir datoen ukjent.
/// - `samling`/`samlinger` (tekst eller liste) opprettes automatisk ved lagring.
/// - `"format": "ssskare-backup"` gir en full backup.
/// - Eneste endring i tekstene: \r\n → \n.
public enum JSONImport {

    public static func les(_ data: Data) throws(ImportFeil) -> ImportInnhold {
        let verdi: JSONVerdi
        do { verdi = try JSONLeser.les(data) } catch { throw .ugyldigJSON(error) }
        return try tolk(verdi, data: data)
    }

    public static func les(_ tekst: String) throws(ImportFeil) -> ImportInnhold {
        try les(Data(tekst.utf8))
    }

    static func tolk(_ verdi: JSONVerdi, data: Data) throws(ImportFeil) -> ImportInnhold {
        if verdi["format"]?.somTekst == Backup.formatNavn {
            do { return .backup(try BackupKoder.les(data)) }
            catch let f as BackupFeil { throw .backup(f) }
            catch { throw .backup(.ugyldig(String(describing: error))) }
        }

        let elementer: [JSONVerdi]
        switch verdi {
        case .liste(let l):
            elementer = l
        case .objekt(let o):
            if o["tekst"] != nil {
                elementer = [verdi]
            } else if case .liste(let l)? = o["dikt"] {
                elementer = l
            } else if let l = o.keys.sorted().lazy.compactMap({ nøkkel -> [JSONVerdi]? in
                if case .liste(let l)? = o[nøkkel], l.contains(where: { $0["tekst"] != nil }) { return l }
                return nil
            }).first {
                elementer = l
            } else {
                throw .ingenDikt
            }
        default:
            throw .ingenDikt
        }

        var dikt: [ImportDikt] = []
        var advarsler: [ImportAdvarsel] = []
        for (indeks, element) in elementer.enumerated() {
            let nr = indeks + 1
            guard case .objekt = element else {
                advarsler.append(.init(nummer: nr, melding: "er ikke et objekt og ble hoppet over"))
                continue
            }
            guard let tekst = element["tekst"]?.somTekst else {
                advarsler.append(.init(nummer: nr, melding: "mangler \"tekst\" og ble hoppet over"))
                continue
            }
            var d = ImportDikt(tekst: Tekst.vedImport(tekst), kilde: .import)
            if let t = element["tittel"]?.somTekst, !t.isEmpty { d.tittel = Tekst.vedImport(t) }
            if let datoTekst = element["dato"]?.somTekst {
                if let tolket = Dato.tolk(datoTekst) {
                    d.dato = tolket.dato
                } else {
                    advarsler.append(.init(nummer: nr, melding: "datoen «\(datoTekst)» ble ikke forstått – satt som ukjent"))
                }
            }
            d.tagger = tekster(element["tagger"])
            d.samlinger = tekster(element["samlinger"]) + tekster(element["samling"])
            dikt.append(d)
        }
        guard !dikt.isEmpty else { throw .ingenDikt }
        return .dikt(dikt, advarsler: advarsler)
    }

    private static func tekster(_ v: JSONVerdi?) -> [String] {
        switch v {
        case .tekst(let s)?:
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            return t.isEmpty ? [] : [t]
        case .liste(let l)?:
            return l.compactMap(\.somTekst)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        default:
            return []
        }
    }
}

/// Hva skjer når Linda trykker «Lim inn».
public enum LimInn {

    public enum Resultat: Equatable, Sendable {
        /// Vanlig tekst, delt på §§§.
        case tekst([ImportDikt])
        /// Gyldig JSON som ble tolket som import.
        case json(ImportInnhold)
        /// Så ut som JSON, men var ugyldig. Appen viser feilen og tilbyr å lime
        /// inn som vanlig tekst i stedet (`somTekst`) – den gjetter aldri.
        case ugyldigJSON(ImportFeil, somTekst: [ImportDikt])
    }

    /// En fil (fra Filer, AirDrop eller Del): JSON eller vanlig tekst, UTF-8.
    /// BOM i starten fjernes; ellers samme regler som innliming.
    public static func tolkFil(_ data: Data) -> Resultat {
        var bytes = Array(data)
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }
        let tekst = String(decoding: bytes, as: UTF8.self)
        let resultat = tolk(tekst)
        if case .tekst(let dikt) = resultat {
            return .tekst(dikt.map { var d = $0; d.kilde = .import; return d })
        }
        return resultat
    }

    public static func tolk(_ innlimt: String) -> Resultat {
        let somTekst = DiktOppdeler.del(innlimt).map { ImportDikt(tekst: $0, kilde: .limtInn) }

        guard let jsonKandidat = jsonKandidat(innlimt) else { return .tekst(somTekst) }
        do {
            return .json(try JSONImport.les(jsonKandidat))
        } catch {
            return .ugyldigJSON(error, somTekst: somTekst)
        }
    }

    /// Ser teksten ut som JSON (starter med { eller [, eventuelt i en
    /// ```json-kodeblokk fra ChatGPT)? Returnerer i så fall JSON-delen.
    static func jsonKandidat(_ tekst: String) -> String? {
        let trimmet = tekst.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmet.hasPrefix("```") {
            var linjer = trimmet.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            linjer.removeFirst() // ```json
            if let siste = linjer.last, siste.trimmingCharacters(in: .whitespaces) == "```" {
                linjer.removeLast()
            }
            let innhold = linjer.joined(separator: "\n")
            let t = innhold.trimmingCharacters(in: .whitespacesAndNewlines)
            return (t.hasPrefix("{") || t.hasPrefix("[")) ? innhold : nil
        }
        return (trimmet.hasPrefix("{") || trimmet.hasPrefix("[")) ? tekst : nil
    }
}

/// Markerer mulige duplikater. De avvises aldri automatisk – små forskjeller
/// kan være med vilje – men forhåndsvisningen spør «behold begge?».
public enum Duplikatsjekk {
    /// Indeksene i `nye` som ligner et eksisterende dikt eller et tidligere dikt i samme import.
    public static func muligeDuplikater(_ nye: [ImportDikt], eksisterende: Set<String>) -> Set<Int> {
        var sett = eksisterende
        var treff: Set<Int> = []
        for (i, d) in nye.enumerated() {
            let n = Tekst.normalisert(d.tekst)
            if sett.contains(n) { treff.insert(i) }
            sett.insert(n)
        }
        return treff
    }
}
