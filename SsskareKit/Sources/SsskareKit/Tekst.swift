import Foundation

/// Regler for tekst. «Linjeskift er hellige»: diktet lagres tegn for tegn slik
/// det kom inn. Den eneste endringen som noen gang gjøres ved import er at
/// Windows-linjeskift (\r\n) blir til \n.
public enum Tekst {

    /// Den eneste normaliseringen ved import: \r\n → \n.
    /// Alt annet (ensomme \r, tabulatorer, mellomrom på slutten av linjer,
    /// tomme linjer, typografiske tegn, NFC/NFD) beholdes urørt.
    ///
    /// Merk: Swift ser "\r\n" som ett tegn (Character), så vi går via
    /// Unicode-skalarer for å være helt sikre på hva som skjer.
    public static func vedImport(_ tekst: String) -> String {
        var ut = String.UnicodeScalarView()
        var forrigeVarCR = false
        for skalar in tekst.unicodeScalars {
            if forrigeVarCR {
                if skalar != "\n" { ut.append("\r") }
                forrigeVarCR = false
            }
            if skalar == "\r" {
                forrigeVarCR = true
            } else {
                ut.append(skalar)
            }
        }
        if forrigeVarCR { ut.append("\r") }
        return String(ut)
    }

    /// Søke- og duplikatnøkkel: NFC, små bokstaver, all luft slått sammen til
    /// ett mellomrom og trimmet. Brukes ALDRI til visning.
    public static func normalisert(_ tekst: String) -> String {
        let nfc = tekst.precomposedStringWithCanonicalMapping.lowercased()
        var ut = ""
        var iLuft = false
        for tegn in nfc {
            if tegn.isWhitespace || tegn.isNewline {
                iLuft = true
            } else {
                if iLuft && !ut.isEmpty { ut.append(" ") }
                iLuft = false
                ut.append(tegn)
            }
        }
        return ut
    }

    /// Ekte tegn-for-tegn-likhet. Swifts `==` på String regner «é» (NFC) og
    /// «e + ´» (NFD) som like; det gjør ikke denne.
    public static func erTegnForTegnLik(_ a: String, _ b: String) -> Bool {
        a.unicodeScalars.elementsEqual(b.unicodeScalars)
    }
}
