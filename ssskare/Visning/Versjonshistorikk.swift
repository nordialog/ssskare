import SwiftUI
import SsskareKit

/// Tidligere versjoner av et dikt, nyeste først. Trykk for å lese og eventuelt
/// gjenopprette. Teksten slik den er nå tas vare på som en versjon først.
struct Versjonshistorikk: View {
    let repo: any DiktRepository
    let diktId: UUID
    var vedEndring: () -> Void = {}

    @State private var dikt: DiktData?

    var body: some View {
        List {
            if let dikt {
                Section("Nå") {
                    rad(tekst: dikt.tekst, tid: dikt.endret)
                }
                Section("Tidligere") {
                    ForEach(Array(dikt.versjoner.reversed())) { v in
                        NavigationLink {
                            VersjonLesing(versjon: v) { gjenopprett(v) }
                        } label: {
                            rad(tekst: v.tekst, tid: v.tidspunkt)
                        }
                    }
                }
            }
        }
        .overlay {
            if dikt?.versjoner.isEmpty == true {
                ContentUnavailableView("Ingen tidligere versjoner", systemImage: "clock",
                                       description: Text("Når du endrer diktet etter en pause, tas forrige tekst vare på her."))
            }
        }
        .navigationTitle("Versjoner")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: last)
    }

    private func rad(tekst: String, tid: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tid, format: .dateTime.day().month().year().hour().minute())
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(tekst)
                .font(Typografi.diktListe)
                .lineLimit(2)
        }
    }

    private func last() {
        dikt = try? repo.hentDikt(id: diktId)
    }

    private func gjenopprett(_ v: VersjonData) {
        try? repo.gjenopprettVersjon(diktId: diktId, versjonId: v.id, nå: .now)
        last()
        vedEndring()
    }
}

/// Én versjon i full lengde, med knapp for å gjenopprette.
private struct VersjonLesing: View {
    let versjon: VersjonData
    let gjenopprett: () -> Void

    @Environment(\.dismiss) private var tilbake
    @State private var bekreft = false

    var body: some View {
        ScrollView {
            Text(versjon.tekst)
                .font(Typografi.dikt)
                .lineSpacing(Typografi.linjeavstand)
                .foregroundStyle(Color("Blekk"))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
                .textSelection(.enabled)
        }
        .background(Color("Papir"))
        .navigationTitle(versjon.tidspunkt.formatted(.dateTime.day().month().hour().minute()))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Gjenopprett") { bekreft = true }
            }
        }
        .confirmationDialog("Gjenopprette denne versjonen?", isPresented: $bekreft, titleVisibility: .visible) {
            Button("Gjenopprett") {
                gjenopprett()
                tilbake()
            }
        } message: {
            Text("Teksten slik den er nå, blir tatt vare på som en egen versjon.")
        }
    }
}
