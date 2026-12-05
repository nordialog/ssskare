import SwiftUI
import UIKit
import UniformTypeIdentifiers
import SsskareKit
import UniformTypeIdentifiers

/// Tidslinje, nyeste først, med søk og filter (favoritter, tagg, status).
/// - Trykk: åpne diktet.
/// - Sveip mot høyre: favoritt. Sveip mot venstre: papirkurv.
/// - Hold inne: meny med «Om diktet…» (tittel, tagger, status), favoritt og papirkurv.
/// Papirkurven og filtrene ligger i menyen oppe til høyre.
struct DiktListe: View {
    let repo: any DiktRepository
    let velg: (DiktData) -> Void

    @State private var alle: [DiktData] = []
    @State private var filter = DiktFilter()
    @State private var alleTagger: [String] = []
    @State private var visPapirkurv = false
    @State private var detaljer: DiktData?
    @State private var leggISamling: DiktData?
    @State private var delBilde: DiktData?
    @State private var samlinger: [SamlingData] = []
    @State private var visNySamling = false
    @State private var nyttNavn = ""
    @State private var visImport = false
    @State private var importert: InnlestResultat?
    @State private var backup: BackupDokument?
    @State private var visEksport = false
    @State private var eksportFeil: String?

    private var synlige: [DiktData] {
        filter.bruk(på: alle.filter { $0.slettet == visPapirkurv && !$0.tekst.isEmpty })
    }

