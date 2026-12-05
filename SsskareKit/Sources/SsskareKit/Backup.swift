import Foundation

// Backup-formatet («Eksporter alt»). Samme oppbygning som importformatet, men
// med "format": "ssskare-backup" og alle feltene, slik at alt kan gjenopprettes
// nøyaktig. Disse verdi-typene er også det repository-laget snakker i, så resten
// av appen ikke trenger å vite at dataene ligger i SwiftData.

public enum DiktStatus: String, Codable, Sendable, CaseIterable {
    case utkast, ferdig
}

public enum DiktKilde: String, Codable, Sendable, CaseIterable {
    case skrevet
    case limtInn = "limt-inn"
    case chatgpt
    case `import`
}

public struct VersjonData: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var tekst: String
    public var tidspunkt: Date

    public init(id: UUID = UUID(), tekst: String, tidspunkt: Date) {
        self.id = id; self.tekst = tekst; self.tidspunkt = tidspunkt
    }
}

public struct DiktData: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var tittel: String?
    /// Teksten nøyaktig slik den kom inn (feltet heter `original` i SwiftData).
    public var tekst: String
    public var opprettet: Date
    public var endret: Date
    public var datoUkjent: Bool
    public var tagger: [String]
    public var status: DiktStatus
    public var kilde: DiktKilde
    public var slettet: Bool
    public var slettetDato: Date?
    public var favoritt: Bool
    /// Tidligere versjoner, eldste først.
    public var versjoner: [VersjonData]

    public init(id: UUID = UUID(), tittel: String? = nil, tekst: String, opprettet: Date, endret: Date? = nil,
                datoUkjent: Bool = false, tagger: [String] = [], status: DiktStatus = .utkast,
                kilde: DiktKilde = .skrevet, slettet: Bool = false, slettetDato: Date? = nil,
                favoritt: Bool = false, versjoner: [VersjonData] = []) {
        self.id = id; self.tittel = tittel; self.tekst = tekst; self.opprettet = opprettet
        self.endret = endret ?? opprettet; self.datoUkjent = datoUkjent; self.tagger = tagger
        self.status = status; self.kilde = kilde; self.slettet = slettet; self.slettetDato = slettetDato
        self.favoritt = favoritt; self.versjoner = versjoner
    }

    enum CodingKeys: String, CodingKey {
        case id, tittel, tekst, opprettet, endret, datoUkjent, tagger, status, kilde
        case slettet, slettetDato, favoritt, versjoner
    }

    /// Felter som er lagt til etter første versjon av formatet er valgfrie ved
    /// lesing, så eldre backuper fortsatt kan gjenopprettes.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        tittel = try c.decodeIfPresent(String.self, forKey: .tittel)
        tekst = try c.decode(String.self, forKey: .tekst)
        opprettet = try c.decode(Date.self, forKey: .opprettet)
        endret = try c.decodeIfPresent(Date.self, forKey: .endret) ?? opprettet
        datoUkjent = try c.decodeIfPresent(Bool.self, forKey: .datoUkjent) ?? false
        tagger = try c.decodeIfPresent([String].self, forKey: .tagger) ?? []
        status = try c.decodeIfPresent(DiktStatus.self, forKey: .status) ?? .utkast
        kilde = try c.decodeIfPresent(DiktKilde.self, forKey: .kilde) ?? .import
        slettet = try c.decodeIfPresent(Bool.self, forKey: .slettet) ?? false
        slettetDato = try c.decodeIfPresent(Date.self, forKey: .slettetDato)
        favoritt = try c.decodeIfPresent(Bool.self, forKey: .favoritt) ?? false
        versjoner = try c.decodeIfPresent([VersjonData].self, forKey: .versjoner) ?? []
    }
}

public struct OmslagData: Codable, Equatable, Sendable {
    public var tittel: String?
    /// Farge som hex, f.eks. "#F6F5F1".
    public var farge: String?

    public init(tittel: String? = nil, farge: String? = nil) {
        self.tittel = tittel; self.farge = farge
    }
}

public struct SamlingData: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var navn: String
    public var undertittel: String?
    public var beskrivelse: String?
    public var opprettet: Date
    public var stilId: UUID?
    public var omslag: OmslagData?
    /// Diktene i samlingen, i rekkefølge.
    public var dikt: [UUID]

    public init(id: UUID = UUID(), navn: String, undertittel: String? = nil, beskrivelse: String? = nil,
                opprettet: Date, stilId: UUID? = nil, omslag: OmslagData? = nil, dikt: [UUID] = []) {
        self.id = id; self.navn = navn; self.undertittel = undertittel; self.beskrivelse = beskrivelse
        self.opprettet = opprettet; self.stilId = stilId; self.omslag = omslag; self.dikt = dikt
    }
}

