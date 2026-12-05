import Foundation
import SwiftData
import os

/// Gjør SsskareKit tilgjengelig i hele appen (og i testene via @testable import ssskare).
@_exported import SsskareKit

/// Setter opp SwiftData med CloudKit-synk og repository-laget.
@MainActor
final class Lagring {

    static let iCloudContainer = "iCloud.no.ssskare.app"
    static let skjema = Schema([Dikt.self, Samling.self, Plassering.self, Versjon.self, Stil.self])

    let container: ModelContainer
    let repo: SwiftDataDiktRepository

    init() {
        container = Lagring.lagContainer()
        repo = SwiftDataDiktRepository(context: container.mainContext)
    }

    /// iCloud-synk når det er satt opp; ellers lokal lagring på enheten, så appen
    /// fungerer også før iCloud-capability er lagt inn i Xcode.
    static func lagContainer() -> ModelContainer {
        let logg = Logger(subsystem: "no.ssskare.app", category: "Lagring")
        do {
            let medICloud = ModelConfiguration(schema: skjema, cloudKitDatabase: .private(iCloudContainer))
            return try ModelContainer(for: skjema, configurations: medICloud)
        } catch {
            logg.error("Fikk ikke startet iCloud-synk, bruker lokal lagring: \(error)")
        }
        do {
            let lokal = ModelConfiguration(schema: skjema, cloudKitDatabase: .none)
            return try ModelContainer(for: skjema, configurations: lokal)
        } catch {
            fatalError("Kunne ikke åpne lagringen: \(error)")
        }
    }

    /// I minnet, uten synk. Til tester og previews.
    static func minneContainer() throws -> ModelContainer {
        let config = ModelConfiguration(schema: skjema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        return try ModelContainer(for: skjema, configurations: config)
    }
}
