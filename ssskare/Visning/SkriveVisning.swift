import SwiftUI
import UIKit
import SsskareKit

/// Hovedskjermen i 1.0: et blankt ark, klart til å skrive.
/// Det Linda skriver lagres automatisk mens hun skriver – det finnes ingen
/// lagreknapp. Innliming går via forhåndsvisning.
struct SkriveVisning: View {
    let repo: any DiktRepository

    @State private var tekst = ""
    @State private var diktId: UUID?
    @State private var arkNummer = 0          // ny verdi = nytt, blankt skrivefelt
    @State private var visListe = false
    @State private var innlimt: InnlestResultat?
    @State private var visDetaljer = false

    var body: some View {
        NavigationStack {
            DiktTekstFelt(tekst: $tekst)
                .id(arkNummer)
                .ignoresSafeArea(.container, edges: .bottom)
                .background(Color("Papir").ignoresSafeArea())
                .toolbarBackground(Color("Papir"), for: .navigationBar)
                .onChange(of: tekst) { _, ny in autolagre(ny) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Dikt", systemImage: "books.vertical") { visListe = true }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        // Vanlig knapp i stedet for PasteButton: den systemfylte
                        // PasteButton stakk seg for mye ut. iOS spør om lov første
                        // gang; velg «Tillat» under Innstillinger → Apper → ssskare
                        // → «Lim inn fra andre apper» for å slippe spørsmålet.
                        Button("Om diktet", systemImage: "tag") { visDetaljer = true }
                            .disabled(diktId == nil)
                        Button("Lim inn", systemImage: "doc.on.clipboard") { limInn() }
                        Button("Nytt ark", systemImage: "square.and.pencil") { nyttArk() }
                            .disabled(tekst.isEmpty && diktId == nil)
                    }
                }
                .sheet(isPresented: $visListe) {
                    DiktListe(repo: repo) { valgt in
                        visListe = false
                        åpne(valgt)
                    }
                }
                .sheet(isPresented: $visDetaljer, onDismiss: lastPåNytt) {
                    if let diktId { DiktDetaljer(repo: repo, diktId: diktId) }
                }
                .onOpenURL { url in
                    // .json eller .txt sendt hit fra Filer, AirDrop eller Del.
                    if let r = FilImport.les(url) { innlimt = InnlestResultat(resultat: r) }
                }
                .sheet(item: $innlimt) { innlimt in
                    LimInnArk(repo: repo, resultat: innlimt.resultat)
                }
        }
    }

    private func autolagre(_ ny: String) {
        do {
            if let diktId {
                try repo.oppdaterTekst(id: diktId, tekst: ny, nå: .now)
            } else if !ny.isEmpty {
                diktId = try repo.opprettDikt(tekst: ny, kilde: .skrevet, nå: .now)
            }
        } catch {
            // TODO: vis en rolig feilmelding. Teksten står fortsatt på skjermen.
            print("Autolagring feilet: \(error)")
        }
    }

    private func limInn() {
        guard let tekst = UIPasteboard.general.string, !tekst.isEmpty else { return }
        innlimt = InnlestResultat(resultat: LimInn.tolk(tekst))
    }

    /// Etter «Om diktet» (f.eks. gjenopprettet versjon): hent teksten på nytt.
    private func lastPåNytt() {
        guard let diktId, let d = try? repo.hentDikt(id: diktId) else { return }
        if !Tekst.erTegnForTegnLik(d.tekst, tekst) { tekst = d.tekst }
    }

    private func nyttArk() {
        diktId = nil
        tekst = ""
        arkNummer += 1
    }

    private func åpne(_ dikt: DiktData) {
        diktId = dikt.id      // settes først, så onChange oppdaterer riktig dikt
        tekst = dikt.tekst
        arkNummer += 1
    }
}

#Preview {
    SkriveVisning(repo: MinneDiktRepository())
}
