import SwiftUI
import SsskareKit

/// Velg dikt som skal legges sist i samlingen.
struct LeggTilDikt: View {
    let repo: any DiktRepository
    let samlingId: UUID

    @Environment(\.dismiss) private var lukk
    @State private var kandidater: [DiktData] = []
    @State private var valgt: Set<UUID> = []
    @State private var søk = ""

    var body: some View {
        NavigationStack {
            List(DiktFilter(søk: søk).bruk(på: kandidater), selection: $valgt) { d in
                VStack(alignment: .leading, spacing: 2) {
                    Text(d.tittel ?? d.tekst.split(separator: "\n").first.map(String.init) ?? "")
                        .font(Typografi.diktListe)
                        .lineLimit(1)
                    if !d.tagger.isEmpty {
                        Text(d.tagger.joined(separator: " · "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .environment(\.editMode, .constant(.active))
            .searchable(text: $søk, prompt: "Søk")
            .navigationTitle("Legg til dikt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Avbryt") { lukk() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(valgt.isEmpty ? "Legg til" : "Legg til \(valgt.count)") {
                        // Behold rekkefølgen fra listen (nyeste først).
                        for d in kandidater where valgt.contains(d.id) {
                            try? repo.leggTil(diktId: d.id, iSamling: samlingId)
                        }
                        lukk()
                    }
                    .disabled(valgt.isEmpty)
                }
            }
        }
        .onAppear {
            let iSamling = Set((try? repo.hentSamling(id: samlingId))?.dikt ?? [])
            kandidater = ((try? repo.alleDikt(inkludertSlettede: false)) ?? [])
                .filter { !iSamling.contains($0.id) && !$0.tekst.isEmpty }
        }
    }
}
