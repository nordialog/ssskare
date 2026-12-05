import SwiftUI
import SsskareKit

/// Én samling («bok»): omslaget øverst, diktene i rekkefølge under.
/// Dra for å endre rekkefølgen (Endre), sveip for å fjerne et dikt fra samlingen.
struct SamlingVisning: View {
    let repo: any DiktRepository
    let samlingId: UUID
    let velg: (DiktData) -> Void

    @Environment(\.dismiss) private var tilbake
    @State private var samling: SamlingData?
    @State private var dikt: [DiktData] = []
    @State private var stil = Stilvalg.standard
    @State private var visUtseende = false
    @State private var visLeggTil = false
    @State private var visBla = false
    @State private var bekreftSletting = false
    @State private var delBilde: DiktData?

    var body: some View {
        List {
            if let samling {
                Button { visBla = true } label: {
                    Ark(papirformat: "A5") { OmslagSide(samling: samling, skala: 0.6) }
                        .frame(maxHeight: 220)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .padding(.vertical, 12)
                .accessibilityLabel("Bla i \(samling.navn)")
            }

            ForEach(dikt) { d in
                Button { velg(d) } label: {
                    Text(d.tittel ?? førsteLinje(d.tekst))
                        .font(Typografi.diktListe)
                        .lineLimit(1)
                }
                .tint(.primary)
                .listRowBackground(Color.clear)
                .swipeActions {
                    Button("Fjern", systemImage: "minus.circle") { fjern(d) }
                        .tint(.accentColor)
                }
                .contextMenu {
                    Button("Åpne", systemImage: "square.and.pencil") { velg(d) }
                    Button("Del som bilde …", systemImage: "photo") { delBilde = d }
                    Button("Fjern fra samlingen", systemImage: "minus.circle") { fjern(d) }
                }
            }
            .onMove(perform: flytt)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Color("Papir"))
        .overlay {
            if dikt.isEmpty {
                ContentUnavailableView {
                    Label("Ingen dikt her ennå", systemImage: "book.closed")
                } actions: {
                    Button("Legg til dikt") { visLeggTil = true }
                }
            }
        }
        .navigationTitle(samling?.navn ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !dikt.isEmpty { EditButton() }
                Menu("Mer", systemImage: "ellipsis.circle") {
                    Button("Bla i boka", systemImage: "book") { visBla = true }
                    Button("Legg til dikt", systemImage: "plus") { visLeggTil = true }
                    Button("Utseende og omslag", systemImage: "paintpalette") { visUtseende = true }
                    Divider()
                    Button("Slett samlingen", systemImage: "trash", role: .destructive) { bekreftSletting = true }
                }
            }
        }
        .confirmationDialog("Slette samlingen?", isPresented: $bekreftSletting, titleVisibility: .visible) {
            Button("Slett samlingen", role: .destructive) {
                try? repo.slettSamling(id: samlingId)
                tilbake()
            }
        } message: {
            Text("Diktene blir liggende i listen din. Bare samlingen forsvinner.")
        }
        .sheet(isPresented: $visLeggTil, onDismiss: last) {
            LeggTilDikt(repo: repo, samlingId: samlingId)
        }
        .sheet(isPresented: $visUtseende, onDismiss: last) {
            SamlingUtseende(repo: repo, samlingId: samlingId)
        }
        .sheet(item: $delBilde) { d in
            NavigationStack { DelSomBilde(repo: repo, diktId: d.id) }
        }
        .fullScreenCover(isPresented: $visBla) {
            if let samling { BlaModus(samling: samling, dikt: dikt, stil: stil) }
        }
        .onAppear(perform: last)
    }

    private func last() {
        samling = try? repo.hentSamling(id: samlingId)
        stil = (try? repo.stil(forSamling: samlingId)) ?? Stilvalg.standard
        dikt = (samling?.dikt ?? []).compactMap { try? repo.hentDikt(id: $0) }.filter { !$0.slettet }
    }

    private func flytt(fra: IndexSet, til: Int) {
        dikt = Rekkefølge.flytt(dikt, fra: fra, til: til)
        try? repo.settRekkefølge(samlingId: samlingId, dikt: dikt.map(\.id))
    }

    private func fjern(_ d: DiktData) {
        try? repo.fjern(diktId: d.id, fraSamling: samlingId)
        withAnimation { last() }
    }

    private func førsteLinje(_ tekst: String) -> String {
        tekst.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? "Uten tekst"
    }
}
