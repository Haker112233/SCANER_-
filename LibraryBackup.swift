import SwiftUI
import CryptoKit
import PDFKit
import UniformTypeIdentifiers

// Files/iCloud Drive directory snapshots are intentionally readable without NPS.
// No entitlement, third-party account or app-owned server is needed.
enum LibraryBackup {
    struct Entry: Codable {
        let name: String
        let sha256: Data
        let folder: String?
        let favorite: Bool
    }
    struct Manifest: Codable {
        let version: Int
        let entries: [Entry]
        let folders: [String]
    }
    struct Receipt {
        let name: String
        let entries: [Entry]
        let folders: [String]
    }
    static let indexName = "NPS-library.json"
    static let fm = FileManager.default

    static func digest(_ url: URL) throws -> Data {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        var hash = SHA256()
        while let block = try file.read(upToCount: 1024 * 1024), !block.isEmpty {
            hash.update(data: block)
        }
        return Data(hash.finalize())
    }

    static func make(at folder: URL, files: [URL], folders: LibraryFolders, favorites: Set<String>) throws -> Receipt {
        let name = "NPS-" + ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-") + "-" + String(UUID().uuidString.prefix(5))
        let destination = folder.appendingPathComponent(String(name), isDirectory: true)
        guard !files.isEmpty else { throw CocoaError(.fileNoSuchFile) }
        try fm.createDirectory(at: destination, withIntermediateDirectories: false)
        var entries = [Entry]()
        do {
            for (i, url) in files.enumerated() {
                let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard info.isRegularFile == true, info.isSymbolicLink != true else { throw CocoaError(.fileReadCorruptFile) }
                let target = destination.appendingPathComponent("\(i).pdf")
                let expected = try digest(url)
                try fm.copyItem(at: url, to: target)
                guard try digest(target) == expected else { throw CocoaError(.fileReadCorruptFile) }
                let key = url.lastPathComponent
                entries.append(Entry(name: key, sha256: expected, folder: folders.membership[key], favorite: favorites.contains(key)))
            }
            let manifest = Manifest(version: 1, entries: entries, folders: folders.names)
            try JSONEncoder().encode(manifest).write(to: destination.appendingPathComponent(indexName), options: .atomic)
            return Receipt(name: String(name), entries: entries, folders: folders.names)
        } catch {
            try? fm.removeItem(at: destination)
            throw error
        }
    }

    static func regular(_ url: URL) throws -> URL {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
        guard info.isRegularFile == true, info.isSymbolicLink != true else { throw CocoaError(.fileReadCorruptFile) }
        return url
    }

