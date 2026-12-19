import SwiftUI
import PDFKit
import Vision
import CoreText
import UniformTypeIdentifiers

func studio(_ ru: String, _ en: String) -> String {
    AppLanguage.current == "ru" ? ru : en
}

// Preserve the raw OCR separately. Table extraction is an explicit second reading
// of the page, so mistaken boundaries never rewrite the PDF or the editor.
enum TableReader {
    struct Cell {
        var text: String
        var rect: CGRect
    }

    static func grid(_ boxes: [Cell]) -> [[String]] {
        var lines: [[Cell]] = []
        for box in boxes.sorted(by: { $0.rect.midY > $1.rect.midY }) {
            if let baseline = lines.last?.first?.rect,
               abs(baseline.midY - box.rect.midY) <= max(0.003, min(baseline.height, box.rect.height) * 0.62) {
                lines[lines.count - 1].append(box)
            } else { lines.append([box]) }
        }
        let rows: [[Cell]] = lines.map { line in
            var merged: [Cell] = []
            for item in line.sorted(by: { $0.rect.minX < $1.rect.minX }) {
                if let prev = merged.last, item.rect.minX - prev.rect.maxX < max(0.012, min(item.rect.height,prev.rect.height) * 0.72) {
                    merged[merged.count - 1] = Cell(text: prev.text + " " + item.text, rect: prev.rect.union(item.rect))
                } else { merged.append(item) }
            }
            return merged
        }
        // Each candidate boundary must fit a whitespace corridor on at least two lines.
        let gaps = rows.map { row in
            zip(row,row.dropFirst()).map { ($0.0.rect.maxX + 0.002, $0.1.rect.minX - 0.002) }
        }
        var dividers: [CGFloat] = []
        for gap in gaps.flatMap({ $0 }).sorted(by: { $0.1 < $1.1 }) {
            if dividers.contains(where: { gap.0 <= $0 && $0 <= gap.1 }) { continue }
            var lower = gap.0
            var votes = 0
            for line in gaps {
                if let overlap = line.first(where: { $0.0 <= gap.1 && $0.1 >= gap.1 }) {
                    lower = max(lower, overlap.0)
                    votes += 1
                }
            }
            if votes >= 2 && dividers.count < 50 { dividers.append((lower + gap.1) / 2) }
        }
        return rows.map { row in
            var cells = Array(repeating: "", count: dividers.count + 1)
            for box in row {
                let col = dividers.prefix(while: { $0 < box.rect.minX }).count
                if !cells[col].isEmpty { cells[col] += " " }
                cells[col] += box.text
            }
            return cells
        }
    }

    static func detect(_ image: CGImage) throws -> [[String]] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        let preferred = ["ru-RU","en-US"].filter { supported.contains($0) }
        if !preferred.isEmpty { request.recognitionLanguages = preferred }
        try VNImageRequestHandler(cgImage: image).perform([request])
        var cells: [Cell] = []
        for item in request.results ?? [] {
            guard let candidate = item.topCandidates(1).first else { continue }
            let words = candidate.string.split(whereSeparator: { $0.isWhitespace })
            let parts: [Cell] = words.compactMap { word in
                guard let box = try? candidate.boundingBox(for: word.startIndex..<word.endIndex) else { return nil }
                return Cell(text: String(word), rect: box.boundingBox)
            }
            if parts.count == words.count && parts.count > 1 {
                cells.append(contentsOf: parts)
            } else { cells.append(Cell(text: candidate.string, rect: item.boundingBox)) }
        }
        return grid(cells)
    }

    static func extract(_ pdf: Data) -> String? {
        guard let doc = PDFDocument(data: pdf) else { return nil }
        var pages: [String] = []
        for i in 0..<doc.pageCount {
            let result: String? = autoreleasepool {
                guard let page = doc.page(at: i),
                      let image = page.thumbnail(of: CGSize(width: 2600, height: 3200), for: .mediaBox).cgImage,
                      let rows = try? detect(image), !rows.isEmpty else { return nil }
                return rows.map { $0.joined(separator: "\t") }.joined(separator: "\n")
            }
            guard let result else { return nil }
            pages.append(result)
        }
        let output = pages.joined(separator: "\n\n")
        return output.contains("\t") ? output : nil
    }
}

