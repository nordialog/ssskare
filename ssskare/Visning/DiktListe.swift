import SwiftUI
import SsskareKit

/// Enkel tidslinje, nyeste først. Trykk for å åpne.
/// Slette: sveip til venstre eller hold inne → «Legg i papirkurv» (myk sletting).
/// Papirkurven nås fra knappen oppe til høyre; der kan dikt gjenopprettes.
/// (Biblioteket med samlinger, tagger og søk kommer i 1.1.)
struct DiktListe: View {
    let repo: any DiktRepository
    let velg: (DiktData) -> Void

    @State private var dikt: [DiktData] = []
    @State private var visPapirkurv = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(dikt) { d in
                    rad(d)
                }
            }
            .overlay {
                if dikt.isEmpty {
                    if visPapirkurv {
                        ContentUnavailableView("Papirkurven er tom", systemImage: "trash")
                    } else {
                        ContentUnavailableView("Ingen dikt ennå", systemImage: "text.alignleft")
                    }
                }
            }
            .navigationTitle(visPapirkurv ? "Papirkurv" : "Dikt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(visPapirkurv ? "Vis dikt" : "Papirkurv",
                           systemImage: visPapirkurv ? "text.alignleft" : "trash") {
                        visPapirkurv.toggle()
                        last()
                    }
                }
            }
        }
        .onAppear(perform: last)
    }

    private func rad(_ d: DiktData) -> some View {
        Button { if !visPapirkurv { velg(d) } } label: {
            VStack(alignment: .leading, spacing: 4) {
                Text(d.tittel ?? førsteLinje(d.tekst))
                    .font(Typografi.diktListe)
                    .lineLimit(1)
                Text(d.opprettet, format: .dateTime.day().month().year())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(.primary)
        .swipeActions {
            if visPapirkurv {
                Button("Gjenopprett", systemImage: "arrow.uturn.backward") { settSlettet(d, false) }
                    .tint(.accentColor)
            } else {
                Button("Papirkurv", systemImage: "trash", role: .destructive) { settSlettet(d, true) }
            }
        }
        .contextMenu {
            if visPapirkurv {
                Button("Gjenopprett", systemImage: "arrow.uturn.backward") { settSlettet(d, false) }
            } else {
                Button("Åpne", systemImage: "square.and.pencil") { velg(d) }
                Button("Legg i papirkurv", systemImage: "trash", role: .destructive) { settSlettet(d, true) }
            }
        }
    }

    private func settSlettet(_ d: DiktData, _ slettet: Bool) {
        try? repo.settSlettet(id: d.id, slettet, nå: .now)
        withAnimation { last() }
    }

    private func last() {
        let alle = (try? repo.alleDikt(inkludertSlettede: true)) ?? []
        dikt = alle.filter { $0.slettet == visPapirkurv && !$0.tekst.isEmpty }
    }

    private func førsteLinje(_ tekst: String) -> String {
        tekst.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? "Uten tekst"
    }
}
