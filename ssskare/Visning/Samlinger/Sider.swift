import SwiftUI
import SsskareKit

/// Omslaget til en samling: farge, luftig tittel i små bokstaver og undertittel.
struct OmslagSide: View {
    let samling: SamlingData
    var skala: CGFloat = 1

    var body: some View {
        let fargeHex = samling.omslag?.farge ?? Stilvalg.omslagsfarger[0].id
        let tekst = Color(hex: Stilvalg.tekstfarge(påPapir: fargeHex)) ?? .primary
        let tittel = (samling.omslag?.tittel ?? samling.navn).lowercased()
        let størrelse = 26 * skala
        ZStack {
            Color(hex: fargeHex) ?? Color("Papir")
            VStack(spacing: 14 * skala) {
                Text(tittel)
                    .font(Typografi.omslagTittel(størrelse: størrelse))
                    .tracking(størrelse * 0.32)
                    .multilineTextAlignment(.center)
                if let under = samling.undertittel, !under.isEmpty {
                    Text(under)
                        .font(Typografi.omslagTittel(størrelse: 13 * skala))
                        .tracking(13 * skala * 0.2)
                        .opacity(0.75)
                }
            }
            .foregroundStyle(tekst)
            .padding(28 * skala)
        }
    }
}

/// Ett dikt på en side, med samlingens stil. Linjene brytes aldri: blir en linje
/// for lang, krymper skriften i stedet (linjeskift er hellige).
struct DiktSide: View {
    let dikt: DiktData
    let stil: StilData
    var skala: CGFloat = 1
    var visTittel = true

    var body: some View {
        let papir = stil.bakgrunnsfarge ?? Stilvalg.papirfarger[0].id
        let blekk = Color(hex: stil.tekstfarge ?? Stilvalg.tekstfarge(påPapir: papir)) ?? .primary
        let (horisontal, tekstJustering, ramme) = Self.plassering(stil.justering)
        let linjer = dikt.tekst.split(separator: "\n", omittingEmptySubsequences: false).count
        ZStack(alignment: ramme) {
            Color(hex: papir) ?? Color("Papir")
            VStack(alignment: horisontal, spacing: 18 * skala) {
                if visTittel, let tittel = dikt.tittel {
                    Text(tittel)
                        .font(Typografi.font(stil.font, størrelse: CGFloat(stil.storrelse ?? 19) * 0.8 * skala))
                        .tracking(2 * skala)
                        .opacity(0.7)
                }
                Text(dikt.tekst)
                    .font(Typografi.font(stil.font, størrelse: CGFloat(stil.storrelse ?? 19) * skala))
                    .lineSpacing(CGFloat(stil.linjeavstand ?? 7) * skala)
                    .multilineTextAlignment(tekstJustering)
                    .lineLimit(linjer)
                    .minimumScaleFactor(0.3)
            }
            .foregroundStyle(blekk)
            .frame(maxWidth: .infinity, alignment: ramme)
            .padding(CGFloat(stil.marger ?? 32) * skala)
        }
    }
}

extension DiktSide {
    /// "venstre" (standard), "midt" eller "hoyre".
    static func plassering(_ justering: String?) -> (HorizontalAlignment, TextAlignment, Alignment) {
        switch justering {
        case "midt": (.center, .center, .center)
        case "hoyre": (.trailing, .trailing, .trailing)
        default: (.leading, .leading, .leading)
        }
    }
}

/// Et ark med riktig papirformat og en svak skygge.
struct Ark<Innhold: View>: View {
    let papirformat: String?
    @ViewBuilder let innhold: Innhold

    var body: some View {
        innhold
            .aspectRatio(1 / Stilvalg.forhold(papirformat), contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 2))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