    var body: some View {
        NavigationStack {
            List {
                if harValgtFilter && !visPapirkurv {
                    aktivtFilter
                }
                if !visPapirkurv && !filter.erAktivt && !samlinger.isEmpty {
                    Section("Samlinger") {
                        ForEach(samlinger) { s in
                            NavigationLink(value: SamlingRute(id: s.id)) {
                                HStack(spacing: 12) {
                                    Ark(papirformat: "A5") { OmslagSide(samling: s, skala: 0.12) }
                                        .frame(height: 34)
                                    Text(s.navn.lowercased())
                                        .font(Typografi.omslagTittel(størrelse: 16))
                                        .tracking(16 * 0.2)
                                    Spacer()
                                    Text("\(s.dikt.count)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .listRowBackground(Color.clear)
                        }
                    }
                }
                Section {
                    ForEach(synlige) { d in
                        rad(d)
                    }
                } header: {
                    if !visPapirkurv && !filter.erAktivt && !samlinger.isEmpty { Text("Alle dikt") }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color("Papir"))
            .searchable(text: $filter.søk, prompt: "Søk i dikt og tagger")
            .overlay {
                if synlige.isEmpty {
                    if visPapirkurv {
                        ContentUnavailableView("Papirkurven er tom", systemImage: "trash")
                    } else if filter.erAktivt {
                        ContentUnavailableView.search(text: filter.søk)
                    } else {
                        ContentUnavailableView("Ingen dikt ennå", systemImage: "text.alignleft")
                    }
                }
            }
            .navigationTitle(visPapirkurv ? "Papirkurv" : "Dikt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { visMeny }
            }
            .sheet(item: $detaljer) { d in
                DiktDetaljer(repo: repo, diktId: d.id) { last() }
            }
            .sheet(item: $delBilde) { d in
                NavigationStack { DelSomBilde(repo: repo, diktId: d.id) }
            }
            .sheet(item: $leggISamling, onDismiss: last) { d in
                VelgSamlinger(repo: repo, diktId: d.id)
            }
            .navigationDestination(for: SamlingRute.self) { rute in
                SamlingVisning(repo: repo, samlingId: rute.id, velg: velg)
                    .onDisappear(perform: last)
            }
            .fileImporter(isPresented: $visImport, allowedContentTypes: FilImport.typer) { svar in
                if case .success(let url) = svar, let r = FilImport.les(url) {
                    importert = InnlestResultat(resultat: r)
                }
            }
            .sheet(item: $importert, onDismiss: last) { i in
                LimInnArk(repo: repo, resultat: i.resultat)
            }
            .fileExporter(isPresented: $visEksport, document: backup, contentType: .json,
                          defaultFilename: BackupKoder.filnavn(.now)) { _ in backup = nil }
            .alert("Kunne ikke lage backup", isPresented: .constant(eksportFeil != nil)) {
                Button("OK") { eksportFeil = nil }
            } message: { Text(eksportFeil ?? "") }
            .alert("Ny samling", isPresented: $visNySamling) {
                TextField("Navn, f.eks. Oppvekst & sånt", text: $nyttNavn)
                Button("Avbryt", role: .cancel) { nyttNavn = "" }
                Button("Lag") {
                    if !nyttNavn.trimmingCharacters(in: .whitespaces).isEmpty {
                        _ = try? repo.opprettSamling(navn: nyttNavn, nå: .now)
                    }
                    nyttNavn = ""
                    last()
                }
            }
        }
        .onAppear(perform: last)
    }

    // MARK: Rader

    private func rad(_ d: DiktData) -> some View {
        Button { if !visPapirkurv { velg(d) } } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(d.tittel ?? førsteLinje(d.tekst))
                        .font(Typografi.diktListe)
                        .lineLimit(1)
                    if d.favoritt {
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundStyle(.tint)
                            .accessibilityLabel("Favoritt")
                    }
                }
                Text(undertekst(d))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .tint(.primary)
        .listRowBackground(Color.clear)
        .swipeActions(edge: .leading) {
            if !visPapirkurv {
                Button(d.favoritt ? "Fjern favoritt" : "Favoritt",
                       systemImage: d.favoritt ? "star.slash" : "star") {
                    endre { try repo.settFavoritt(id: d.id, !d.favoritt) }
                }
                .tint(.accentColor)
            }
        }
        .swipeActions(edge: .trailing) {
            if visPapirkurv {
                Button("Gjenopprett", systemImage: "arrow.uturn.backward") {
                    endre { try repo.settSlettet(id: d.id, false, nå: .now) }
                }
                .tint(.accentColor)
            } else {
                Button("Papirkurv", systemImage: "trash", role: .destructive) {
                    endre { try repo.settSlettet(id: d.id, true, nå: .now) }
                }
            }
        }
        .contextMenu {
            if visPapirkurv {
                Button("Gjenopprett", systemImage: "arrow.uturn.backward") {
                    endre { try repo.settSlettet(id: d.id, false, nå: .now) }
                }
            } else {
                Button("Åpne", systemImage: "square.and.pencil") { velg(d) }
                Button("Om diktet …", systemImage: "tag") { detaljer = d }
                Button("Legg i samling …", systemImage: "book.closed") { leggISamling = d }
                Button("Del som bilde …", systemImage: "photo") { delBilde = d }
                Button(d.favoritt ? "Fjern favoritt" : "Favoritt",
                       systemImage: d.favoritt ? "star.slash" : "star") {
                    endre { try repo.settFavoritt(id: d.id, !d.favoritt) }
                }
                Button(d.status == .ferdig ? "Merk som utkast" : "Merk som ferdig",
                       systemImage: d.status == .ferdig ? "pencil" : "checkmark") {
                    endre { try repo.settStatus(id: d.id, d.status == .ferdig ? .utkast : .ferdig) }
                }
                Divider()
                Button("Legg i papirkurv", systemImage: "trash", role: .destructive) {
                    endre { try repo.settSlettet(id: d.id, true, nå: .now) }
                }
            }
        }
    }

    private var aktivtFilter: some View {
        HStack {
            Text(filterBeskrivelse)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer()
            Button("Vis alle") { filter = DiktFilter(søk: filter.søk) }
                .font(.footnote)
                .buttonStyle(.borderless)
        }
        .listRowBackground(Color.clear)
    }

    private var harValgtFilter: Bool {
        filter.bareFavoritter || filter.tagg != nil || filter.status != nil
    }

    private var filterBeskrivelse: String {
        var deler: [String] = []
        if filter.bareFavoritter { deler.append("Favoritter") }
        if let t = filter.tagg { deler.append("#\(t)") }
        if let s = filter.status { deler.append(s == .ferdig ? "Ferdige" : "Utkast") }
        return deler.joined(separator: " · ")
    }

    // MARK: Meny

    private var visMeny: some View {
        Menu {
            Toggle(isOn: $filter.bareFavoritter) { Label("Bare favoritter", systemImage: "star") }
            Picker(selection: $filter.status) {
                Text("Alle").tag(DiktStatus?.none)
                Text("Utkast").tag(DiktStatus?.some(.utkast))
                Text("Ferdige").tag(DiktStatus?.some(.ferdig))
            } label: { Label("Status", systemImage: "checkmark.circle") }
            .pickerStyle(.menu)
            if !alleTagger.isEmpty {
                Picker(selection: $filter.tagg) {
                    Text("Alle tagger").tag(String?.none)
                    ForEach(alleTagger, id: \.self) { Text($0).tag(String?.some($0)) }
                } label: { Label("Tagg", systemImage: "tag") }
                .pickerStyle(.menu)
            }
            Divider()
            Button("Ny samling …", systemImage: "book.closed") { visNySamling = true }
            Divider()
            Button("Lim inn som nye dikt …", systemImage: "doc.on.clipboard") { limInn() }
            Button("Importer fra Filer …", systemImage: "square.and.arrow.down") { visImport = true }
            Button("Eksporter alt (backup) …", systemImage: "externaldrive") { lagBackup() }
            Button(visPapirkurv ? "Vis dikt" : "Papirkurv",
                   systemImage: visPapirkurv ? "text.alignleft" : "trash") {
                visPapirkurv.toggle()
            }
        } label: {
            Label("Vis", systemImage: harValgtFilter
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
    }

    // MARK: Hjelpere

    /// Leser utklippstavlen (deler på §§§ eller tolker JSON) og viser forhåndsvisning.
    /// iOS spør om lov første gang; «Tillat» under Innstillinger → Apper → ssskare.
    private func limInn() {
        guard let tekst = UIPasteboard.general.string, !tekst.isEmpty else { return }
        importert = InnlestResultat(resultat: LimInn.tolk(tekst))
    }

    private func lagBackup() {
        do {
            backup = BackupDokument(data: try BackupKoder.skriv(try repo.eksporterBackup(nå: .now)))
            visEksport = true
        } catch {
            eksportFeil = String(describing: error)
        }
    }

    private func endre(_ handling: () throws -> Void) {
        try? handling()
        withAnimation { last() }
    }

    private func last() {
        alle = (try? repo.alleDikt(inkludertSlettede: true)) ?? []
        alleTagger = (try? repo.alleTagger()) ?? []
        samlinger = (try? repo.alleSamlinger()) ?? []
    }

    private func undertekst(_ d: DiktData) -> String {
        let dato = d.datoUkjent ? "Ukjent dato" : d.opprettet.formatted(.dateTime.day().month().year())
        return ([dato] + d.tagger).joined(separator: " · ")
    }

    private func førsteLinje(_ tekst: String) -> String {
        tekst.split(separator: "\n").first { !$0.allSatisfy(\.isWhitespace) }
            .map { $0.trimmingCharacters(in: .whitespaces) } ?? "Uten tekst"
    }
}

/// Navigasjonsmål for en samling.
struct SamlingRute: Hashable {
    let id: UUID
}
