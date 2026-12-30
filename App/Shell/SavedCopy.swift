import SwiftUI
import UniformTypeIdentifiers

/// Everything the person saved, as one text file.
nonisolated struct SavedCopy: FileDocument {
    static let readableContentTypes = [UTType.plainText]

    let title: String
    let text: String

    init(title: String, sections: [(title: String, lines: [String])]) {
        self.title = title
        let parts = sections.filter { !$0.lines.isEmpty }.map { "\($0.title)\n\n" + $0.lines.joined(separator: "\n") }
        text = ([title] + parts).joined(separator: "\n\n") + "\n"
    }

    /// The app only writes these.
    init(configuration _: ReadConfiguration) throws {
        throw CocoaError(.featureUnsupported)
    }

    func fileWrapper(configuration _: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
