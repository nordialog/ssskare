import SwiftUI
import SsskareKit

/// Enkel tidslinje, nyeste først. Trykk for å åpne, sveip for papirkurv.
/// (Biblioteket med samlinger, tagger og søk kommer i 1.1.)
struct DiktListe: View {
    let repo: any DiktRepository
    let velg: (DiktData) -> Void

    @State private var dikt: [DiktData] = []

    var body: some View {
        NavigationStack {
            List {
                ForEach(dikt) { d in
                    Button { velg(d) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(d.tittel ?? førsteLinje(d.tekst))
                                .font(.system(.body, design: .serif))
                                .lineLimit(1)
                            Text(d.opprettet, format: .dateTime.day().month().year())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(.primary)
                    .swipeActions {
                        Button("Papirkurv", systemImage: "trash", role: .destructive) {
                            try? repo.settSlettet(id: d.id, true, nå: .now)
                            last()
                        }
                    }
                }
            }
            .overlay {
                if dikt.isEmpty {
                    ContentUnavailableView("Ingen dikt ennå", systemImage: "text.alignleft")
                }
            }
            .navigationTitle("Dikt")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear(perform: last)
    }

    private func last() {
        dikt = ((try? repo.alleDikt(inkludertSlettede: false)) ?? [])
            .filter { !$0.tekst.isEmpty }
    }

    private func førsteLinje(_ tekst: String) -> String {
        tekst.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? "Uten tekst"
    }
}
