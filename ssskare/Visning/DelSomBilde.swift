import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers
import SsskareKit

/// Del et dikt som bilde (1080 px bredt): 4:5-innlegg, 1:1 eller 9:16-story.
/// Starter med samlingens utseende (eller standard), men alt kan justeres her
/// for akkurat dette bildet uten at samlingen endres: format, skrift, størrelse,
/// linjeavstand, plassering, papir og marger. Delingsarket gir Instagram,
/// Facebook og «Lagre bilde».
struct DelSomBilde: View {
    let repo: any DiktRepository
    let diktId: UUID
    /// false når visningen er dyttet inn i en NavigationStack (fra «Om diktet»).
    var visLukk = true

    /// Kortet tegnes 360 punkter bredt og skaleres ×3 til 1080 piksler.
    static let bredde: CGFloat = 360
    static let skala: CGFloat = 3

    @Environment(\.dismiss) private var lukk
    @State private var dikt: DiktData?
    @State private var utgangspunkt: [(navn: String, stil: StilData)] = []
    @State private var valgtUtgangspunkt = 0
    @State private var stil = Stilvalg.standard
    @State private var visTittel = true
    @State private var bilde: DiktBilde?

    private static let papirfarger: [Stilvalg.Valg] = {
        var sett = Set<String>()
        return (Stilvalg.papirfarger + Stilvalg.omslagsfarger).filter { sett.insert($0.id.lowercased()).inserted }
    }()

    var body: some View {
        VStack(spacing: 0) {
            forhåndsvisning
            Form {
                if utgangspunkt.count > 1 {
                    Picker("Start fra", selection: $valgtUtgangspunkt) {
                        ForEach(utgangspunkt.indices, id: \.self) { Text(utgangspunkt[$0].navn).tag($0) }
                    }
                }

                Section("Format") {
                    Picker("Format", selection: tekst(\.papirformat, standard: "4:5")) {
                        ForEach(Stilvalg.bildeformater) { Text($0.navn).tag($0.id) }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Section("Skrift") {
                    Picker("Skrift", selection: tekst(\.font, standard: "system")) {
                        ForEach(Stilvalg.fonter) { Text($0.navn).tag($0.id) }
                    }
                    LabeledContent("Størrelse") {
                        Slider(value: tall(\.storrelse, standard: 19), in: 12...34, step: 1)
                    }
                    LabeledContent("Linjeavstand") {
                        Slider(value: tall(\.linjeavstand, standard: 7), in: 0...20, step: 1)
                    }
                    Picker("Plassering", selection: tekst(\.justering, standard: "venstre")) {
                        Text("Venstre").tag("venstre")
                        Text("Midtstilt").tag("midt")
                        Text("Høyre").tag("hoyre")
                    }
                    .pickerStyle(.segmented)
                    if dikt?.tittel != nil {
                        Toggle("Vis tittel", isOn: $visTittel)
                    }
                }

                Section("Ark") {
                    ScrollView(.horizontal, showsIndicators: false) {
                        Fargevelger(valg: Self.papirfarger,
                                    valgt: stil.bakgrunnsfarge ?? Stilvalg.papirfarger[0].id) {
                            stil.bakgrunnsfarge = $0
                        }
                    }
                    LabeledContent("Marger") {
                        Slider(value: tall(\.marger, standard: 32), in: 12...80, step: 2)
                    }
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(Color("Papir"))
        .navigationTitle("Del som bilde")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if visLukk {
                ToolbarItem(placement: .cancellationAction) { Button("Lukk") { lukk() } }
            }
            ToolbarItem(placement: .confirmationAction) {
                if let bilde {
                    ShareLink(item: bilde, preview: SharePreview(bilde.navn, image: Image(uiImage: bilde.uiImage))) {
                        Label("Del", systemImage: "square.and.arrow.up")
                    }
                }
            }
        }
        .onAppear(perform: last)
        .onChange(of: valgtUtgangspunkt) { _, ny in startFra(ny) }
        .onChange(of: stil) { _, _ in tegn() }
        .onChange(of: visTittel) { _, _ in tegn() }
    }

    private var forhåndsvisning: some View {
        Group {
            if let dikt {
                Ark(papirformat: stil.papirformat) {
                    DiktSide(dikt: dikt, stil: stil, visTittel: visTittel)
                }
            }
        }
        .frame(maxHeight: 340)
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .animation(.easeInOut(duration: 0.2), value: stil.papirformat)
    }

    // MARK: Data

    private func last() {
        guard dikt == nil, let d = try? repo.hentDikt(id: diktId) else { return }
        dikt = d
        var liste: [(navn: String, stil: StilData)] = []
        for s in (try? repo.alleSamlinger()) ?? [] where s.dikt.contains(d.id) {
            liste.append((navn: s.navn, stil: (try? repo.stil(forSamling: s.id)) ?? Stilvalg.standard))
        }
        liste.append((navn: "Standard", stil: Stilvalg.standard))
        utgangspunkt = liste
        startFra(0)   // samlingens utseende først, hvis diktet ligger i en samling
    }

    private func startFra(_ indeks: Int) {
        guard utgangspunkt.indices.contains(indeks) else { return }
        var s = utgangspunkt[indeks].stil
        s.papirformat = Stilvalg.bildeformater.contains { $0.id == stil.papirformat } ? stil.papirformat : "4:5"
        stil = s
        tegn()
    }

    @MainActor
    private func tegn() {
        guard let dikt else { return }
        let høyde = Self.bredde * Stilvalg.forhold(stil.papirformat)
        let kort = DiktSide(dikt: dikt, stil: stil, visTittel: visTittel)
            .frame(width: Self.bredde, height: høyde)
        let renderer = ImageRenderer(content: kort)
        renderer.scale = Self.skala
        guard let ui = renderer.uiImage, let png = ui.pngData() else { bilde = nil; return }
        let navn = (dikt.tittel ?? "dikt").replacingOccurrences(of: "/", with: "-")
        bilde = DiktBilde(png: png, uiImage: ui, navn: navn)
    }

    // MARK: Bindinger

    private func tekst(_ sti: WritableKeyPath<StilData, String?>, standard: String) -> Binding<String> {
        Binding(get: { stil[keyPath: sti] ?? standard }, set: { stil[keyPath: sti] = $0 })
    }

    private func tall(_ sti: WritableKeyPath<StilData, Double?>, standard: Double) -> Binding<Double> {
        Binding(get: { stil[keyPath: sti] ?? standard }, set: { stil[keyPath: sti] = $0 })
    }
}

/// PNG-bildet som deles.
struct DiktBilde: Transferable {
    let png: Data
    let uiImage: UIImage
    let navn: String

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { $0.png }
            .suggestedFileName { "\($0.navn).png" }
    }
}
