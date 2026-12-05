import SwiftUI
import SsskareKit

/// Bla-modus: omslaget først, så ett dikt per side. Sveip for å bla, trykk for å gå ut.
struct BlaModus: View {
    let samling: SamlingData
    let dikt: [DiktData]
    let stil: StilData

    @Environment(\.dismiss) private var lukk

    var body: some View {
        TabView {
            side { OmslagSide(samling: samling) }
            ForEach(dikt) { d in
                side { DiktSide(dikt: d, stil: stil) }
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background(Color("Papir").ignoresSafeArea())
        .contentShape(Rectangle())
        .onTapGesture { lukk() }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }

    private func side<V: View>(@ViewBuilder _ innhold: () -> V) -> some View {
        Ark(papirformat: stil.papirformat) { innhold() }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