enum StudioExport {
    static func typeset(_ text: String) -> Data {
        let bounds = PDFFileBuilder.pageRect
        let content = bounds.insetBy(dx: 42, dy: 48)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        style.defaultTabInterval = 90
        let body = NSAttributedString(string: text, attributes: [.font: UIFont.systemFont(ofSize: 13), .paragraphStyle: style, .foregroundColor: UIColor.black])
        let setter = CTFramesetterCreateWithAttributedString(body)
        let path = CGPath(rect: content, transform: nil)
        return UIGraphicsPDFRenderer(bounds: bounds).pdfData { renderer in
            var index = 0
            while index < body.length {
                let frame = CTFramesetterCreateFrame(setter, CFRange(location: index, length: 0), path, nil)
                let n = CTFrameGetVisibleStringRange(frame).length
                guard n > 0 else { break }
                renderer.beginPage()
                let g = renderer.cgContext
                g.saveGState()
                g.translateBy(x: 0, y: bounds.height)
                g.scaleBy(x: 1, y: -1)
                g.textMatrix = .identity
                CTFrameDraw(frame, g)
                g.restoreGState()
                index += n
            }
        }
    }
}

struct EditableGrid: View {
    @Binding var rows: [[String]]
    var body: some View {
        ScrollView([.horizontal, .vertical]) {
            LazyVStack(alignment: .leading, spacing: 1) {
                ForEach(rows.indices, id: \.self) { i in
                    HStack(spacing: 1) {
                        Text(String(i + 1)).font(.caption.monospacedDigit()).frame(width: 36)
                        ForEach(rows[i].indices, id: \.self) { j in
                            TextField("—", text: $rows[i][j], axis: .vertical)
                                .font(.subheadline).padding(10).frame(width: 148, alignment: .leading)
                                .background(i == 0 ? Color.blue.opacity(0.14) : Color(uiColor: .secondarySystemGroupedBackground))
                                .accessibilityLabel("R\(i + 1) C\(j + 1)")
                        }
                    }
                }
            }
        }
        .background(Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 12))
        .scrollDismissesKeyboard(.interactively)
    }
}

struct TextSheet: View {
    let original: String
    let filename: String
    let warning: String?
    let pdf: Data
    @State private var edited: String
    @State private var grid: [[String]] = []
    @State private var table = false
    @State private var detecting = false
    @State private var finding = false
    @State private var query = ""
    @State private var replacement = ""
    @State private var prior: String?
    @State private var problem: String?
    @State private var confirmClose = false
    @State private var exporting = false
    @State private var file: OCROfficeFile?
    @State private var type: UTType = .plainText
    @State private var suffix = "txt"
    @State private var originalGrid: [[String]] = []
    @Environment(\.dismiss) private var dismiss

    init(text: String, filename: String, warning: String?, pdf: Data) {
        original = text
        self.filename = filename
        self.warning = warning
        self.pdf = pdf
        _edited = State(initialValue: text)
    }

    private var modified: Bool { edited != original || grid != originalGrid }
    private var output: String {
        table ? grid.map { $0.joined(separator: "\t") }.joined(separator: "\n") : edited
    }

    private func export(_ ext: String, _ format: UTType, _ make: @escaping (String) -> Data) {
        let value = output
        guard !value.isEmpty, value.utf8.count <= 3_000_000 else { problem = AppLanguage.text("ocr.export.fail"); return }
        detecting = true
        Task { @MainActor in
            let data = await runInBackground { make(value) }
            detecting = false
            guard !data.isEmpty else { problem = AppLanguage.text("ocr.export.fail"); return }
            type = format
            suffix = ext
            file = OCROfficeFile(data: data)
            exporting = true
        }
    }

    private func showGrid() {
        if !grid.isEmpty { table = true; return }
        detecting = true
        let source = pdf
        Task { @MainActor in
            let result = await runInBackground { TableReader.extract(source) }
            detecting = false
            guard let result else {
                problem = studio("Не удалось уверенно выделить столбцы на всех страницах. Попробуйте отдельную страницу или текстовый режим.", "No reliable table across all pages. Try a single page or use text mode.")
                return
            }
            grid = result.components(separatedBy: "\n").map { $0.components(separatedBy: "\t") }
            originalGrid = grid
            table = true
        }
    }

