import Foundation

/// En tolket JSON-verdi.
public indirect enum JSONVerdi: Equatable, Sendable {
    case objekt([String: JSONVerdi])
    case liste([JSONVerdi])
    case tekst(String)
    case tall(Double)
    case bool(Bool)
    case null

    public subscript(nøkkel: String) -> JSONVerdi? {
        if case .objekt(let o) = self { return o[nøkkel] }
        return nil
    }

    public var somTekst: String? {
        if case .tekst(let s) = self { return s }
        return nil
    }
}

/// Feil i JSON, med linje og kolonne (begge fra 1) så Linda kan finne den.
public struct JSONFeil: Error, Equatable, Sendable, CustomStringConvertible {
    public let linje: Int
    public let kolonne: Int
    public let melding: String

    public var description: String {
        "Feil i JSON på linje \(linje), kolonne \(kolonne): \(melding)"
    }
}

/// En liten, streng JSON-leser som gir forståelige feilmeldinger med
/// linjenummer på alle plattformer, og som aldri endrer tegn i tekstene.
///
/// Ett bevisst avvik fra standarden: rå linjeskift og tabulatorer inni en
/// tekststreng godtas (ChatGPT lager det iblant). Tegnene beholdes som de er.
public struct JSONLeser {

    private let bytes: [UInt8]
    private var pos = 0

    public static func les(_ tekst: String) throws(JSONFeil) -> JSONVerdi {
        var leser = JSONLeser(bytes: Array(tekst.utf8))
        return try leser.lesDokument()
    }

    public static func les(_ data: Data) throws(JSONFeil) -> JSONVerdi {
        var leser = JSONLeser(bytes: Array(data))
        return try leser.lesDokument()
    }

    private init(bytes: [UInt8]) {
        self.bytes = bytes
        // Hopp over UTF-8 BOM.
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { pos = 3 }
    }

    // MARK: - Dokument

    private mutating func lesDokument() throws(JSONFeil) -> JSONVerdi {
        hoppOverLuft()
        guard pos < bytes.count else { throw feil("Teksten er tom – forventet { eller [") }
        let verdi = try lesVerdi()
        hoppOverLuft()
        if pos < bytes.count { throw feil("Uventet tekst etter slutten av JSON-en") }
        return verdi
    }

    private mutating func lesVerdi() throws(JSONFeil) -> JSONVerdi {
        hoppOverLuft()
        guard let b = nå else { throw feil("JSON-en slutter for tidlig") }
        switch b {
        case UInt8(ascii: "{"): return try lesObjekt()
        case UInt8(ascii: "["): return try lesListe()
        case UInt8(ascii: "\""): return .tekst(try lesStreng())
        case UInt8(ascii: "t"): try forvent("true"); return .bool(true)
        case UInt8(ascii: "f"): try forvent("false"); return .bool(false)
        case UInt8(ascii: "n"): try forvent("null"); return .null
        case UInt8(ascii: "-"), UInt8(ascii: "0")...UInt8(ascii: "9"): return try lesTall()
        case 0xE2 where erTypografiskAnførsel:
            throw feil("Typografisk anførselstegn (“ eller ”) der JSON krever vanlig \" – kopier JSON-en med Kopier-knappen på kodeblokken")
        default:
            throw feil("Uventet tegn «\(tegnHer)»")
        }
    }

    private mutating func lesObjekt() throws(JSONFeil) -> JSONVerdi {
        pos += 1 // {
        var objekt: [String: JSONVerdi] = [:]
        hoppOverLuft()
        if nå == UInt8(ascii: "}") { pos += 1; return .objekt(objekt) }
        while true {
            hoppOverLuft()
            guard nå == UInt8(ascii: "\"") else {
                if erTypografiskAnførsel {
                    throw feil("Typografisk anførselstegn (“ eller ”) der JSON krever vanlig \"")
                }
                throw feil("Forventet feltnavn i anførselstegn")
            }
            let nøkkel = try lesStreng()
            hoppOverLuft()
            guard nå == UInt8(ascii: ":") else { throw feil("Forventet : etter «\(nøkkel)»") }
            pos += 1
            objekt[nøkkel] = try lesVerdi()
            hoppOverLuft()
            switch nå {
            case UInt8(ascii: ","): pos += 1
            case UInt8(ascii: "}"): pos += 1; return .objekt(objekt)
            case nil: throw feil("JSON-en slutter før objektet er lukket med }")
            default: throw feil("Forventet , eller } – mangler det et komma?")
            }
        }
    }

    private mutating func lesListe() throws(JSONFeil) -> JSONVerdi {
        pos += 1 // [
        var liste: [JSONVerdi] = []
        hoppOverLuft()
        if nå == UInt8(ascii: "]") { pos += 1; return .liste(liste) }
        while true {
            liste.append(try lesVerdi())
            hoppOverLuft()
            switch nå {
            case UInt8(ascii: ","): pos += 1
            case UInt8(ascii: "]"): pos += 1; return .liste(liste)
            case nil: throw feil("JSON-en slutter før listen er lukket med ]")
            default: throw feil("Forventet , eller ] – mangler det et komma?")
            }
        }
    }

