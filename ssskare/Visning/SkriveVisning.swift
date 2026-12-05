import SwiftUI
import SsskareKit

/// Hovedskjermen i 1.0: et blankt ark, klart til å skrive.
/// Det Linda skriver lagres automatisk. Innliming går via forhåndsvisning.
struct SkriveVisning: View {
    let repo: any DiktRepository

    @State private var tekst = ""
    @State private var diktId: UUID?
    @State private var arkNummer = 0          // ny verdi = nytt, blankt skrivefelt
    @State private var visListe = false
    @State private var innlimt: Innlimt?

    var body: some View {
        NavigationStack {
            DiktTekstFelt(tekst: $tekst)
                .id(arkNummer)
                .ignoresSafeArea(.container, edges: .bottom)
                .onChange(of: tekst) { _, ny in autolagre(ny) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Dikt", systemImage: "books.vertical") { visListe = true }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        PasteButton(payloadType: String.self) { verdier in
                            guard let første = verdier.first else { return }
                            innlimt = Innlimt(resultat: LimInn.tolk(første))
                        }
                        .labelStyle(.iconOnly)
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

private struct Innlimt: Identifiable {
    let id = UUID()
    let resultat: LimInn.Resultat
}

#Preview {
    SkriveVisning(repo: MinneDiktRepository())
}
