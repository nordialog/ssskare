import Foundation
import Testing
@testable import SsskareKit

@Suite("Samlinger")
@MainActor
struct SamlingTests {

    @Test func flyttSomOnMove() {
        let l = ["a", "b", "c", "d"]
        #expect(Rekkefølge.flytt(l, fra: [0], til: 3) == ["b", "c", "a", "d"])
        #expect(Rekkefølge.flytt(l, fra: [3], til: 0) == ["d", "a", "b", "c"])
        #expect(Rekkefølge.flytt(l, fra: [1, 2], til: 4) == ["a", "d", "b", "c"])
        #expect(Rekkefølge.flytt(l, fra: [2], til: 2) == l)
    }

    @Test func nyRekkefølgeMisterIngenting() {
        let a = UUID(), b = UUID(), c = UUID(), fremmed = UUID()
        #expect(Rekkefølge.ny(gammel: [a, b, c], ønsket: [c, fremmed, a, c]) == [c, a, b])
    }

    @Test func samlingMedRekkefølgeStilOgOmslagOverleverBackup() throws {
        let repo = MinneDiktRepository()
        let t0 = Date(timeIntervalSince1970: 0)
        let a = try repo.opprettDikt(tekst: "a", kilde: .skrevet, nå: t0)
        let b = try repo.opprettDikt(tekst: "b", kilde: .skrevet, nå: t0)
        let c = try repo.opprettDikt(tekst: "c", kilde: .skrevet, nå: t0)
        let s = try repo.opprettSamling(navn: " Oppvekst & sånt ", nå: t0)
        for id in [a, b, c, a] { try repo.leggTil(diktId: id, iSamling: s) }
        #expect(try repo.hentSamling(id: s)?.dikt == [a, b, c])

        try repo.settRekkefølge(samlingId: s, dikt: [c, a, b])
        try repo.fjern(diktId: a, fraSamling: s)
        var data = try #require(try repo.hentSamling(id: s))
        #expect(data.navn == "Oppvekst & sånt")
        data.undertittel = "dikt fra før"
        data.omslag = OmslagData(tittel: "Oppvekst", farge: "#B9C0B5")
        try repo.oppdaterSamling(data)
        var stil = Stilvalg.standard
        stil.id = UUID()
        stil.font = "serif"
        stil.bakgrunnsfarge = "#1C1C1A"
        try repo.settStil(stil, forSamling: s)

        let backup = try BackupKoder.les(try BackupKoder.skriv(try repo.eksporterBackup(nå: t0)))
        let ny = MinneDiktRepository()
        try ny.gjenopprett(backup)
        let tilbake = try #require(try ny.hentSamling(id: s))
        #expect(tilbake.dikt == [c, b])
        #expect(tilbake.undertittel == "dikt fra før")
        #expect(tilbake.omslag?.farge == "#B9C0B5")
        #expect(try ny.stil(forSamling: s)?.font == "serif")

        try ny.slettSamling(id: s)
        #expect(try ny.alleSamlinger().isEmpty)
        #expect(try ny.alleDikt(inkludertSlettede: false).count == 3)
    }

    @Test func tekstfargeFølgerPapiret() {
        #expect(Stilvalg.tekstfarge(påPapir: "#1C1C1A") == "#ECEAE4")
        #expect(Stilvalg.tekstfarge(påPapir: "#F6F5F1") == "#2B2B29")
        #expect(Stilvalg.rgb("nei") == nil)
    }
}

@Suite("Bildeformater")
struct BildeformatTests {
    @Test func forholdForBildeformater() {
        #expect(Stilvalg.forhold("4:5") * 1080 == 1350)
        #expect(Stilvalg.forhold("kvadrat") * 1080 == 1080)
        #expect(Stilvalg.forhold("9:16") * 1080 == 1920)
    }
}
