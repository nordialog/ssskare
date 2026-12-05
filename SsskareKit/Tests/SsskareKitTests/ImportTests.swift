import Foundation
import Testing
@testable import SsskareKit

@Suite("Tekst")
struct TekstTests {
    @Test func bareCRLFEndres() {
        #expect(Tekst.erTegnForTegnLik(Tekst.vedImport("a\r\nb"), "a\nb"))
        #expect(Tekst.erTegnForTegnLik(Tekst.vedImport("a\rb"), "a\rb"))
        #expect(Tekst.erTegnForTegnLik(Tekst.vedImport("a\r\r\nb\r"), "a\r\nb\r"))
        #expect(Tekst.erTegnForTegnLik(Tekst.vedImport("  x  \n\n\t"), "  x  \n\n\t"))
    }

    @Test func normalisert() {
        #expect(Tekst.normalisert("  Sola\n\n   SKINNER  \t") == "sola skinner")
        #expect(Tekst.normalisert("Cafe\u{301}").unicodeScalars.count == 4) // NFC
    }

    @Test func tegnForTegnSerForskjellPåNFCogNFD() {
        #expect("é" == "e\u{301}")                         // Swift sier like …
        #expect(!Tekst.erTegnForTegnLik("é", "e\u{301}"))  // … men tegnene er ulike
    }
}

@Suite("Oppdeling på §§§")
struct OppdelingTests {
    @Test func utenSkilleErHeleTekstenUrørt() {
        #expect(DiktOppdeler.del("\n  ett dikt  \n\n") == ["\n  ett dikt  \n\n"])
        #expect(DiktOppdeler.del(" \n\t\n") == [])
    }

    @Test func delerOgFjernerBareLuftRundtSkillet() {
        let tekst = "første\n  innrykk\n\nstrofe to\n\n§§§\n\n  andre\n §§§ \n\n§§§\ntredje"
        #expect(DiktOppdeler.del(tekst) == ["første\n  innrykk\n\nstrofe to", "  andre", "tredje"])
    }

    @Test func paragraftegnInniLinjeErIkkeSkille() {
        #expect(DiktOppdeler.del("a §§§ b\n§§§§\nc").count == 1)
    }

    @Test func windowsLinjeskift() {
        #expect(DiktOppdeler.del("a\r\n§§§\r\nb") == ["a", "b"])
    }
}

@Suite("JSON-import")
struct JSONImportTests {

    func dikt(_ json: String) throws -> [ImportDikt] {
        guard case .dikt(let d, _) = try JSONImport.les(json) else { throw ImportFeil.ingenDikt }
        return d
    }

