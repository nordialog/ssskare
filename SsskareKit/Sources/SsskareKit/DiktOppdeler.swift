import Foundation

/// Deler en innlimt tekst i flere dikt. Dikt skilles med en linje som bare
/// inneholder `§§§` (mellomrom/tab rundt tegnene tillates).
///
/// Regler:
/// - Uten skillelinje: hele teksten er ett dikt, helt urørt (bortsett fra \r\n → \n).
/// - Med skillelinjer: tomme linjer helt først og helt sist i hvert dikt fjernes
///   (det er luft rundt skillet, ikke en del av diktet). Innrykk, linjeskift og
///   tomme linjer INNI diktet beholdes. Biter som bare er luft hoppes over.
public enum DiktOppdeler {

    public static let skille = "§§§"

    public static func del(_ råtekst: String) -> [String] {
        let tekst = Tekst.vedImport(råtekst)
        let linjer = tekst.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

        guard linjer.contains(where: erSkillelinje) else {
            return erBareLuft(tekst) ? [] : [tekst]
        }

        var dikt: [String] = []
        var gjeldende: [String] = []

        func avslutt() {
            var biter = gjeldende
            while let første = biter.first, erBareLuft(første) { biter.removeFirst() }
            while let siste = biter.last, erBareLuft(siste) { biter.removeLast() }
            if !biter.isEmpty { dikt.append(biter.joined(separator: "\n")) }
            gjeldende = []
        }

        for linje in linjer {
            if erSkillelinje(linje) { avslutt() } else { gjeldende.append(linje) }
        }
        avslutt()
        return dikt
    }

    static func erSkillelinje(_ linje: String) -> Bool {
        linje.trimmingCharacters(in: [" ", "\t"]) == skille
    }

    static func erBareLuft(_ s: String) -> Bool {
        s.allSatisfy { $0.isWhitespace || $0.isNewline }
    }
}
