import SwiftUI
import UIKit

/// All typografi for diktene på ett sted, så den senere kan bli et valg per samling (Stil).
///
/// Standard er Jost Light – en luftig grotesk (Linda liker groteske fonter, og Jost
/// er også logo-fonten). Fontfilene ligger i `Fonter/` og er registrert under
/// UIAppFonts i Info.plist. Lisens: SIL Open Font License (Fonter/Jost-OFL.txt).
/// Mangler fonten, brukes systemets grotesk (SF) i lett vekt.
enum Typografi {

    /// PostScript-navn på fontene i Fonter/.
    static let diktFont = "JostRoman-Light"
    static let diktFontHalvfet = "JostRoman-Regular"

    static let diktStorrelse: CGFloat = 21
    /// Ekstra luft mellom linjene, i punkter.
    static let linjeavstand: CGFloat = 7

    // MARK: SwiftUI

    /// Til lesevisning, lister og forhåndsvisning. Skalerer med Dynamisk tekst.
    static var dikt: Font {
        if UIFont(name: diktFont, size: diktStorrelse) != nil {
            return .custom(diktFont, size: diktStorrelse, relativeTo: .body)
        }
        return .system(size: diktStorrelse, weight: .light)
    }

    /// Mindre variant, f.eks. første linje i listen.
    static var diktListe: Font {
        if UIFont(name: diktFont, size: 17) != nil {
            return .custom(diktFont, size: 17, relativeTo: .body)
        }
        return .system(size: 17, weight: .light)
    }

    // MARK: UIKit (skrivefeltet)

    static var diktUIFont: UIFont {
        let basis = UIFont(name: diktFont, size: diktStorrelse)
            ?? .systemFont(ofSize: diktStorrelse, weight: .light)
        return UIFontMetrics(forTextStyle: .body).scaledFont(for: basis)
    }

    /// Attributter for tekst i skrivefeltet: font, blekkfarge og linjeavstand.
    static var skriveAttributter: [NSAttributedString.Key: Any] {
        let avsnitt = NSMutableParagraphStyle()
        avsnitt.lineSpacing = linjeavstand
        return [
            .font: diktUIFont,
            .foregroundColor: UIColor(named: "Blekk") ?? .label,
            .paragraphStyle: avsnitt
        ]
    }

    // MARK: Samlingens stil

    /// Font for en stil-nøkkel fra `Stilvalg.fonter`.
    static func font(_ nøkkel: String?, størrelse: CGFloat) -> Font {
        switch nøkkel {
        case "jost":
            return UIFont(name: diktFontHalvfet, size: størrelse) != nil
                ? .custom(diktFontHalvfet, fixedSize: størrelse) : .system(size: størrelse)
        case "serif":
            return .system(size: størrelse, design: .serif)
        case "system":
            return .system(size: størrelse)
        default:
            return UIFont(name: diktFont, size: størrelse) != nil
                ? .custom(diktFont, fixedSize: størrelse) : .system(size: størrelse, weight: .light)
        }
    }

    /// Luftig tittel for samlinger og omslag (små bokstaver, ca. 0,32 em sperring).
    static func omslagTittel(størrelse: CGFloat) -> Font {
        UIFont(name: diktFont, size: størrelse) != nil
            ? .custom(diktFont, fixedSize: størrelse) : .system(size: størrelse, weight: .light)
    }
}

extension Color {
    /// "#RRGGBB" → Color. nil hvis teksten ikke er en farge.
    init?(hex: String?) {
        guard let (r, g, b) = Stilvalg.rgb(hex) else { return nil }
        self.init(red: r, green: g, blue: b)
    }
}
