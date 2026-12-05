import Foundation
import SwiftData
import SsskareKit

/// DiktRepository med SwiftData (og CloudKit-synk via containeren).
@MainActor
final class SwiftDataDiktRepository: DiktRepository {

    let context: ModelContext

    init(context: ModelContext) {
        self.context = context
    }

    // MARK: - Lesing

    func alleDikt(inkludertSlettede: Bool) throws -> [DiktData] {
        var hent = FetchDescriptor<Dikt>(sortBy: [SortDescriptor(\.opprettet, order: .reverse)])
        if !inkludertSlettede {
            hent.predicate = #Predicate<Dikt> { !$0.slettet }
        }
        return try context.fetch(hent).map(\.data)
    }

    func hentDikt(id: UUID) throws -> DiktData? {
        try finnDikt(id)?.data
    }

    func normaliserteTekster() throws -> Set<String> {
        let hent = FetchDescriptor<Dikt>(predicate: #Predicate { !$0.slettet })
        return Set(try context.fetch(hent).map(\.normalisert))
    }

    // MARK: - Skriving

    func opprettDikt(tekst: String, kilde: DiktKilde, nå: Date) throws -> UUID {
        let dikt = Dikt(original: tekst, opprettet: nå, kilde: kilde)
        context.insert(dikt)
        try context.save()
        return dikt.id
    }

    func oppdaterTekst(id: UUID, tekst: String, nå: Date) throws {
        guard let dikt = try finnDikt(id), !Tekst.erTegnForTegnLik(dikt.original, tekst) else { return }
        if VersjonsRegel.skalTaVare(påTekst: dikt.original, sistEndret: dikt.endret, nå: nå) {
            let versjon = Versjon(tekst: dikt.original, tidspunkt: dikt.endret)
            context.insert(versjon)
            versjon.dikt = dikt
        }
        dikt.settTekst(tekst)
        dikt.endret = nå
        // Ingen save() per tastetrykk: SwiftData autolagrer hovedkonteksten.
    }

    func gjenopprettVersjon(diktId: UUID, versjonId: UUID, nå: Date) throws {
        guard let dikt = try finnDikt(diktId),
              let versjon = (dikt.versjoner ?? []).first(where: { $0.id == versjonId }),
              !Tekst.erTegnForTegnLik(dikt.original, versjon.tekst) else { return }
        let forrige = Versjon(tekst: dikt.original, tidspunkt: dikt.endret)
        context.insert(forrige)
        forrige.dikt = dikt
        dikt.settTekst(versjon.tekst)
        dikt.endret = nå
        try context.save()
    }

    func settSlettet(id: UUID, _ slettet: Bool, nå: Date) throws {
        guard let dikt = try finnDikt(id) else { return }
        dikt.slettet = slettet
        dikt.slettetDato = slettet ? nå : nil
        try context.save()
    }

    func settFavoritt(id: UUID, _ favoritt: Bool) throws {
        try finnDikt(id)?.favoritt = favoritt
        try context.save()
    }

    func settStatus(id: UUID, _ status: DiktStatus) throws {
        try finnDikt(id)?.status = status
        try context.save()
    }

    func settTittel(id: UUID, _ tittel: String?) throws {
        try finnDikt(id)?.tittel = Tittel.rens(tittel)
        try context.save()
    }

    func settTagger(id: UUID, _ tagger: [String]) throws {
        try finnDikt(id)?.tagger = Tagger.rens(tagger)
        try context.save()
    }

    func alleTagger() throws -> [String] {
        let hent = FetchDescriptor<Dikt>(predicate: #Predicate { !$0.slettet })
        return Tagger.mestBrukte(try context.fetch(hent).map(\.tagger))
    }

    func lagre(_ nye: [ImportDikt], nå: Date) throws -> [UUID] {
        var ider: [UUID] = []
        for ny in nye {
            let dikt = Dikt(original: ny.tekst, opprettet: ny.dato ?? nå, kilde: ny.kilde)
            dikt.tittel = ny.tittel
            dikt.datoUkjent = ny.datoUkjent
            dikt.tagger = Tagger.rens(ny.tagger)
            dikt.endret = nå
            context.insert(dikt)
            for navn in ny.samlinger {
                let samling = try finnEllerLagSamling(navn: navn, nå: nå)
                let neste = ((samling.plasseringer ?? []).map(\.posisjon).max() ?? 0) + 1
                context.insert(Plassering(samling: samling, dikt: dikt, posisjon: neste))
            }
            ider.append(dikt.id)
        }
        try context.save()
        return ider
    }

    // MARK: - Samlinger

    func alleSamlinger() throws -> [SamlingData] {
        try context.fetch(FetchDescriptor<Samling>(sortBy: [SortDescriptor(\.opprettet)])).map(\.data)
    }

    func hentSamling(id: UUID) throws -> SamlingData? {
        try finn(Samling.self, id: id)?.data
    }

    func opprettSamling(navn: String, nå: Date) throws -> UUID {
        let samling = Samling(navn: navn.trimmingCharacters(in: .whitespacesAndNewlines), opprettet: nå)
        context.insert(samling)
        try context.save()
        return samling.id
    }

    func oppdaterSamling(_ data: SamlingData) throws {
        guard let samling = try finn(Samling.self, id: data.id) else { return }
        samling.navn = data.navn
        samling.undertittel = data.undertittel
        samling.beskrivelse = data.beskrivelse
        samling.omslagTittel = data.omslag?.tittel
        samling.omslagFarge = data.omslag?.farge
        try context.save()
    }

    func slettSamling(id: UUID) throws {
        guard let samling = try finn(Samling.self, id: id) else { return }
        context.delete(samling) // plasseringene slettes med (cascade), diktene blir liggende
        try context.save()
    }

    func leggTil(diktId: UUID, iSamling samlingId: UUID) throws {
        guard let samling = try finn(Samling.self, id: samlingId), let dikt = try finnDikt(diktId) else { return }
        let plasseringer = samling.plasseringer ?? []
        guard !plasseringer.contains(where: { $0.dikt?.id == diktId }) else { return }
        let neste = (plasseringer.map(\.posisjon).max() ?? 0) + 1
        context.insert(Plassering(samling: samling, dikt: dikt, posisjon: neste))
        try context.save()
    }

    func fjern(diktId: UUID, fraSamling samlingId: UUID) throws {
        guard let samling = try finn(Samling.self, id: samlingId) else { return }
        for p in samling.plasseringer ?? [] where p.dikt?.id == diktId {
            context.delete(p)
        }
        try context.save()
    }

    func settRekkefølge(samlingId: UUID, dikt ider: [UUID]) throws {
        guard let samling = try finn(Samling.self, id: samlingId) else { return }
        let plasseringer = (samling.plasseringer ?? []).sorted { $0.posisjon < $1.posisjon }
        let gammel = plasseringer.compactMap { $0.dikt?.id }
        let ny = Rekkefølge.ny(gammel: gammel, ønsket: ider)
        for p in plasseringer {
            if let id = p.dikt?.id, let i = ny.firstIndex(of: id) { p.posisjon = Double(i + 1) }
        }
        try context.save()
    }

    func stil(forSamling samlingId: UUID) throws -> StilData? {
        try finn(Samling.self, id: samlingId)?.stil?.data
    }

    func settStil(_ data: StilData, forSamling samlingId: UUID) throws {
        guard let samling = try finn(Samling.self, id: samlingId) else { return }
        let stil = try finn(Stil.self, id: data.id) ?? {
            let ny = Stil(id: data.id, navn: data.navn)
            self.context.insert(ny)
            return ny
        }()
        stil.oppdater(fra: data)
        samling.stil = stil
        try context.save()
    }

    // MARK: - Backup

    func eksporterBackup(nå: Date) throws -> Backup {
        let dikt = try context.fetch(FetchDescriptor<Dikt>()).map(\.data)
        let samlinger = try context.fetch(FetchDescriptor<Samling>()).map(\.data)
        let stiler = try context.fetch(FetchDescriptor<Stil>()).map(\.data)
        return Backup(eksportert: nå, dikt: dikt, samlinger: samlinger, stiler: stiler).sortert()
    }

    func gjenopprett(_ backup: Backup) throws {
        for s in backup.stiler {
            let stil = try finn(Stil.self, id: s.id) ?? { let n = Stil(id: s.id, navn: s.navn); self.context.insert(n); return n }()
            stil.oppdater(fra: s)
        }

        for d in backup.dikt {
            let dikt = try finnDikt(d.id) ?? {
                let n = Dikt(id: d.id, original: d.tekst, opprettet: d.opprettet, kilde: d.kilde)
                self.context.insert(n)
                return n
            }()
            dikt.settTekst(d.tekst)
            dikt.tittel = d.tittel
            dikt.opprettet = d.opprettet
            dikt.endret = d.endret
            dikt.datoUkjent = d.datoUkjent
            dikt.tagger = d.tagger
            dikt.status = d.status
            dikt.kilde = d.kilde
            dikt.slettet = d.slettet
            dikt.slettetDato = d.slettetDato
            dikt.favoritt = d.favoritt
            for gammel in dikt.versjoner ?? [] { context.delete(gammel) }
            for v in d.versjoner {
                let versjon = Versjon(id: v.id, tekst: v.tekst, tidspunkt: v.tidspunkt)
                context.insert(versjon)
                versjon.dikt = dikt
            }
        }

        for s in backup.samlinger {
            let samling = try finn(Samling.self, id: s.id) ?? {
                let n = Samling(id: s.id, navn: s.navn, opprettet: s.opprettet)
                self.context.insert(n)
                return n
            }()
            samling.navn = s.navn
            samling.undertittel = s.undertittel
            samling.beskrivelse = s.beskrivelse
            samling.opprettet = s.opprettet
            samling.omslagTittel = s.omslag?.tittel
            samling.omslagFarge = s.omslag?.farge
            samling.stil = try s.stilId.flatMap { try self.finn(Stil.self, id: $0) }
            for gammel in samling.plasseringer ?? [] { context.delete(gammel) }
            for (indeks, diktId) in s.dikt.enumerated() {
                guard let dikt = try finnDikt(diktId) else { continue }
                context.insert(Plassering(samling: samling, dikt: dikt, posisjon: Double(indeks + 1)))
            }
        }
        try context.save()
    }

    // MARK: - Hjelpere

    private func finnDikt(_ id: UUID) throws -> Dikt? {
        try finn(Dikt.self, id: id)
    }

    private func finn<M: PersistentModel & HarId>(_ type: M.Type, id: UUID) throws -> M? {
        var hent = FetchDescriptor<M>(predicate: M.medId(id))
        hent.fetchLimit = 1
        return try context.fetch(hent).first
    }

    private func finnEllerLagSamling(navn: String, nå: Date) throws -> Samling {
        var hent = FetchDescriptor<Samling>(predicate: #Predicate { $0.navn == navn })
        hent.fetchLimit = 1
        if let finnes = try context.fetch(hent).first { return finnes }
        let ny = Samling(navn: navn, opprettet: nå)
        context.insert(ny)
        return ny
    }
}

// MARK: - Oppslag på id

/// #Predicate kan ikke være generisk over en protokoll, så hver modell lager sitt eget.
protocol HarId {
    static func medId(_ id: UUID) -> Predicate<Self>
}

extension Dikt: HarId {
    static func medId(_ id: UUID) -> Predicate<Dikt> { #Predicate { $0.id == id } }
}

extension Samling: HarId {
    static func medId(_ id: UUID) -> Predicate<Samling> { #Predicate { $0.id == id } }
}

extension Stil: HarId {
    static func medId(_ id: UUID) -> Predicate<Stil> { #Predicate { $0.id == id } }
}

// MARK: - Modell → verdi

extension Dikt {
    var data: DiktData {
        DiktData(id: id, tittel: tittel, tekst: original, opprettet: opprettet, endret: endret,
                 datoUkjent: datoUkjent, tagger: tagger, status: status, kilde: kilde,
                 slettet: slettet, slettetDato: slettetDato, favoritt: favoritt,
                 versjoner: (versjoner ?? [])
                    .sorted { $0.tidspunkt < $1.tidspunkt }
                    .map { VersjonData(id: $0.id, tekst: $0.tekst, tidspunkt: $0.tidspunkt) })
    }
}

extension Samling {
    var data: SamlingData {
        let omslag = (omslagTittel == nil && omslagFarge == nil)
            ? nil : OmslagData(tittel: omslagTittel, farge: omslagFarge)
        return SamlingData(id: id, navn: navn, undertittel: undertittel, beskrivelse: beskrivelse,
                           opprettet: opprettet, stilId: stil?.id, omslag: omslag,
                           dikt: diktIRekkefolge.map(\.id))
    }
}

extension Stil {
    func oppdater(fra s: StilData) {
        navn = s.navn
        font = s.font
        storrelse = s.storrelse
        linjeavstand = s.linjeavstand
        justering = s.justering
        tekstfarge = s.tekstfarge
        bakgrunnsfarge = s.bakgrunnsfarge
        papirformat = s.papirformat
        marger = s.marger
    }

    var data: StilData {
        StilData(id: id, navn: navn, font: font, storrelse: storrelse, linjeavstand: linjeavstand,
                 justering: justering, tekstfarge: tekstfarge, bakgrunnsfarge: bakgrunnsfarge,
                 papirformat: papirformat, marger: marger)
    }
}
