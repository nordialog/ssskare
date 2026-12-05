import SwiftUI
import SsskareKit

/// Forhåndsvisning før noe lagres: «Fant 5 dikt». Linda kan fjerne dikt før
/// hun lagrer. Mulige duplikater markeres, men avvises aldri automatisk.
/// (Retting i forhåndsvisningen kommer senere.)
struct LimInnArk: View {
    let repo: any DiktRepository
    let resultat: LimInn.Resultat

    @Environment(\.dismiss) private var lukk
    @State private var dikt: [ImportDikt] = []
    @State private var utelatt: Set<UUID> = []
    @State private var duplikater: Set<UUID> = []
    @State private var advarsler: [ImportAdvarsel] = []
    @State private var backup: Backup?
    @State private var feilmelding: String?
    @State private var reserveTekst: [ImportDikt] = []
    @State private var lagringsfeil: String?

    var body: some View {
        NavigationStack {
            innhold
                .navigationTitle(tittel)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Avbryt") { lukk() }
                    }
                    ToolbarItem(placement: .confirmationAction) { lagreKnapp }
                }
                .alert("Kunne ikke lagre", isPresented: .constant(lagringsfeil != nil)) {
                    Button("OK") { lagringsfeil = nil }
                } message: { Text(lagringsfeil ?? "") }
        }
        .onAppear(perform: les)
    }

    @ViewBuilder private var innhold: some View {
        if let feilmelding {
            ContentUnavailableView {
                Label("Dette ser ut som JSON, men noe er feil", systemImage: "curlybraces")
            } description: {
                Text(feilmelding)
            } actions: {
                Button("Lim inn som vanlig tekst i stedet") {
                    self.feilmelding = nil
                    vis(reserveTekst)
                }
            }
        } else if let backup {
            ContentUnavailableView {
                Label("Backup", systemImage: "externaldrive")
            } description: {
                Text("Backupen har \(backup.dikt.count) dikt og \(backup.samlinger.count) samlinger. Dikt som finnes fra før, erstattes med versjonen i backupen.")
            }
        } else {
            List {
                if !advarsler.isEmpty {
                    Section {
                        ForEach(advarsler, id: \.description) { Text($0.description) }
                    }
                    .foregroundStyle(.secondary)
                }
                ForEach(dikt) { d in
                    rad(d)
                }
            }
        }
    }

    private func rad(_ d: ImportDikt) -> some View {
        let med = !utelatt.contains(d.id)
        return VStack(alignment: .leading, spacing: 8) {
            if let tittel = d.tittel { Text(tittel).font(.headline) }
            Text(d.tekst)
                .font(Typografi.dikt)
                .lineSpacing(Typografi.linjeavstand)
                .opacity(med ? 1 : 0.35)
            if duplikater.contains(d.id) {
                Text("Ser ut som et dikt du har fra før – behold begge?")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Toggle("Ta med", isOn: Binding(
                get: { med },
                set: { på in if på { utelatt.remove(d.id) } else { utelatt.insert(d.id) } }
            ))
            .font(.footnote)
            .tint(Color.accentColor)
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private var lagreKnapp: some View {
        if let backup {
            Button("Gjenopprett") { utfør { try repo.gjenopprett(backup) } }
        } else if feilmelding == nil {
            let antall = dikt.count - utelatt.count
            Button(antall == 1 ? "Lagre diktet" : "Lagre \(antall) dikt") {
                utfør { _ = try repo.lagre(dikt.filter { !utelatt.contains($0.id) }, nå: .now) }
            }
            .disabled(antall == 0)
        }
    }

    private var tittel: String {
        if backup != nil { return "Gjenopprett" }
        if feilmelding != nil { return "Lim inn" }
        return dikt.count == 1 ? "Fant 1 dikt" : "Fant \(dikt.count) dikt"
    }

    private func les() {
        switch resultat {
        case .tekst(let d):
            vis(d)
        case .json(.dikt(let d, let a)):
            advarsler = a
            vis(d)
        case .json(.backup(let b)):
            backup = b
        case .ugyldigJSON(let feil, let somTekst):
            feilmelding = feil.description
            reserveTekst = somTekst
        }
    }

    private func vis(_ nye: [ImportDikt]) {
        dikt = nye
        let eksisterende = (try? repo.normaliserteTekster()) ?? []
        let indekser = Duplikatsjekk.muligeDuplikater(nye, eksisterende: eksisterende)
        duplikater = Set(indekser.map { nye[$0].id })
    }

    private func utfør(_ handling: () throws -> Void) {
        do {
            try handling()
            lukk()
        } catch {
            lagringsfeil = String(describing: error)
        }
    }
}
