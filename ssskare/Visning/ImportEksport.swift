import SwiftUI
import UniformTypeIdentifiers
import SsskareKit

/// Et innlest resultat (innliming eller fil) som skal forhåndsvises i LimInnArk.
struct InnlestResultat: Identifiable {
    let id = UUID()
    let resultat: LimInn.Resultat
}

/// Leser en fil fra Filer, AirDrop eller Del.
enum FilImport {
    static let typer: [UTType] = [.json, .plainText, .utf8PlainText, .text]

    static func les(_ url: URL) -> LimInn.Resultat? {
        let tilgang = url.startAccessingSecurityScopedResource()
        defer { if tilgang { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return LimInn.tolkFil(data)
    }
}

/// Backup-filen («Eksporter alt») for lagring i Filer.
struct BackupDokument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