public struct StilData: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var navn: String
    public var font: String?
    public var storrelse: Double?
    public var linjeavstand: Double?
    /// "venstre", "midt" eller "hoyre"
    public var justering: String?
    public var tekstfarge: String?
    public var bakgrunnsfarge: String?
    /// f.eks. "A5", "kvadrat", "4:5"
    public var papirformat: String?
    public var marger: Double?

    public init(id: UUID = UUID(), navn: String, font: String? = nil, storrelse: Double? = nil,
                linjeavstand: Double? = nil, justering: String? = nil, tekstfarge: String? = nil,
                bakgrunnsfarge: String? = nil, papirformat: String? = nil, marger: Double? = nil) {
        self.id = id; self.navn = navn; self.font = font; self.storrelse = storrelse
        self.linjeavstand = linjeavstand; self.justering = justering; self.tekstfarge = tekstfarge
        self.bakgrunnsfarge = bakgrunnsfarge; self.papirformat = papirformat; self.marger = marger
    }
}

public struct Backup: Codable, Equatable, Sendable {
    public static let formatNavn = "ssskare-backup"
    public static let gjeldendeFormatversjon = 1

    public var format: String
    public var formatversjon: Int
    public var eksportert: Date
    public var dikt: [DiktData]
    public var samlinger: [SamlingData]
    public var stiler: [StilData]

    public init(eksportert: Date, dikt: [DiktData], samlinger: [SamlingData] = [], stiler: [StilData] = []) {
        self.format = Backup.formatNavn
        self.formatversjon = Backup.gjeldendeFormatversjon
        self.eksportert = eksportert
        self.dikt = dikt
        self.samlinger = samlinger
        self.stiler = stiler
    }

    /// Samme innhold gir alltid nøyaktig samme fil (stabil rekkefølge).
    public func sortert() -> Backup {
        var b = self
        b.dikt = dikt.map { d in
            var d = d
            d.versjoner.sort { ($0.tidspunkt, $0.id.uuidString) < ($1.tidspunkt, $1.id.uuidString) }
            return d
        }.sorted { ($0.opprettet, $0.id.uuidString) < ($1.opprettet, $1.id.uuidString) }
        b.samlinger.sort { ($0.opprettet, $0.id.uuidString) < ($1.opprettet, $1.id.uuidString) }
        b.stiler.sort { ($0.navn, $0.id.uuidString) < ($1.navn, $1.id.uuidString) }
        return b
    }
}

public enum BackupFeil: Error, Equatable, Sendable, CustomStringConvertible {
    case ikkeBackup
    case nyereFormat(Int)
    case ugyldig(String)

    public var description: String {
        switch self {
        case .ikkeBackup: "Filen er ikke en ssskare-backup."
        case .nyereFormat(let v): "Backupen er laget med en nyere versjon av appen (format \(v)). Oppdater appen først."
        case .ugyldig(let m): "Backupen kunne ikke leses: \(m)"
        }
    }
}

/// Skriver og leser backup-filer.
public enum BackupKoder {

    public static func koder() -> JSONEncoder {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        e.dateEncodingStrategy = .custom { dato, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(Dato.iso(dato))
        }
        return e
    }

    public static func dekoder() -> JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            guard let dato = Dato.tolk(s)?.dato else {
                throw DecodingError.dataCorruptedError(in: c, debugDescription: "Ugyldig dato «\(s)»")
            }
            return dato
        }
        return d
    }

    /// Filnavn som "ssskare-backup-2026-12-05.json".
    public static func filnavn(_ dato: Date, tidssone: TimeZone = .current) -> String {
        var kal = Calendar(identifier: .gregorian)
        kal.timeZone = tidssone
        let k = kal.dateComponents([.year, .month, .day], from: dato)
        func to(_ n: Int?) -> String { let v = n ?? 0; return v < 10 ? "0\(v)" : "\(v)" }
        return "ssskare-backup-\(k.year ?? 0)-\(to(k.month))-\(to(k.day)).json"
    }

    public static func skriv(_ backup: Backup) throws -> Data {
        try koder().encode(backup.sortert())
    }

    public static func les(_ data: Data) throws -> Backup {
        let backup: Backup
        do {
            backup = try dekoder().decode(Backup.self, from: data)
        } catch let feil as DecodingError {
            throw BackupFeil.ugyldig(String(describing: feil))
        }
        guard backup.format == Backup.formatNavn else { throw BackupFeil.ikkeBackup }
        guard backup.formatversjon <= Backup.gjeldendeFormatversjon else {
            throw BackupFeil.nyereFormat(backup.formatversjon)
        }
        return backup
    }
}