    private var exportMenu: some View {
        Menu {
            Button("Excel (.xlsx)") { export("xlsx", OfficeTextExport.excelType, OfficeTextExport.excel) }
            Button("Word (.docx)") { export("docx", OfficeTextExport.wordType, OfficeTextExport.word) }
            if !table {
                Button("PDF") { export("pdf", .pdf, StudioExport.typeset) }
                Button("PowerPoint (.pptx)") {
                    guard edited.utf8.count <= 300_000 else { problem = AppLanguage.text("ocr.export.fail"); return }
                    export("pptx", OfficeTextExport.powerPointType, OfficeTextExport.powerPoint)
                }
            }
            Button("TXT") { export("txt", .plainText) { Data($0.utf8) } }
        } label: { Label(AppLanguage.text("export"), systemImage: "square.and.arrow.up") }
        .buttonStyle(.borderedProminent).accessibilityIdentifier("ocr-export")
    }

    private var editor: some View {
        VStack(spacing: 10) {
            if finding {
                HStack {
                    TextField(AppLanguage.text("find"), text: $query)
                    TextField(studio("Заменить на","Replace with"), text: $replacement)
                    Button(studio("Все","All")) {
                        prior = edited
                        edited = edited.replacingOccurrences(of: query, with: replacement, options: .caseInsensitive)
                    }.disabled(query.isEmpty || !edited.localizedCaseInsensitiveContains(query))
                }.textFieldStyle(.roundedBorder)
            }
            TextEditor(text: $edited).font(.body).padding(8)
                .scrollContentBackground(.hidden).background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
            HStack {
                Button { finding.toggle() } label: { Label(AppLanguage.text("find"), systemImage: "magnifyingglass") }
                if let prior {
                    Button { edited = prior; self.prior = nil } label: { Image(systemName: "arrow.uturn.backward") }
                }
                Spacer()
                Text("\(edited.count)").monospacedDigit().foregroundStyle(.secondary)
                Button(AppLanguage.text("adjust.reset")) { prior = edited; edited = original }.disabled(edited == original)
            }.font(.subheadline)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Picker("OCR", selection: Binding(get: { table }, set: { choice in
                    if choice { showGrid() } else { table = false }
                })) {
                    Text(studio("Текст","Text")).tag(false)
                    Text(studio("Таблица","Table")).tag(true)
                }.pickerStyle(.segmented)
                if let warning { Text(warning).font(.caption).foregroundStyle(.orange) }
                Text(table ? studio("Ячейки из исходного PDF. Нажмите для правки. Проверьте столбцы перед экспортом.", "Cells from the original PDF. Tap to edit. Verify columns before export.") : AppLanguage.text("ocr.edit.note"))
                    .font(.footnote).foregroundStyle(.secondary)
                if table {
                    EditableGrid(rows: $grid)
                    Button(AppLanguage.text("adjust.reset")) { grid = originalGrid }.disabled(grid == originalGrid)
                } else { editor }
                HStack(spacing: 22) {
                    Button { UIPasteboard.general.string = output } label: { Image(systemName: "doc.on.doc") }
                    ShareLink(item: output) { Image(systemName: "paperplane") }
                    Spacer()
                    exportMenu
                }.disabled(output.isEmpty)
            }
            .padding()
            .disabled(detecting)
            .overlay { if detecting { ProgressView(AppLanguage.text("working")).padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 15)) } }
            .navigationTitle(AppLanguage.text("recognize"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppLanguage.text("close")) { if modified { confirmClose = true } else { dismiss() } }
                }
            }
            .fileExporter(isPresented: $exporting, document: file, contentType: type, defaultFilename: filename + "." + suffix) { result in
                file = nil
                if case .failure = result { problem = AppLanguage.text("ocr.export.fail") }
            }
            .alert(studio("Закрыть редактор? Правки останутся только в экспортированных файлах.", "Close the editor? Only exported files will keep your edits."), isPresented: $confirmClose) {
                Button(AppLanguage.text("close"), role: .destructive) { dismiss() }
                Button(AppLanguage.text("cancel"), role: .cancel) {}
            }
            .alert(problem ?? "", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK") { problem = nil }
            }
        }.interactiveDismissDisabled(modified || detecting)
    }
}
