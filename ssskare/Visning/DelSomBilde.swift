import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers
import SsskareKit

/// 1.2 – enkel bildeeksport: diktet som et 4:5-kort (1080 × 1350 px), med
/// samlingens stil eller standard. Deles via delingsarket (Instagram, Facebook,
/// Bilder …). Ingen egen editor – kortet er det samme som i bla-modus.
struct DelSomBilde: View {
    let repo: any DiktRepository
    let diktId: UUID
    /// false når visningen er dyttet inn i en NavigationStack (fra «Om diktet»).
    var visLukk = true

    /// Kortet tegnes i 360 × 450 punkter og skaleres ×3 til 1080 × 1350 piksler.
    static let kortStørrelse = CGSize(width: 360, height: 450)
    static let skala: CGFloat = 3

    @Environment(\.dismiss) private var lukk
    @State private var dikt: DiktData?
    @State private var valg: [(navn: String, stil: StilData)] = []
    @State private var valgtIndeks = 0
    @State private var bilde: DiktBilde?

    private var stil: StilData {
        var s = valg.indices.contains(valgtIndeks) ? valg[valgtIndeks].stil : Stilvalg.standard
        s.papirformat = "4:5"
        return s
    }

    var body: some View {
        VStack(spacing: 24) {
            if let dikt {
                Ark(papirformat: "4:5") { DiktSide(dikt: dikt, stil: stil) }
                    .frame(maxWidth: 360)
                    .padding(.horizontal, 24)
            }
            if valg.count > 1 {
                Picker("Utseende", selection: $valgtIndeks) {
                    ForEach(valg.indices, id: \.self) { Text(valg[$0].navn).tag($0) }
                }
                .pickerStyle(.menu)
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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
        .onChange(of: valgtIndeks) { _, _ in tegn() }
    }

    private func last() {
        guard let d = try? repo.hentDikt(id: diktId) else { return }
        dikt = d
        var liste: [(navn: String, stil: StilData)] = []
        for s in (try? repo.alleSamlinger()) ?? [] where s.dikt.contains(d.id) {
            liste.append((navn: s.navn, stil: (try? repo.stil(forSamling: s.id)) ?? Stilvalg.standard))
        }
        liste.append((navn: "Standard", stil: Stilvalg.standard))
        valg = liste
        valgtIndeks = 0   // samlingens stil først, hvis diktet ligger i en samling
        tegn()
    }

    @MainActor
    private func tegn() {
        guard let dikt else { return }
        let kort = DiktSide(dikt: dikt, stil: stil)
            .frame(width: Self.kortStørrelse.width, height: Self.kortStørrelse.height)
        let renderer = ImageRenderer(content: kort)
        renderer.scale = Self.skala
        guard let ui = renderer.uiImage, let png = ui.pngData() else { bilde = nil; return }
        let navn = (dikt.tittel ?? "dikt").replacingOccurrences(of: "/", with: "-")
        bilde = DiktBilde(png: png, uiImage: ui, navn: navn)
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
