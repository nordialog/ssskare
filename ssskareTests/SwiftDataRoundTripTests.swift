import Foundation
import Testing
import SwiftData
@testable import ssskare

/// Samme round-trip som i SsskareKit, men gjennom ekte SwiftData-lagring:
/// import → lagre i SwiftData → backup → gjenopprett i ny database → tegn-for-tegn-lik.
@MainActor
struct SwiftDataRoundTripTests {

    static let solaSkinner = "Sola skinner\npå taket over gata\n    og katten strekker seg\n        lenger enn dagen\n\ningen sier noe   \n\tbare lyset\nsom legger seg i gresset\n\n§ ikke et skille §\n«sånn» – er det – “bare”…\n"

    @Test("«Sola skinner» overlever SwiftData og backup tegn for tegn")
    func solaSkinner() throws {
        let nå = Date(timeIntervalSince1970: 1_796_400_000)
        let tekster = [Self.solaSkinner, "Cafe\u{301}\r ensom CR\n\n\n  ", "🌅\u{200D}🔥\t«x»"]

        let json = try JSONEncoder().encode(tekster.map { ["tekst": $0, "samling": "Test"] })
        guard case .dikt(let importert, _) = try JSONImport.les(json) else {
            Issue.record("forventet vanlig import"); return
        }

        let container = try Lagring.minneContainer()
        let repo = SwiftDataDiktRepository(context: container.mainContext)
        let ider = try repo.lagre(importert, nå: nå)
        let backupData = try BackupKoder.skriv(try repo.eksporterBackup(nå: nå))

        let nyContainer = try Lagring.minneContainer()
        let ny = SwiftDataDiktRepository(context: nyContainer.mainContext)
        try ny.gjenopprett(try BackupKoder.les(backupData))

        for (id, forventet) in zip(ider, tekster) {
            let d = try #require(try ny.hentDikt(id: id))
            #expect(Tekst.erTegnForTegnLik(d.tekst, forventet))
        }
        #expect(try BackupKoder.skriv(try ny.eksporterBackup(nå: nå)) == backupData)
    }

    @Test("Versjon lagres når Linda redigerer etter en pause")
    func versjoner() throws {
        let container = try Lagring.minneContainer()
        let repo = SwiftDataDiktRepository(context: container.mainContext)
        let t0 = Date(timeIntervalSince1970: 0)
        let id = try repo.opprettDikt(tekst: "sol", kilde: .skrevet, nå: t0)
        try repo.oppdaterTekst(id: id, tekst: "sola", nå: t0.addingTimeInterval(5))
        try repo.oppdaterTekst(id: id, tekst: "sola skinner", nå: t0.addingTimeInterval(86_400))
        #expect(try repo.hentDikt(id: id)?.versjoner.map(\.tekst) == ["sola"])
    }

    @Test("Favoritt, status, tittel og tagger lagres og blir med i backup")
    func organisering() throws {
        let container = try Lagring.minneContainer()
        let repo = SwiftDataDiktRepository(context: container.mainContext)
        let id = try repo.opprettDikt(tekst: "sol", kilde: .skrevet, nå: .now)
        try repo.settFavoritt(id: id, true)
        try repo.settStatus(id: id, .ferdig)
        try repo.settTittel(id: id, " Sola ")
        try repo.settTagger(id: id, ["#hav", "Hav", "natt"])
        #expect(try repo.alleTagger() == ["hav", "natt"])

        let backup = try BackupKoder.les(try BackupKoder.skriv(try repo.eksporterBackup(nå: .now)))
        let nyContainer = try Lagring.minneContainer()
        let ny = SwiftDataDiktRepository(context: nyContainer.mainContext)
        try ny.gjenopprett(backup)
        let d = try #require(try ny.hentDikt(id: id))
        #expect(d.favoritt && d.status == .ferdig && d.tittel == "Sola" && d.tagger == ["hav", "natt"])
    }

    @Test("Samling med rekkefølge, stil og omslag i SwiftData og backup")
    func samlinger() throws {
        let container = try Lagring.minneContainer()
        let repo = SwiftDataDiktRepository(context: container.mainContext)
        let t0 = Date(timeIntervalSince1970: 0)
        let a = try repo.opprettDikt(tekst: "a", kilde: .skrevet, nå: t0)
        let b = try repo.opprettDikt(tekst: "b", kilde: .skrevet, nå: t0)
        let c = try repo.opprettDikt(tekst: "c", kilde: .skrevet, nå: t0)
        let s = try repo.opprettSamling(navn: "Oppvekst & sånt", nå: t0)
        for id in [a, b, c, a] { try repo.leggTil(diktId: id, iSamling: s) }
        try repo.settRekkefølge(samlingId: s, dikt: [c, a, b])
        try repo.fjern(diktId: a, fraSamling: s)
        var data = try #require(try repo.hentSamling(id: s))
        data.omslag = OmslagData(tittel: "Oppvekst", farge: "#B9C0B5")
        try repo.oppdaterSamling(data)
        var stil = Stilvalg.standard
        stil.id = UUID()
        stil.font = "serif"
        try repo.settStil(stil, forSamling: s)
        #expect(try repo.hentSamling(id: s)?.dikt == [c, b])

        let backup = try BackupKoder.les(try BackupKoder.skriv(try repo.eksporterBackup(nå: t0)))
        let nyContainer = try Lagring.minneContainer()
        let ny = SwiftDataDiktRepository(context: nyContainer.mainContext)
        try ny.gjenopprett(backup)
        let tilbake = try #require(try ny.hentSamling(id: s))
        #expect(tilbake.dikt == [c, b])
        #expect(tilbake.omslag?.farge == "#B9C0B5")
        #expect(try ny.stil(forSamling: s)?.font == "serif")

        try ny.slettSamling(id: s)
        #expect(try ny.alleSamlinger().isEmpty)
        #expect(try ny.alleDikt(inkludertSlettede: false).count == 3)
    }

    @Test("Gjenoppretting av versjon i SwiftData tar vare på gjeldende tekst")
    func gjenopprettVersjon() throws {
        let container = try Lagring.minneContainer()
        let repo = SwiftDataDiktRepository(context: container.mainContext)
        let t0 = Date(timeIntervalSince1970: 0)
        let id = try repo.opprettDikt(tekst: "første", kilde: .skrevet, nå: t0)
        try repo.oppdaterTekst(id: id, tekst: "andre", nå: t0.addingTimeInterval(3600))
        let første = try #require(try repo.hentDikt(id: id)?.versjoner.first)
        try repo.gjenopprettVersjon(diktId: id, versjonId: første.id, nå: t0.addingTimeInterval(7200))
        let d = try #require(try repo.hentDikt(id: id))
        #expect(d.tekst == "første")
        #expect(d.versjoner.map(\.tekst) == ["første", "andre"])
    }
}
