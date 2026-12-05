import SwiftUI
import SsskareKit

/// Samlingens navn, omslag og utseende (som diktene i den arver).
/// Endringer lagres med en gang. Forhåndsvisningen øverst viser et dikt fra samlingen.
struct SamlingUtseende: View {
    let repo: any DiktRepository
    let samlingId: UUID

    @Environment(\.dismiss) private var lukk
    @State private var samling = SamlingData(navn: "", opprettet: .now)
    @State private var stil = Stilvalg.standard
    @State private var eksempel = DiktData(tekst: "Sola skinner\npå taket over gata\n    og katten strekker seg", opprettet: .now)
    @State private var lastet = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 16) {
                        Ark(papirformat: "A5") { OmslagSide(samling: samling, skala: 0.35) }
                        Ark(papirformat: stil.papirformat) { DiktSide(dikt: eksempel, stil: stil, skala: 0.35) }
                    }
                    .frame(height: 180)
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }

                Section("Samlingen") {
                    TextField("Navn", text: $samling.navn)
                    TextField("Undertittel", text: tekst(\.undertittel))
                    TextField("Beskrivelse", text: tekst(\.beskrivelse), axis: .vertical)
                        .lineLimit(1...4)
                }

                Section("Omslag") {
                    TextField("Tittel på omslaget (ellers navnet)", text: Binding(
                        get: { samling.omslag?.tittel ?? "" },
                        set: { settOmslag(tittel: $0.isEmpty ? nil : $0, farge: samling.omslag?.farge) }
                    ))
                    Fargevelger(valg: Stilvalg.omslagsfarger,
                                valgt: samling.omslag?.farge ?? Stilvalg.omslagsfarger[0].id) {
                        settOmslag(tittel: samling.omslag?.tittel, farge: $0)
                    }
                }

                Section("Diktene") {
                    Picker("Skrift", selection: stilTekst(\.font, standard: "system")) {
                        ForEach(Stilvalg.fonter) { Text($0.navn).tag($0.id) }
                    }
                    LabeledContent("Størrelse") {
                        Slider(value: stilTall(\.storrelse, standard: 19), in: 13...30, step: 1)
                    }
                    LabeledContent("Linjeavstand") {
                        Slider(value: stilTall(\.linjeavstand, standard: 7), in: 0...18, step: 1)
                    }
                    Picker("Plassering", selection: stilTekst(\.justering, standard: "venstre")) {
                        Text("Venstre").tag("venstre")
                        Text("Midtstilt").tag("midt")
                        Text("Høyre").tag("hoyre")
                    }
                    .pickerStyle(.segmented)
                }

                Section("Papir") {
                    Picker("Format", selection: stilTekst(\.papirformat, standard: "A5")) {
                        ForEach(Stilvalg.papirformater) { Text($0.navn).tag($0.id) }
                    }
                    Fargevelger(valg: Stilvalg.papirfarger,
                                valgt: stil.bakgrunnsfarge ?? Stilvalg.papirfarger[0].id) {
                        stil.bakgrunnsfarge = $0
                    }
                    LabeledContent("Marger") {
                        Slider(value: stilTall(\.marger, standard: 32), in: 12...72, step: 2)
                    }
                }
            }
            .navigationTitle("Utseende")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Ferdig") { lagre(); lukk() } }
            }
            .onChange(of: stil) { _, _ in if lastet { try? repo.settStil(stil, forSamling: samlingId) } }
            .onChange(of: samling) { _, _ in if lastet { lagreSamling() } }
        }
        .onAppear(perform: last)
        .onDisappear(perform: lagre)
    }

    private func last() {
        guard let s = try? repo.hentSamling(id: samlingId) else { return }
        samling = s
        if let eksisterende = try? repo.stil(forSamling: samlingId) {
            stil = eksisterende
        } else {
            stil = Stilvalg.standard
            stil.id = UUID()            // egen stil for denne samlingen
            stil.navn = s.navn
        }
        if let første = s.dikt.lazy.compactMap({ try? repo.hentDikt(id: $0) }).first(where: { !$0.slettet }) {
            eksempel = første
        }
        Task { @MainActor in lastet = true }
    }

    private func lagre() {
        lagreSamling()
        try? repo.settStil(stil, forSamling: samlingId)
    }

    private func lagreSamling() {
        var s = samling
        s.navn = s.navn.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.navn.isEmpty else { return }
        try? repo.oppdaterSamling(s)
    }

    private func settOmslag(tittel: String?, farge: String?) {
        samling.omslag = (tittel == nil && farge == nil) ? nil : OmslagData(tittel: tittel, farge: farge)
    }

    // MARK: Bindinger for valgfrie felter

    private func tekst(_ sti: WritableKeyPath<SamlingData, String?>) -> Binding<String> {
        Binding(get: { samling[keyPath: sti] ?? "" },
                set: { samling[keyPath: sti] = $0.isEmpty ? nil : $0 })
    }

    private func stilTekst(_ sti: WritableKeyPath<StilData, String?>, standard: String) -> Binding<String> {
        Binding(get: { stil[keyPath: sti] ?? standard }, set: { stil[keyPath: sti] = $0 })
    }

    private func stilTall(_ sti: WritableKeyPath<StilData, Double?>, standard: Double) -> Binding<Double> {
        Binding(get: { stil[keyPath: sti] ?? standard }, set: { stil[keyPath: sti] = $0 })
    }
}

/// En rad med fargeprikker.
struct Fargevelger: View {
    let valg: [Stilvalg.Valg]
    let valgt: String
    let velg: (String) -> Void

    var body: some View {
        HStack(spacing: 14) {
            ForEach(valg) { v in
                Button { velg(v.id) } label: {
                    Circle()
                        .fill(Color(hex: v.id) ?? .clear)
                        .frame(width: 30, height: 30)
                        .overlay(Circle().strokeBorder(.secondary.opacity(0.3), lineWidth: 1))
                        .padding(3)
                        .overlay(Circle().strokeBorder(Color.accentColor,
                                                       lineWidth: v.id.lowercased() == valgt.lowercased() ? 2 : 0))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(v.navn)
                .accessibilityAddTraits(v.id.lowercased() == valgt.lowercased() ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
