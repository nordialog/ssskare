import SwiftUI
import SsskareKit

/// «Legg i samling …» for ett dikt: kryss av samlingene diktet skal ligge i,
/// eller lag en ny. Et dikt kan ligge i flere samlinger.
struct VelgSamlinger: View {
    let repo: any DiktRepository
    let diktId: UUID

    @Environment(\.dismiss) private var lukk
    @State private var samlinger: [SamlingData] = []
    @State private var visNy = false
    @State private var nyttNavn = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(samlinger) { s in
                    let med = s.dikt.contains(diktId)
                    Button {
                        if med { try? repo.fjern(diktId: diktId, fraSamling: s.id) }
                        else { try? repo.leggTil(diktId: diktId, iSamling: s.id) }
                        last()
                    } label: {
                        HStack {
                            Text(s.navn)
                            Spacer()
                            if med { Image(systemName: "checkmark").foregroundStyle(.tint) }
                        }
                    }
                    .tint(.primary)
                }
                Button("Ny samling …", systemImage: "plus") { visNy = true }
            }
            .navigationTitle("Legg i samling")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Ferdig") { lukk() } }
            }
            .alert("Ny samling", isPresented: $visNy) {
                TextField("Navn, f.eks. Oppvekst & sånt", text: $nyttNavn)
                Button("Avbryt", role: .cancel) { nyttNavn = "" }
                Button("Lag") {
                    if !nyttNavn.trimmingCharacters(in: .whitespaces).isEmpty,
                       let id = try? repo.opprettSamling(navn: nyttNavn, nå: .now) {
                        try? repo.leggTil(diktId: diktId, iSamling: id)
                    }
                    nyttNavn = ""
                    last()
                }
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear(perform: last)
    }

    private func last() {
        samlinger = (try? repo.alleSamlinger()) ?? []
    }
}
