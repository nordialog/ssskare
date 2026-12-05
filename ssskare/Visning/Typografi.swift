import SwiftUI
import UIKit

/// All typografi for diktene på ett sted, så den senere kan bli et valg per samling (Stil).
///
/// Standard er systemfonten (SF Pro, Regular) – en nøytral grotesk i familie med
/// Helvetica og Arial, og ingenting å installere. Jost (logo-fonten) ligger i
/// `Fonter/` og kan velges i samlingenes utseende. Lisens: Fonter/Jost-OFL.txt.
enum Typografi {

    /// PostScript-navn på fontene i Fonter/ (brukes for logo, omslag og som valg).
    static let jostLett = "JostRoman-Light"
    static let jost = "JostRoman-Regular"

    static let diktStorrelse: CGFloat = 19
    /// Ekstra luft mellom linjene, i punkter.
    static let linjeavstand: CGFloat = 7

    // MARK: SwiftUI

    /// Til lesevisning, lister og forhåndsvisning. Skalerer med Dynamisk tekst.
    static var dikt: Font { .system(size: diktStorrelse, weight: .regular) }

    /// Mindre variant, f.eks. første linje i listen.
    static var diktListe: Font { .system(size: 17, weight: .regular) }

    // MARK: UIKit (skrivefeltet)

    static var diktUIFont: UIFont {
        UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: diktStorrelse, weight: .regular))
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
        case "helvetica":
            return .custom("HelveticaNeue", fixedSize: størrelse)
        case "jost-light":
            return UIFont(name: jostLett, size: størrelse) != nil
                ? .custom(jostLett, fixedSize: størrelse) : .system(size: størrelse, weight: .light)
        case "jost":
            return UIFont(name: jost, size: størrelse) != nil
                ? .custom(jost, fixedSize: størrelse) : .system(size: størrelse)
        case "serif":
            return .system(size: størrelse, design: .serif)
        case "system-lett":
            return .system(size: størrelse, weight: .light)
        default: // "system"
            return .system(size: størrelse)
        }
    }

    /// Luftig tittel for samlinger og omslag (Jost, små bokstaver, ca. 0,32 em sperring).
    static func omslagTittel(størrelse: CGFloat) -> Font {
        UIFont(name: jostLett, size: størrelse) != nil
            ? .custom(jostLett, fixedSize: størrelse) : .system(size: størrelse, weight: .light)
    }
}

extension Color {
    /// "#RRGGBB" → Color. nil hvis teksten ikke er en farge.
    init?(hex: String?) {
        guard let (r, g, b) = Stilvalg.rgb(hex) else { return nil }
        self.init(red: r, green: g, blue: b)
    }
}
