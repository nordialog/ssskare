import Foundation

/// Rekkefølge i samlinger.
public enum Rekkefølge {
    /// Flytter elementene på `fra` slik at de havner foran indeksen `til`
    /// (samme betydning som SwiftUI sin onMove).
    public static func flytt<T>(_ liste: [T], fra: IndexSet, til: Int) -> [T] {
        let flyttes = fra.sorted().map { liste[$0] }
        var resten: [T] = []
        var nyTil = til
        for (i, e) in liste.enumerated() {
            if fra.contains(i) {
                if i < til { nyTil -= 1 }
            } else {
                resten.append(e)
            }
        }
        resten.insert(contentsOf: flyttes, at: min(max(nyTil, 0), resten.count))
        return resten
    }

    /// Ny rekkefølge der bare id-er som allerede finnes, beholdes; id-er som
    /// mangler i `ønsket`, legges sist i sin gamle rekkefølge (ingenting går tapt).
    public static func ny(gammel: [UUID], ønsket: [UUID]) -> [UUID] {
        let finnes = Set(gammel)
        var sett: Set<UUID> = []
        var ut = ønsket.filter { finnes.contains($0) && sett.insert($0).inserted }
        ut += gammel.filter { !sett.contains($0) }
        return ut
    }
}

/// Valgene for en samlings utseende i v1. Lagres som tekst i StilData, så
/// formatet tåler flere valg senere.
public enum Stilvalg {

    public struct Valg: Identifiable, Hashable, Sendable {
        public let id: String
        public let navn: String
    }

    public static let fonter: [Valg] = [
        .init(id: "system", navn: "System (SF)"),
        .init(id: "system-lett", navn: "System lett"),
        .init(id: "helvetica", navn: "Helvetica Neue"),
        .init(id: "jost-light", navn: "Jost lett"),
        .init(id: "jost", navn: "Jost"),
        .init(id: "serif", navn: "Serif")
    ]

    public static let papirformater: [Valg] = [
        .init(id: "A5", navn: "A5"),
        .init(id: "kvadrat", navn: "Kvadrat"),
        .init(id: "4:5", navn: "4:5 (Instagram)")
    ]

    /// Formater for bildedeling (1080 px brede).
    public static let bildeformater: [Valg] = [
        .init(id: "4:5", navn: "4:5 – innlegg"),
        .init(id: "kvadrat", navn: "1:1 – kvadrat"),
        .init(id: "9:16", navn: "9:16 – story")
    ]

    /// Papirfarger (hex). Tekstfargen velges automatisk ut fra papiret.
    public static let papirfarger: [Valg] = [
        .init(id: "#F6F5F1", navn: "Papirhvit"),
        .init(id: "#EFE8DA", navn: "Krem"),
        .init(id: "#E4E2DC", navn: "Grå"),
        .init(id: "#1C1C1A", navn: "Natt")
    ]

    public static let omslagsfarger: [Valg] = [
        .init(id: "#D9D4C7", navn: "Sand"),
        .init(id: "#B9C0B5", navn: "Salvie"),
        .init(id: "#C9B8B0", navn: "Leire"),
        .init(id: "#9AA3AB", navn: "Skifer"),
        .init(id: "#3C3B38", navn: "Kull"),
        .init(id: "#F6F5F1", navn: "Papir")
    ]

    public static let standard = StilData(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!,
                                          navn: "Standard", font: "system", storrelse: 19,
                                          linjeavstand: 7, justering: "venstre", tekstfarge: nil,
                                          bakgrunnsfarge: "#F6F5F1", papirformat: "A5", marger: 32)

    /// Høyde/bredde for papirformatet.
    public static func forhold(_ papirformat: String?) -> Double {
        switch papirformat {
        case "kvadrat": 1
        case "4:5": 5.0 / 4.0
        case "9:16": 16.0 / 9.0
        default: 210.0 / 148.0 // A5
        }
    }

    /// Mørk tekst på lyst papir, lys tekst på mørkt.
    public static func tekstfarge(påPapir hex: String?) -> String {
        erMørk(hex) ? "#ECEAE4" : "#2B2B29"
    }

    public static func erMørk(_ hex: String?) -> Bool {
        guard let (r, g, b) = rgb(hex) else { return false }
        return 0.2126 * r + 0.7152 * g + 0.0722 * b < 0.5
    }

    /// "#RRGGBB" → komponenter 0...1
    public static func rgb(_ hex: String?) -> (Double, Double, Double)? {
        guard var h = hex?.trimmingCharacters(in: .whitespaces) else { return nil }
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return (Double((v >> 16) & 0xFF) / 255, Double((v >> 8) & 0xFF) / 255, Double(v & 0xFF) / 255)
    }
}