    static func restore(from folder: URL, into root: URL) throws -> Receipt {
        let index = try regular(folder.appendingPathComponent(indexName))
        guard (try index.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0) <= 8_000_000 else { throw CocoaError(.fileReadTooLarge) }
        let manifest = try JSONDecoder().decode(Manifest.self, from: Data(contentsOf: index))
        guard manifest.version == 1, (1...20000).contains(manifest.entries.count),
              manifest.folders.allSatisfy({ !$0.isEmpty && $0.count <= 80 }) else { throw CocoaError(.fileReadCorruptFile) }
        let stage = root.appendingPathComponent(".restore-" + UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: stage, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: stage) }
        for (i, item) in manifest.entries.enumerated() {
            guard item.name.lowercased().hasSuffix(".pdf"), !item.name.hasPrefix("."),
                  !item.name.contains("/"), !item.name.contains("\0"), item.name.utf8.count <= 255,
                  item.folder.map({ manifest.folders.contains($0) }) ?? true else { throw CocoaError(.fileReadCorruptFile) }
            let source = try regular(folder.appendingPathComponent("\(i).pdf"))
            let local = stage.appendingPathComponent("\(i).pdf")
            try fm.copyItem(at: source, to: local)
            guard try digest(local) == item.sha256, autoreleasepool(invoking: { PDFDocument(url: local) != nil }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        var installed: [URL] = []
        var entries: [Entry] = []
        do {
            for (i, item) in manifest.entries.enumerated() {
                let local = stage.appendingPathComponent("\(i).pdf")
                var dest = root.appendingPathComponent(item.name)
                var n = 2
                while fm.fileExists(atPath: dest.path) {
                    let suffix = " (\(n)).pdf"
                    var base = String(item.name.dropLast(4))
                    while base.utf8.count + suffix.utf8.count > 255 { base.removeLast() }
                    dest = root.appendingPathComponent(base + suffix)
                    n += 1
                }
                try fm.moveItem(at: local, to: dest)
                installed.append(dest)
                entries.append(Entry(name: dest.lastPathComponent, sha256: item.sha256, folder: item.folder, favorite: item.favorite))
            }
        } catch {
            for url in installed { try? fm.removeItem(at: url) }
            throw error
        }
        return Receipt(name: folder.lastPathComponent, entries: entries, folders: manifest.folders)
    }

    static func coordinated(_ url: URL, reading: Bool, operation: (URL) throws -> Receipt) throws -> Receipt {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let coordinator = NSFileCoordinator()
        var error: NSError?
        var receipt: Result<Receipt, Error>?
        if reading {
            coordinator.coordinate(readingItemAt: url, options: [], error: &error) { selected in
                receipt = Result { try operation(selected) }
            }
        } else {
            coordinator.coordinate(writingItemAt: url, options: [], error: &error) { selected in
                receipt = Result { try operation(selected) }
            }
        }
        if let error { throw error }
        guard let receipt else { throw CocoaError(.fileReadUnknown) }
        return try receipt.get()
    }
}

struct BackupPanel: View {
    let files: [URL]
    let folders: LibraryFolders
    let favorites: Set<String>
    let installed: (LibraryBackup.Receipt) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var importing = false
    @State private var reading = false
    @State private var working = false
    @State private var message = ""
    @State private var problem = false
    @State private var restored = false
    @AppStorage("lastBackupDate") private var lastDate = 0.0

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label(studio("Копия библиотеки","Library backup"), systemImage: "icloud.and.arrow.up.fill")
                        .font(.title2.bold()).foregroundStyle(.blue)
                    Text(studio("Выберите папку в iCloud Drive или другом хранилище в «Файлах». Копия содержит PDF, папки и избранное. Черновики не входят.", "Choose iCloud Drive or another folder in Files. Snapshots include PDFs, folders and favorites, excluding drafts."))
                    Text(studio("Копия создаётся вручную. PDF и названия доступны всем, у кого есть доступ к папке. Проверьте загрузку в «Файлах».", "Manual snapshots. Anyone with access to this folder can read file names and unprotected PDFs. Check upload status in Files."))
                        .font(.footnote).foregroundStyle(.secondary)
                    Button { reading = false; importing = true } label: {
                        Label(studio("Сохранить копию","Save snapshot") + " · \(files.count) PDF", systemImage: "arrow.up.doc")
                    }.disabled(files.isEmpty)
                    if lastDate > 0 {
                        Text(Date(timeIntervalSince1970: lastDate).formatted()).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Section {
                    Button { reading = true; importing = true } label: {
                        Label(studio("Восстановить из папки","Restore snapshot"), systemImage: "arrow.down.doc")
                    }.disabled(restored)
                    Text(studio("Выберите папку NPS с файлом NPS-library.json. Одноимённые документы будут добавлены с номером. Открывайте только свои копии.", "Select the NPS folder containing NPS-library.json. Duplicate names get numbered. Only open trusted snapshots."))
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if working { ProgressView(AppLanguage.text("working")) }
                if !message.isEmpty {
                    Label(message, systemImage: problem ? "exclamationmark.triangle" : "checkmark.circle.fill")
                        .foregroundStyle(problem ? Color.orange : Color.green)
                }
            }
            .disabled(working)
            .toolbar { Button(AppLanguage.text("done")) { dismiss() }.disabled(working) }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.folder]) { result in
                do { start(try result.get()) }
                catch { problem = true; message = error.localizedDescription }
            }
        }.interactiveDismissDisabled(working)
    }

    private func start(_ folder: URL) {
        working = true
        message = ""
        let restore = reading, list = files, groups = folders, starred = favorites
        Task { @MainActor in
            let result = await runInBackground { Result {
                try LibraryBackup.coordinated(folder, reading: restore) { url in
                    if restore { return try LibraryBackup.restore(from: url, into: docs) }
                    return try LibraryBackup.make(at: url, files: list, folders: groups, favorites: starred)
                }
            } }
            working = false
            switch result {
            case .success(let receipt):
                if restore { installed(receipt); restored = true }
                else { lastDate = Date().timeIntervalSince1970 }
                problem = false
                message = (restore ? studio("Восстановлено","Restored") : studio("Сохранено","Saved")) + " · \(receipt.entries.count) PDF\n" + receipt.name
            case .failure(let error):
                problem = true
                message = error.localizedDescription
            }
        }
    }
}