    @Test func renListe() throws {
        let d = try dikt(#"[{"tekst": "a\nb"}, {"tittel": "T", "tekst": "c", "ukjent": [1, {"x": null}]}]"#)
        #expect(d.map(\.tekst) == ["a\nb", "c"])
        #expect(d[1].tittel == "T")
        #expect(d.allSatisfy { $0.kilde == .import })
    }

    @Test func innpakketOgEnkeltObjekt() throws {
        #expect(try dikt(#"{"dikt": [{"tekst": "a"}]}"#).count == 1)
        #expect(try dikt(#"{"poems": [{"tekst": "a"}, {"tekst": "b"}]}"#).count == 2)
        #expect(try dikt(#"{"tekst": "alene"}"#).map(\.tekst) == ["alene"])
    }

    @Test func manglerTekstGirAdvarsel() throws {
        guard case .dikt(let d, let adv) = try JSONImport.les(#"[{"tittel": "x"}, {"tekst": "ok"}]"#) else {
            Issue.record(); return
        }
        #expect(d.count == 1)
        #expect(adv.map(\.nummer) == [1])
        #expect(throws: ImportFeil.ingenDikt) { try JSONImport.les(#"[{"tittel": "x"}]"#) }
    }

    @Test func datoer() throws {
        let d = try dikt(#"""
        [{"tekst": "a", "dato": "2024-05-17"},
         {"tekst": "b", "dato": "2024-05-17T08:30:00Z"},
         {"tekst": "c", "dato": "2024-05-17 08:30"},
         {"tekst": "d"},
         {"tekst": "e", "dato": "i fjor"},
         {"tekst": "f", "dato": "2024-02-31"}]
        """#)
        #expect(d[0].dato != nil && !d[0].datoUkjent)
        #expect(d[1].dato == Date(timeIntervalSince1970: 1_715_934_600))
        #expect(d[2].dato != nil)
        #expect(d[3].datoUkjent)
        #expect(d[4].datoUkjent)
        #expect(d[5].datoUkjent)
    }

    @Test func taggerOgSamlinger() throws {
        let d = try dikt(#"[{"tekst": "a", "tagger": ["hav", " natt "], "samling": "Oppvekst & sånt"}]"#)
        #expect(d[0].tagger == ["hav", "natt"])
        #expect(d[0].samlinger == ["Oppvekst & sånt"])
    }

    @Test func unicodeEscapes() throws {
        let d = try dikt(#"[{"tekst": "æøå 🌅 \"sitat\" \/ \t"}]"#)
        #expect(d[0].tekst == "æøå 🌅 \"sitat\" / \t")
    }

    @Test func råLinjeskiftInniTekstGodtas() throws {
        #expect(try dikt("[{\"tekst\": \"linje 1\n  linje 2\"}]")[0].tekst == "linje 1\n  linje 2")
    }

    @Test func feilmeldingHarLinjenummer() {
        do {
            _ = try JSONImport.les("[\n  {\"tekst\": \"a\"}\n  {\"tekst\": \"b\"}\n]")
            Issue.record("skulle feilet")
        } catch {
            guard case .ugyldigJSON(let f) = error else { Issue.record("\(error)"); return }
            #expect(f.linje == 3)
            #expect(f.kolonne == 3)
        }
    }

    @Test func typografiskeAnførselstegnForklares() {
        do {
            _ = try JSONImport.les("[{“tekst”: “a”}]")
            Issue.record("skulle feilet")
        } catch {
            guard case .ugyldigJSON(let f) = error else { Issue.record(); return }
            #expect(f.melding.contains("Typografisk"))
            #expect(f.linje == 1 && f.kolonne == 3)
        }
    }

    @Test func backupGjenkjennes() throws {
        let data = try BackupKoder.skriv(Backup(eksportert: .now, dikt: [DiktData(tekst: "x", opprettet: .now)]))
        guard case .backup(let b) = try JSONImport.les(data) else { Issue.record(); return }
        #expect(b.dikt.map(\.tekst) == ["x"])
    }

    @Test func nyereBackupformatAvvises() {
        let json = #"{"format": "ssskare-backup", "formatversjon": 99, "eksportert": "2026-01-01T00:00:00.000Z", "dikt": [], "samlinger": [], "stiler": []}"#
        #expect(throws: ImportFeil.backup(.nyereFormat(99))) { try JSONImport.les(json) }
    }
}

@Suite("Lim inn")
struct LimInnTests {
    @Test func vanligTekst() {
        guard case .tekst(let d) = LimInn.tolk("Sola skinner\n\n  på taket") else { Issue.record(); return }
        #expect(d.map(\.tekst) == ["Sola skinner\n\n  på taket"])
        #expect(d[0].kilde == .limtInn)
    }

    @Test func jsonFraChatGPTMedKodeblokk() {
        let innlimt = "```json\n[\n  {\"tekst\": \"a\\nb\"}\n]\n```"
        guard case .json(.dikt(let d, _)) = LimInn.tolk(innlimt) else { Issue.record(); return }
        #expect(d.map(\.tekst) == ["a\nb"])
    }

    @Test func ugyldigJSONTilbyrTekst() {
        guard case .ugyldigJSON(_, let somTekst) = LimInn.tolk("[uten tittel]\nsola skinner") else {
            Issue.record(); return
        }
        #expect(somTekst.map(\.tekst) == ["[uten tittel]\nsola skinner"])
    }
}

@Suite("Duplikater og versjoner")
@MainActor
struct DuplikatOgVersjonTests {
    @Test func duplikaterMarkeresMenAvvisesIkke() {
        let nye = [ImportDikt(tekst: "Sola  skinner\n", kilde: .import),
                   ImportDikt(tekst: "noe nytt", kilde: .import),
                   ImportDikt(tekst: "noe  NYTT", kilde: .import)]
        #expect(Duplikatsjekk.muligeDuplikater(nye, eksisterende: ["sola skinner"]) == [0, 2])
    }

    @Test func versjonerSlåsSammenISammeSkriveøkt() throws {
        let repo = MinneDiktRepository()
        let t0 = Date(timeIntervalSince1970: 0)
        let id = try repo.opprettDikt(tekst: "s", kilde: .skrevet, nå: t0)
        try repo.oppdaterTekst(id: id, tekst: "so", nå: t0.addingTimeInterval(2))
        try repo.oppdaterTekst(id: id, tekst: "sol", nå: t0.addingTimeInterval(4))
        #expect(try repo.hentDikt(id: id)?.versjoner.isEmpty == true)

        // Neste dag: forrige tekst tas vare på før endringen.
        try repo.oppdaterTekst(id: id, tekst: "sola", nå: t0.addingTimeInterval(86_400))
        let d = try #require(try repo.hentDikt(id: id))
        #expect(d.tekst == "sola")
        #expect(d.versjoner.map(\.tekst) == ["sol"])
    }

    @Test func papirkurv() throws {
        let repo = MinneDiktRepository()
        let id = try repo.opprettDikt(tekst: "x", kilde: .skrevet, nå: .now)
        try repo.settSlettet(id: id, true, nå: .now)
        #expect(try repo.alleDikt(inkludertSlettede: false).isEmpty)
        #expect(try repo.alleDikt(inkludertSlettede: true).count == 1)
    }
}

@Suite("Import fra fil")
@MainActor
struct FilImportTests {
    @Test func jsonFilMedBOM() {
        let data = Data([0xEF, 0xBB, 0xBF]) + Data(#"[{"tekst": "a\r\nb"}]"#.utf8)
        guard case .json(.dikt(let d, _)) = LimInn.tolkFil(data) else { Issue.record(); return }
        #expect(d.map(\.tekst) == ["a\nb"])
    }

    @Test func tekstfilBlirImport() {
        guard case .tekst(let d) = LimInn.tolkFil(Data("en\n§§§\nto".utf8)) else { Issue.record(); return }
        #expect(d.map(\.tekst) == ["en", "to"])
        #expect(d.allSatisfy { $0.kilde == .import })
    }

    @Test func backupFilRoundTrip() throws {
        let repo = MinneDiktRepository()
        _ = try repo.opprettDikt(tekst: "Sola skinner\n  på taket\n", kilde: .skrevet, nå: .now)
        let data = try BackupKoder.skriv(try repo.eksporterBackup(nå: .now))
        guard case .json(.backup(let b)) = LimInn.tolkFil(data) else { Issue.record(); return }
        #expect(b.dikt.first?.tekst == "Sola skinner\n  på taket\n")
    }

    @Test func filnavn() {
        let dato = Date(timeIntervalSince1970: 1_796_400_000) // 2026-12-04 UTC
        #expect(BackupKoder.filnavn(dato, tidssone: TimeZone(identifier: "UTC")!) == "ssskare-backup-2026-12-04.json")
    }
}
