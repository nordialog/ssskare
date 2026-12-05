import Foundation
import Testing
@testable import SsskareKit

@Suite("Tagger, favoritt, status og søk")
@MainActor
struct OrganiseringTests {

    @Test func taggerRenses() {
        #expect(Tagger.rens(["  Hav ", "#natt", "hav", "", "  ", "lang   tagg", "NATT"]) == ["Hav", "natt", "lang tagg"])
    }

    @Test func mestBrukteFørst() {
        #expect(Tagger.mestBrukte([["hav", "natt"], ["Hav"], ["ære"], ["eple"]]) == ["hav", "eple", "natt", "ære"])
    }

    @Test func tittelRenses() {
        #expect(Tittel.rens("  ") == nil)
        #expect(Tittel.rens(nil) == nil)
        #expect(Tittel.rens(" Sola skinner\n") == "Sola skinner")
    }

    @Test func filterOgSøk() {
        let a = DiktData(tittel: "Sola", tekst: "Sola skinner\npå taket", opprettet: .now,
                         tagger: ["sommer"], status: .ferdig, favoritt: true)
        let b = DiktData(tekst: "Havet er grått\n  i natt", opprettet: .now, tagger: ["Hav", "natt"])
        let alle = [a, b]
        #expect(DiktFilter().bruk(på: alle).count == 2)
        #expect(!DiktFilter().erAktivt)
        #expect(DiktFilter(bareFavoritter: true).bruk(på: alle) == [a])
        #expect(DiktFilter(tagg: "hav").bruk(på: alle) == [b])
        #expect(DiktFilter(status: .utkast).bruk(på: alle) == [b])
        #expect(DiktFilter(søk: "  TAKET   sola ").bruk(på: alle) == [a])
        #expect(DiktFilter(søk: "natt grått").bruk(på: alle) == [b])
        #expect(DiktFilter(søk: "sommer").bruk(på: alle) == [a])   // tagger søkes også
        #expect(DiktFilter(søk: "ingenting").bruk(på: alle).isEmpty)
    }

    @Test func repositoryOrganisering() throws {
        let repo = MinneDiktRepository()
        let id = try repo.opprettDikt(tekst: "x", kilde: .skrevet, nå: .now)
        try repo.settFavoritt(id: id, true)
        try repo.settStatus(id: id, .ferdig)
        try repo.settTittel(id: id, "  Tittel ")
        try repo.settTagger(id: id, ["#hav", "Hav", "natt"])
        let d = try #require(try repo.hentDikt(id: id))
        #expect(d.favoritt && d.status == .ferdig && d.tittel == "Tittel" && d.tagger == ["hav", "natt"])
        #expect(try repo.alleTagger() == ["hav", "natt"])
        try repo.settSlettet(id: id, true, nå: .now)
        #expect(try repo.alleTagger().isEmpty)
    }

    @Test func favorittOgTaggerOverleverBackup() throws {
        let repo = MinneDiktRepository()
        let id = try repo.opprettDikt(tekst: "x", kilde: .skrevet, nå: Date(timeIntervalSince1970: 0))
        try repo.settFavoritt(id: id, true)
        try repo.settTagger(id: id, ["hav"])
        try repo.settStatus(id: id, .ferdig)
        let backup = try BackupKoder.les(try BackupKoder.skriv(try repo.eksporterBackup(nå: .now)))
        let d = try #require(backup.dikt.first)
        #expect(d.favoritt && d.tagger == ["hav"] && d.status == .ferdig)
    }

    @Test func eldreBackupUtenNyeFelterKanLeses() throws {
        let json = #"""
        {"format": "ssskare-backup", "formatversjon": 1, "eksportert": "2026-12-05T12:00:00.000Z",
         "dikt": [{"id": "6F9619FF-8B86-D011-B42D-00C04FC964FF", "tekst": "gammel", "opprettet": "2026-01-01T00:00:00.000Z"}],
         "samlinger": [], "stiler": []}
        """#
        let b = try BackupKoder.les(Data(json.utf8))
        #expect(b.dikt[0].favoritt == false)
        #expect(b.dikt[0].tagger == [])
        #expect(b.dikt[0].endret == b.dikt[0].opprettet)
    }
}

@Suite("Versjonshistorikk")
@MainActor
struct VersjonshistorikkTests {
    @Test func gjenopprettingTarVarePåGjeldendeTekst() throws {
        let repo = MinneDiktRepository()
        let t0 = Date(timeIntervalSince1970: 0)
        let id = try repo.opprettDikt(tekst: "første", kilde: .skrevet, nå: t0)
        try repo.oppdaterTekst(id: id, tekst: "andre", nå: t0.addingTimeInterval(3600))
        let første = try #require(try repo.hentDikt(id: id)?.versjoner.first)
        #expect(første.tekst == "første")

        try repo.gjenopprettVersjon(diktId: id, versjonId: første.id, nå: t0.addingTimeInterval(7200))
        let d = try #require(try repo.hentDikt(id: id))
        #expect(d.tekst == "første")
        #expect(d.versjoner.map(\.tekst) == ["første", "andre"])   // ingenting gikk tapt

        // Å gjenopprette samme tekst igjen gir ingen ny versjon.
        try repo.gjenopprettVersjon(diktId: id, versjonId: første.id, nå: t0.addingTimeInterval(9000))
        #expect(try repo.hentDikt(id: id)?.versjoner.count == 2)
    }
}
