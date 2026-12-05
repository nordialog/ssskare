import Foundation
import SwiftData
import SsskareKit

// SwiftData-modellene. Reglene for CloudKit-synk:
// - ingen @Attribute(.unique)
// - alle felter har standardverdi eller er optional
// - alle relasjoner er optional, med inverse på én side
// - feltnavn bare med a–z (CloudKit liker ikke æøå i feltnavn)
//
// Resten av appen bruker helst repository-laget (DiktRepository) og verdi-typene
// i SsskareKit (DiktData osv.) i stedet for disse klassene direkte.

@Model
final class Dikt {
    var id: UUID = UUID()
    /// Teksten nøyaktig som den kom inn. Endres bare når Linda redigerer.
    var original: String = ""
    /// NFC, små bokstaver, uten ekstra luft. Kun søk og duplikatsjekk – aldri visning.
    var normalisert: String = ""
    var tittel: String?
    var opprettet: Date = Date.now
    var endret: Date = Date.now
    /// true ved import uten dato (da er `opprettet` importtidspunktet).
    var datoUkjent: Bool = false
    var tagger: [String] = []
    var statusVerdi: String = DiktStatus.utkast.rawValue
    var kildeVerdi: String = DiktKilde.skrevet.rawValue
    /// Myk sletting (papirkurv).
    var slettet: Bool = false
    var slettetDato: Date?
    var favoritt: Bool = false

    @Relationship(deleteRule: .cascade, inverse: \Versjon.dikt)
    var versjoner: [Versjon]? = []

    @Relationship(deleteRule: .cascade, inverse: \Plassering.dikt)
    var plasseringer: [Plassering]? = []

    init(id: UUID = UUID(), original: String, opprettet: Date, kilde: DiktKilde) {
        self.id = id
        self.original = original
        self.normalisert = Tekst.normalisert(original)
        self.opprettet = opprettet
        self.endret = opprettet
        self.kildeVerdi = kilde.rawValue
    }

    var status: DiktStatus {
        get { DiktStatus(rawValue: statusVerdi) ?? .utkast }
        set { statusVerdi = newValue.rawValue }
    }

    var kilde: DiktKilde {
        get { DiktKilde(rawValue: kildeVerdi) ?? .skrevet }
        set { kildeVerdi = newValue.rawValue }
    }

    /// Setter teksten og holder `normalisert` i takt.
    func settTekst(_ tekst: String) {
        original = tekst
        normalisert = Tekst.normalisert(tekst)
    }
}

/// En samling («bok»). Rekkefølgen ligger i `Plassering`, fordi SwiftData med
/// CloudKit ikke bevarer rekkefølgen i lister av relasjoner.
@Model
final class Samling {
    var id: UUID = UUID()
    var navn: String = ""
    var undertittel: String?
    var beskrivelse: String?
    var opprettet: Date = Date.now
    var omslagTittel: String?
    /// Hex, f.eks. "#F6F5F1"
    var omslagFarge: String?

    /// Samlingens utseende, som diktene i den arver.
    var stil: Stil?

    @Relationship(deleteRule: .cascade, inverse: \Plassering.samling)
    var plasseringer: [Plassering]? = []

    init(id: UUID = UUID(), navn: String, opprettet: Date = .now) {
        self.id = id
        self.navn = navn
        self.opprettet = opprettet
    }

    /// Diktene i rekkefølge.
    var diktIRekkefolge: [Dikt] {
        (plasseringer ?? []).sorted { $0.posisjon < $1.posisjon }.compactMap(\.dikt)
    }
}

/// Koblingsmodell: et dikt på en bestemt plass i en samling.
/// Et dikt kan ligge i flere samlinger med ulik plass.
@Model
final class Plassering {
    var id: UUID = UUID()
    /// Double, så et dikt kan flyttes mellom to andre uten å renummerere alt.
    var posisjon: Double = 0
    var samling: Samling?
    var dikt: Dikt?

    init(samling: Samling, dikt: Dikt, posisjon: Double) {
        self.samling = samling
        self.dikt = dikt
        self.posisjon = posisjon
    }
}

/// En tidligere versjon av et dikt («ingenting går tapt»).
@Model
final class Versjon {
    var id: UUID = UUID()
    var tekst: String = ""
    var tidspunkt: Date = Date.now
    var dikt: Dikt?

    init(id: UUID = UUID(), tekst: String, tidspunkt: Date) {
        self.id = id
        self.tekst = tekst
        self.tidspunkt = tidspunkt
    }
}

/// Utseende. Enkel i v1 (for samlinger), utvides i v2.
@Model
final class Stil {
    var id: UUID = UUID()
    var navn: String = ""
    var font: String?
    var storrelse: Double?
    var linjeavstand: Double?
    /// "venstre", "midt" eller "hoyre"
    var justering: String?
    var tekstfarge: String?
    var bakgrunnsfarge: String?
    var papirformat: String?
    var marger: Double?

    @Relationship(deleteRule: .nullify, inverse: \Samling.stil)
    var samlinger: [Samling]? = []

    init(id: UUID = UUID(), navn: String) {
        self.id = id
        self.navn = navn
    }
}
