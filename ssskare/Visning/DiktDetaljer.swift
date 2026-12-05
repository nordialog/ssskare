import SwiftUI
import SsskareKit

/// «Om diktet»: tittel, favoritt, status og tagger. Ett steg inn – aldri en del
/// av skrivingen. Endringer lagres med en gang.
struct DiktDetaljer: View {
    let repo: any DiktRepository
    let diktId: UUID
    var vedEndring: () -> Void = {}

    @Environment(\.dismiss) private var lukk
    @State private var tittel = ""
    @State private var favoritt = false
    @State private var status: DiktStatus = .utkast
    @State private var tagger: [String] = []
    @State private var nyTagg = ""
    @State private var alleTagger: [String] = []
    @State private var antallVersjoner = 0
    @FocusState private var skriverTagg: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Tittel (valgfri)", text: $tittel)
                        .font(Typografi.diktListe)
                        .submitLabel(.done)
                        .onSubmit(lagreTittel)
                    Toggle(isOn: $favoritt) {
                        Label("Favoritt", systemImage: favoritt ? "star.fill" : "star")
                    }
                    .onChange(of: favoritt) { _, ny in endre { try repo.settFavoritt(id: diktId, ny) } }
                    Picker("Status", selection: $status) {
                        Text("Utkast").tag(DiktStatus.utkast)
                        Text("Ferdig").tag(DiktStatus.ferdig)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: status) { _, ny in endre { try repo.settStatus(id: diktId, ny) } }
                }

                Section {
                    NavigationLink {
                        DelSomBilde(repo: repo, diktId: diktId, visLukk: false)
                    } label: {
                        Label("Del som bilde", systemImage: "photo")
                    }
                    NavigationLink {
                        Versjonshistorikk(repo: repo, diktId: diktId) { last(); vedEndring() }
                    } label: {
                        LabeledContent("Tidligere versjoner", value: "\(antallVersjoner)")
                    }
                }

                Section("Tagger") {
                    ForEach(tagger, id: \.self) { tagg in
                        Text(tagg)
                    }
                    .onDelete { indekser in
                        tagger.remove(atOffsets: indekser)
                        lagreTagger()
                    }
                    TextField("Ny tagg", text: $nyTagg)
                        .focused($skriverTagg)
                        .textInputAutocapitalization(.never)
                        .submitLabel(.done)
                        .onSubmit { leggTil(nyTagg) }
                }

                let forslag = alleTagger.filter { t in
                    !tagger.contains { Tagger.nøkkel($0) == Tagger.nøkkel(t) }
                        && (nyTagg.isEmpty || Tagger.nøkkel(t).hasPrefix(Tagger.nøkkel(nyTagg)))
                }
                if !forslag.isEmpty {
                    Section("Brukt før") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(forslag.prefix(20), id: \.self) { t in
                                    Button(t) { leggTil(t) }
                                        .buttonStyle(.bordered)
                                        .buttonBorderShape(.capsule)
                                }
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("Papir"))
            .navigationTitle("Om diktet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Ferdig") { lagreTittel(); lukk() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear(perform: last)
        .onDisappear(perform: lagreTittel)
    }

    private func last() {
        guard let d = try? repo.hentDikt(id: diktId) else { return }
        tittel = d.tittel ?? ""
        favoritt = d.favoritt
        status = d.status
        tagger = d.tagger
        antallVersjoner = d.versjoner.count
        alleTagger = (try? repo.alleTagger()) ?? []
    }

    private func leggTil(_ tagg: String) {
        tagger = Tagger.rens(tagger + [tagg])
        nyTagg = ""
        lagreTagger()
        skriverTagg = true
    }

    private func lagreTagger() { endre { try repo.settTagger(id: diktId, tagger) } }

    private func lagreTittel() { endre { try repo.settTittel(id: diktId, tittel) } }

    private func endre(_ handling: () throws -> Void) {
        try? handling()
        vedEndring()
    }
}
