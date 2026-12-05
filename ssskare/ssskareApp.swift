import SwiftUI
import SwiftData

@main
struct ssskareApp: App {
    private let lagring = Lagring()

    var body: some Scene {
        WindowGroup {
            SkriveVisning(repo: lagring.repo)
        }
        .modelContainer(lagring.container)
    }
}
