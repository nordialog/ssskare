import Foundation
import Testing
@testable import SsskareKit

/// Round-trip: import → lagre → eksport → tegn-for-tegn-lik.
///
/// Legg gjerne ekte dikt fra Linda (med innrykk og flere strofer) som .txt-filer
/// i `Fixtures/` – alle filene der testes automatisk. `.gitattributes` sørger for
/// at git aldri endrer linjeskift i dem.
@MainActor
@Suite("Round-trip")
struct RoundTripTests {

    static let fast = Date(timeIntervalSince1970: 1_796_400_000) // fast tidspunkt gir stabil backup

    /// «Sola skinner» pluss vanskelige tilfeller skrevet med escape-koder,
    /// så ingen editor kan «rydde» i dem.
    static var dikt: [(navn: String, tekst: String)] {
        var liste: [(String, String)] = []
        let mappe = Bundle.module.url(forResource: "Fixtures", withExtension: nil)!
        let filer = (try? FileManager.default.contentsOfDirectory(at: mappe, includingPropertiesForKeys: nil)) ?? []
        for fil in filer.filter({ $0.pathExtension == "txt" }).sorted(by: { $0.path < $1.path }) {
            let data = try! Data(contentsOf: fil)
            liste.append((fil.lastPathComponent, String(decoding: data, as: UTF8.self)))
        }
        liste.append(("mellomrom og tomme linjer",
                      "  innrykk først\n\n\n   tre tomme over\nslutt med mellomrom   \n\n"))
        liste.append(("NFD og NFC", "Cafe\u{301} og Café er ikke samme tegn\n"))
        liste.append(("emoji og symboler", "🌅 sol\u{200D}🔥\t«x»\u{00A0}– “y” … ’z’ \\ / \" §§ \n"))
        liste.append(("ensom CR beholdes", "før\rmidt\n"))
        liste.append(("ingen linjeskift på slutten", "bare én linje"))
        return liste
    }

    @Test("«Sola skinner»-fila finnes")
    func solaSkinnerFinnes() {
        #expect(Self.dikt.contains { $0.navn == "sola-skinner.txt" })
    }

    @Test("JSON-import → lagre → backup → gjenopprett gir tegn-for-tegn-lik tekst")
    func jsonRoundTrip() throws {
        for (navn, tekst) in Self.dikt {
            // 1. Lag en import-fil slik ChatGPT ville gjort (ren liste).
            let importJSON = try JSONEncoder().encode([["tittel": navn, "tekst": tekst, "dato": "2025-06-01"]])

            // 2. Importer og lagre.
            guard case .dikt(let importert, let advarsler) = try JSONImport.les(importJSON) else {
                Issue.record("forventet vanlig import"); continue
            }
            #expect(advarsler.isEmpty)
            let repo = MinneDiktRepository()
            let id = try #require(try repo.lagre(importert, nå: Self.fast).first)
            #expect(Tekst.erTegnForTegnLik(try #require(try repo.hentDikt(id: id)).tekst, tekst), "\(navn): lagret")

            // 3. Eksporter backup og les den inn igjen via samme importvei.
            let backupData = try BackupKoder.skriv(try repo.eksporterBackup(nå: Self.fast))
            guard case .backup(let backup) = try JSONImport.les(backupData) else {
                Issue.record("forventet backup"); continue
            }
            let ny = MinneDiktRepository()
            try ny.gjenopprett(backup)
            let tilbake = try #require(try ny.hentDikt(id: id))
            #expect(Tekst.erTegnForTegnLik(tilbake.tekst, tekst), "\(navn): etter backup")
            #expect(tilbake.tittel == navn)

            // 4. Ny eksport er byte-for-byte lik den første.
            let igjen = try BackupKoder.skriv(try ny.eksporterBackup(nå: Self.fast))
            #expect(igjen == backupData, "\(navn): backup er ikke stabil")
        }
    }

    @Test("Eneste endring ved import er \\r\\n → \\n")
    func windowsLinjeskift() throws {
        for (navn, tekst) in Self.dikt {
            let medCRLF = tekst.replacingOccurrences(of: "\n", with: "\r\n")
            let json = try JSONEncoder().encode([["tekst": medCRLF]])
            guard case .dikt(let importert, _) = try JSONImport.les(json) else { Issue.record(); continue }
            #expect(Tekst.erTegnForTegnLik(importert[0].tekst, tekst), "\(navn)")
        }
    }

    @Test("Lim inn med §§§ → lagre → backup gir de samme diktene tilbake")
    func limInnRoundTrip() throws {
        let tekster = Self.dikt.map(\.tekst).filter { !$0.hasPrefix("  ") && !$0.hasSuffix("\n\n") }
        let innlimt = tekster.map { $0.hasSuffix("\n") ? String($0.dropLast()) : $0 }
        guard case .tekst(let dikt) = LimInn.tolk(innlimt.joined(separator: "\n§§§\n")) else {
            Issue.record("forventet tekst"); return
        }
        #expect(dikt.count == innlimt.count)
        let repo = MinneDiktRepository()
        let ider = try repo.lagre(dikt, nå: Self.fast)
        let backup = try BackupKoder.les(try BackupKoder.skriv(try repo.eksporterBackup(nå: Self.fast)))
        for (id, forventet) in zip(ider, innlimt) {
            let d = try #require(backup.dikt.first { $0.id == id })
            #expect(Tekst.erTegnForTegnLik(d.tekst, forventet))
            #expect(d.kilde == .limtInn)
        }
    }

    @Test("Backup tar med versjoner, samlinger i rekkefølge og stiler")
    func fullBackup() throws {
        let repo = MinneDiktRepository()
        let t0 = Self.fast
        let a = try repo.opprettDikt(tekst: "første utkast", kilde: .skrevet, nå: t0)
        try repo.oppdaterTekst(id: a, tekst: "andre utkast", nå: t0.addingTimeInterval(3600))
        _ = try repo.lagre([ImportDikt(tekst: "b", samlinger: ["Oppvekst & sånt"], kilde: .import),
                        ImportDikt(tekst: "c", samlinger: ["Oppvekst & sånt"], kilde: .import)], nå: t0)
        var backup = try repo.eksporterBackup(nå: t0)
        backup.stiler = [StilData(navn: "Rolig", font: "New York", storrelse: 18, papirformat: "A5")]
        backup.samlinger[0].stilId = backup.stiler[0].id

        let lest = try BackupKoder.les(try BackupKoder.skriv(backup))
        #expect(lest == backup.sortert().medMillisekunder())
        let samling = try #require(lest.samlinger.first)
        #expect(samling.navn == "Oppvekst & sånt")
        #expect(samling.dikt.count == 2)
        #expect(lest.dikt.first { $0.id == a }?.versjoner.map(\.tekst) == ["første utkast"])
    }
}

extension Backup {
    /// Backupen lagrer tid med millisekunder; rund av for sammenligning.
    func medMillisekunder() -> Backup {
        func r(_ d: Date) -> Date { Dato.tolk(Dato.iso(d))!.dato }
        var b = self
        b.eksportert = r(eksportert)
        b.dikt = dikt.map { d in
            var d = d
            d.opprettet = r(d.opprettet); d.endret = r(d.endret); d.slettetDato = d.slettetDato.map(r)
            d.versjoner = d.versjoner.map { var v = $0; v.tidspunkt = r(v.tidspunkt); return v }
            return d
        }
        b.samlinger = samlinger.map { var s = $0; s.opprettet = r(s.opprettet); return s }
        return b
    }
}
