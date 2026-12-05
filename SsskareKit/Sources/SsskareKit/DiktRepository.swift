import Foundation

/// Repository-laget. Resten av appen snakker bare med denne protokollen og vet
/// ikke hvor dataene ligger (SwiftData/iCloud i v1, kanskje noe mer senere).
///
/// Implementasjoner:
/// - `SwiftDataDiktRepository` i appen (SwiftData + CloudKit)
/// - `MinneDiktRepository` her i pakken (til tester og SwiftUI-previews)
@MainActor
public protocol DiktRepository: AnyObject {
    /// Alle dikt, nyeste først.
    func alleDikt(inkludertSlettede: Bool) throws -> [DiktData]
    func hentDikt(id: UUID) throws -> DiktData?

    /// Lagrer et nytt dikt Linda har skrevet selv (autolagring).
    @discardableResult
    func opprettDikt(tekst: String, kilde: DiktKilde, nå: Date) throws -> UUID

    /// Endrer teksten. Tar vare på forrige tekst som versjon etter `VersjonsRegel`.
    func oppdaterTekst(id: UUID, tekst: String, nå: Date) throws

    /// Papirkurv (myk sletting) og angring.
    func settSlettet(id: UUID, _ slettet: Bool, nå: Date) throws

    // Organisering – aldri en del av skrivingen, alltid ett steg inn.
    func settFavoritt(id: UUID, _ favoritt: Bool) throws
    func settStatus(id: UUID, _ status: DiktStatus) throws
    /// Tom tekst fjerner tittelen.
    func settTittel(id: UUID, _ tittel: String?) throws
    /// Erstatter taggene (renses med `Tagger.rens`).
    func settTagger(id: UUID, _ tagger: [String]) throws
    /// Alle tagger i bruk (ikke i papirkurven), mest brukte først.
    func alleTagger() throws -> [String]

    /// Lagrer godkjente dikt fra innliming eller import. Samlinger opprettes ved behov.
    @discardableResult
    func lagre(_ dikt: [ImportDikt], nå: Date) throws -> [UUID]

    /// Full backup («Eksporter alt»).
    func eksporterBackup(nå: Date) throws -> Backup

    /// Gjenoppretter en backup. Elementer med samme id erstattes, resten legges til.
    func gjenopprett(_ backup: Backup) throws

    /// Normaliserte tekster for alle dikt (til duplikatsjekk).
    func normaliserteTekster() throws -> Set<String>
}

/// Når skal forrige tekst tas vare på som en versjon?
///
/// Versjoner «slås sammen innenfor samme skriveøkt»: så lenge Linda skriver
/// sammenhengende lagres ingen versjoner. Kommer hun tilbake til diktet etter en
/// pause (standard 10 minutter), tas teksten slik den var vare på før hun endrer den.
public enum VersjonsRegel {
    public static let skriveøkt: TimeInterval = 10 * 60

    public static func skalTaVare(påTekst gammel: String, sistEndret: Date, nå: Date,
                                  vindu: TimeInterval = skriveøkt) -> Bool {
        !gammel.isEmpty && nå.timeIntervalSince(sistEndret) >= vindu
    }
}

/// Enkel implementasjon i minnet, til tester og previews.
@MainActor
public final class MinneDiktRepository: DiktRepository {
    public private(set) var dikt: [UUID: DiktData] = [:]
    public private(set) var samlinger: [UUID: SamlingData] = [:]
    public private(set) var stiler: [UUID: StilData] = [:]

    public init() {}

    public func alleDikt(inkludertSlettede: Bool) throws -> [DiktData] {
        dikt.values
            .filter { inkludertSlettede || !$0.slettet }
            .sorted { $0.opprettet > $1.opprettet }
    }

    public func hentDikt(id: UUID) throws -> DiktData? { dikt[id] }

    public func opprettDikt(tekst: String, kilde: DiktKilde, nå: Date) throws -> UUID {
        let d = DiktData(tekst: tekst, opprettet: nå, kilde: kilde)
        dikt[d.id] = d
        return d.id
    }

    public func oppdaterTekst(id: UUID, tekst: String, nå: Date) throws {
        guard var d = dikt[id], !Tekst.erTegnForTegnLik(d.tekst, tekst) else { return }
        if VersjonsRegel.skalTaVare(påTekst: d.tekst, sistEndret: d.endret, nå: nå) {
            d.versjoner.append(VersjonData(tekst: d.tekst, tidspunkt: d.endret))
        }
        d.tekst = tekst
        d.endret = nå
        dikt[id] = d
    }

    public func settSlettet(id: UUID, _ slettet: Bool, nå: Date) throws {
        dikt[id]?.slettet = slettet
        dikt[id]?.slettetDato = slettet ? nå : nil
    }

    public func settFavoritt(id: UUID, _ favoritt: Bool) throws { dikt[id]?.favoritt = favoritt }

    public func settStatus(id: UUID, _ status: DiktStatus) throws { dikt[id]?.status = status }

    public func settTittel(id: UUID, _ tittel: String?) throws { dikt[id]?.tittel = Tittel.rens(tittel) }

    public func settTagger(id: UUID, _ tagger: [String]) throws { dikt[id]?.tagger = Tagger.rens(tagger) }

    public func alleTagger() throws -> [String] {
        Tagger.mestBrukte(dikt.values.filter { !$0.slettet }.map(\.tagger))
    }

    public func lagre(_ nye: [ImportDikt], nå: Date) throws -> [UUID] {
        var ider: [UUID] = []
        for ny in nye {
            let d = DiktData(tittel: ny.tittel, tekst: ny.tekst, opprettet: ny.dato ?? nå, endret: nå,
                             datoUkjent: ny.datoUkjent, tagger: Tagger.rens(ny.tagger), kilde: ny.kilde)
            dikt[d.id] = d
            ider.append(d.id)
            for navn in ny.samlinger {
                var s = samlinger.values.first { $0.navn == navn } ?? SamlingData(navn: navn, opprettet: nå)
                s.dikt.append(d.id)
                samlinger[s.id] = s
            }
        }
        return ider
    }

    public func eksporterBackup(nå: Date) throws -> Backup {
        Backup(eksportert: nå, dikt: Array(dikt.values), samlinger: Array(samlinger.values),
               stiler: Array(stiler.values)).sortert()
    }

    public func gjenopprett(_ backup: Backup) throws {
        for s in backup.stiler { stiler[s.id] = s }
        for d in backup.dikt { dikt[d.id] = d }
        for s in backup.samlinger { samlinger[s.id] = s }
    }

    public func normaliserteTekster() throws -> Set<String> {
        Set(dikt.values.filter { !$0.slettet }.map { Tekst.normalisert($0.tekst) })
    }
}