    private mutating func lesStreng() throws(JSONFeil) -> String {
        let start = pos
        pos += 1 // "
        var ut: [UInt8] = []
        while true {
            guard let b = nå else {
                pos = start
                throw feil("Teksten som starter her mangler avsluttende \"")
            }
            switch b {
            case UInt8(ascii: "\""):
                pos += 1
                guard let s = String(validating: ut, as: UTF8.self) else {
                    pos = start
                    throw feil("Teksten inneholder ugyldige tegn (ikke UTF-8)")
                }
                return s
            case UInt8(ascii: "\\"):
                pos += 1
                guard let e = nå else { throw feil("JSON-en slutter midt i en \\-kode") }
                pos += 1
                switch e {
                case UInt8(ascii: "\""): ut.append(UInt8(ascii: "\""))
                case UInt8(ascii: "\\"): ut.append(UInt8(ascii: "\\"))
                case UInt8(ascii: "/"): ut.append(UInt8(ascii: "/"))
                case UInt8(ascii: "b"): ut.append(0x08)
                case UInt8(ascii: "f"): ut.append(0x0C)
                case UInt8(ascii: "n"): ut.append(0x0A)
                case UInt8(ascii: "r"): ut.append(0x0D)
                case UInt8(ascii: "t"): ut.append(0x09)
                case UInt8(ascii: "u"):
                    let skalar = try lesUnicodeEscape()
                    ut.append(contentsOf: Array(String(Character(skalar)).utf8))
                default:
                    pos -= 1
                    throw feil("Ukjent \\-kode «\\\(String(decoding: [e], as: UTF8.self))»")
                }
            case 0x0A, 0x0D, 0x09:
                // Rå linjeskift/tab: godtas og beholdes (se typebeskrivelsen).
                ut.append(b); pos += 1
            case 0x00..<0x20:
                throw feil("Ugyldig kontrolltegn inni tekst")
            default:
                ut.append(b); pos += 1
            }
        }
    }

    private mutating func lesUnicodeEscape() throws(JSONFeil) -> Unicode.Scalar {
        let høy = try lesFireHex()
        if (0xD800...0xDBFF).contains(høy) {
            guard nå == UInt8(ascii: "\\"), pos + 1 < bytes.count, bytes[pos + 1] == UInt8(ascii: "u") else {
                throw feil("Halvt surrogatpar i \\u-kode")
            }
            pos += 2
            let lav = try lesFireHex()
            guard (0xDC00...0xDFFF).contains(lav) else { throw feil("Ugyldig surrogatpar i \\u-kode") }
            let verdi = 0x10000 + ((høy - 0xD800) << 10) + (lav - 0xDC00)
            guard let s = Unicode.Scalar(verdi) else { throw feil("Ugyldig \\u-kode") }
            return s
        }
        guard let s = Unicode.Scalar(høy) else { throw feil("Ugyldig \\u-kode") }
        return s
    }

    private mutating func lesFireHex() throws(JSONFeil) -> UInt32 {
        guard pos + 4 <= bytes.count else { throw feil("\\u må følges av fire heksadesimale tegn") }
        var verdi: UInt32 = 0
        for _ in 0..<4 {
            let b = bytes[pos]
            let siffer: UInt32
            switch b {
            case UInt8(ascii: "0")...UInt8(ascii: "9"): siffer = UInt32(b - UInt8(ascii: "0"))
            case UInt8(ascii: "a")...UInt8(ascii: "f"): siffer = UInt32(b - UInt8(ascii: "a") + 10)
            case UInt8(ascii: "A")...UInt8(ascii: "F"): siffer = UInt32(b - UInt8(ascii: "A") + 10)
            default: throw feil("\\u må følges av fire heksadesimale tegn")
            }
            verdi = verdi * 16 + siffer
            pos += 1
        }
        return verdi
    }

    private mutating func lesTall() throws(JSONFeil) -> JSONVerdi {
        let start = pos
        while let b = nå, b == UInt8(ascii: "-") || b == UInt8(ascii: "+") || b == UInt8(ascii: ".")
                || b == UInt8(ascii: "e") || b == UInt8(ascii: "E")
                || (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(b) {
            pos += 1
        }
        let tekst = String(decoding: bytes[start..<pos], as: UTF8.self)
        guard let tall = Double(tekst) else {
            pos = start
            throw feil("Ugyldig tall «\(tekst)»")
        }
        return .tall(tall)
    }

    private mutating func forvent(_ ord: String) throws(JSONFeil) {
        let ordBytes = Array(ord.utf8)
        guard bytes.count - pos >= ordBytes.count,
              Array(bytes[pos..<pos + ordBytes.count]) == ordBytes else {
            throw feil("Uventet tegn «\(tegnHer)» – mente du \(ord)?")
        }
        pos += ordBytes.count
    }

    // MARK: - Hjelpere

    private var nå: UInt8? { pos < bytes.count ? bytes[pos] : nil }

    private mutating func hoppOverLuft() {
        while let b = nå, b == 0x20 || b == 0x0A || b == 0x0D || b == 0x09 { pos += 1 }
    }

    /// “ (E2 80 9C) eller ” (E2 80 9D)
    private var erTypografiskAnførsel: Bool {
        pos + 2 < bytes.count && bytes[pos] == 0xE2 && bytes[pos + 1] == 0x80
            && (bytes[pos + 2] == 0x9C || bytes[pos + 2] == 0x9D)
    }

    private var tegnHer: String {
        let slutt = bytes[pos...].prefix(4)
        return String(decoding: slutt, as: UTF8.self).first.map(String.init) ?? "?"
    }

    /// Lager feil med linje/kolonne for nåværende posisjon. Kolonnen telles i tegn.
    private func feil(_ melding: String) -> JSONFeil {
        var linje = 1
        var linjestart = 0
        let slutt = min(pos, bytes.count)
        for i in 0..<slutt where bytes[i] == 0x0A {
            linje += 1
            linjestart = i + 1
        }
        let kolonne = String(decoding: bytes[linjestart..<slutt], as: UTF8.self).count + 1
        return JSONFeil(linje: linje, kolonne: kolonne, melding: melding)
    }
}
