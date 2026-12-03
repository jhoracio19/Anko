import Foundation
import SQLite3

/// Resultado intermedio de la importación (structs simples, sin SwiftData),
/// para poder hacer el trabajo pesado fuera del hilo principal.
struct ImportedDeck: Sendable {
    var name: String
    var css: String
    var cards: [ImportedCard]
}

struct ImportedCard: Sendable {
    var front: String
    var back: String
}

enum ApkgError: LocalizedError {
    case zstdCompressed
    case missingCollection
    case notSQLite
    case sqlite(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .zstdCompressed:
            "Este mazo usa el formato nuevo de Anki (.anki21b, comprimido con Zstandard), que Anko aún no soporta. En Anki de escritorio, exporta el mazo marcando «Compatibilidad con versiones anteriores» e inténtalo de nuevo."
        case .missingCollection:
            "El archivo no contiene una colección de Anki (collection.anki2 / collection.anki21)."
        case .notSQLite:
            "La colección dentro del .apkg no es una base de datos SQLite válida."
        case .sqlite(let m):
            "Error al leer la base de datos: \(m)"
        case .empty:
            "El mazo no contiene tarjetas."
        }
    }
}

/// Importador de .apkg:
/// 1) extrae el ZIP, 2) abre el SQLite con la API C sqlite3,
/// 3) arma anverso/reverso con las plantillas qfmt/afmt, 4) limpia el HTML e incrusta imágenes.
enum ApkgImporter {

    static func parse(url: URL, progress: @escaping @Sendable (Double) -> Void) throws -> [ImportedDeck] {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        let zip = try ZipArchive(data: data)
        progress(0.05)

        // --- Elegir la colección ---
        let collectionName: String
        if zip.contains("collection.anki21") {
            collectionName = "collection.anki21"
        } else if zip.contains("collection.anki21b") {
            throw ApkgError.zstdCompressed
        } else if zip.contains("collection.anki2") {
            collectionName = "collection.anki2"
        } else {
            throw ApkgError.missingCollection
        }
        let dbData = try zip.extract(collectionName)
        if dbData.starts(with: [0x28, 0xB5, 0x2F, 0xFD]) { throw ApkgError.zstdCompressed }
        guard dbData.starts(with: Array("SQLite format 3".utf8)) else { throw ApkgError.notSQLite }
        progress(0.15)

        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }
        let dbURL = tmpDir.appendingPathComponent("collection.sqlite")
        try dbData.write(to: dbURL)

        let db = try SQLiteDB(path: dbURL.path)
        let media = MediaEmbedder(zip: zip)
        let collection = try CollectionReader(db: db)
        progress(0.2)

        return try collection.buildDecks(media: media) { fraction in
            progress(0.2 + fraction * 0.7)
        }
    }
}

// MARK: - Lectura de la colección

private struct NoteType {
    var name: String
    var isCloze: Bool
    var fieldNames: [String]
    var templates: [(qfmt: String, afmt: String)]
    var css: String
}

private struct CollectionReader {
    let db: SQLiteDB
    var noteTypes: [Int64: NoteType] = [:]
    var deckNames: [Int64: String] = [:]

    init(db: SQLiteDB) throws {
        self.db = db
        let row = try db.query("SELECT models, decks FROM col LIMIT 1").first
        let modelsJSON = row?[0] ?? ""
        let decksJSON = row?[1] ?? ""

        if let models = Self.json(modelsJSON), !models.isEmpty {
            // Esquema clásico: modelos y mazos en JSON dentro de la tabla `col`.
            for (key, value) in models {
                guard let id = Int64(key), let m = value as? [String: Any] else { continue }
                let flds = (m["flds"] as? [[String: Any]] ?? [])
                    .sorted { ($0["ord"] as? Int ?? 0) < ($1["ord"] as? Int ?? 0) }
                    .compactMap { $0["name"] as? String }
                let tmpls = (m["tmpls"] as? [[String: Any]] ?? [])
                    .sorted { ($0["ord"] as? Int ?? 0) < ($1["ord"] as? Int ?? 0) }
                    .map { (qfmt: $0["qfmt"] as? String ?? "", afmt: $0["afmt"] as? String ?? "") }
                noteTypes[id] = NoteType(name: m["name"] as? String ?? "", isCloze: (m["type"] as? Int) == 1,
                                         fieldNames: flds, templates: tmpls, css: m["css"] as? String ?? "")
            }
            for (key, value) in Self.json(decksJSON) ?? [:] {
                if let id = Int64(key), let d = value as? [String: Any], let name = d["name"] as? String {
                    deckNames[id] = name
                }
            }
        } else {
            // Esquema nuevo (v18): plantillas en protobuf → no soportadas.
            // Respaldo: anverso = primer campo, reverso = segundo campo.
            for r in (try? db.query("SELECT ntid, name FROM fields ORDER BY ntid, ord")) ?? [] {
                guard let id = Int64(r[0]) else { continue }
                noteTypes[id, default: NoteType(name: "", isCloze: false, fieldNames: [], templates: [], css: "")]
                    .fieldNames.append(r[1])
            }
            for r in (try? db.query("SELECT id, name FROM decks")) ?? [] {
                if let id = Int64(r[0]) { deckNames[id] = r[1].replacingOccurrences(of: "\u{1f}", with: "::") }
            }
        }
    }

    static func json(_ s: String) -> [String: Any]? {
        guard let d = s.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
    }

    func buildDecks(media: MediaEmbedder, progress: (Double) -> Void) throws -> [ImportedDeck] {
        // Notas
        var notes: [Int64: (mid: Int64, fields: [String], tags: String)] = [:]
        for r in try db.query("SELECT id, mid, flds, tags FROM notes") {
            guard let id = Int64(r[0]), let mid = Int64(r[1]) else { continue }
            notes[id] = (mid, r[2].components(separatedBy: "\u{1f}"), r[3].trimmingCharacters(in: .whitespaces))
        }

        // Tarjetas
        let rows = try db.query("SELECT nid, did, ord FROM cards ORDER BY did, nid, ord")
        guard !rows.isEmpty else { throw ApkgError.empty }

        var decks: [Int64: ImportedDeck] = [:]
        var order: [Int64] = []
        for (i, r) in rows.enumerated() {
            if i % 50 == 0 { progress(Double(i) / Double(rows.count)) }
            guard let nid = Int64(r[0]), let did = Int64(r[1]), let ord = Int(r[2]),
                  let note = notes[nid] else { continue }
            let type = noteTypes[note.mid]
            let deckName = deckNames[did] ?? "Importado"

            var fieldMap: [String: String] = ["__tags": note.tags, "__deck": deckName]
            for (idx, value) in note.fields.enumerated() {
                let name = (type?.fieldNames.indices.contains(idx) ?? false) ? type!.fieldNames[idx] : "Campo\(idx + 1)"
                fieldMap[name] = value
            }

            var front: String
            var back: String
            if let type, !type.templates.isEmpty {
                let tmpl = type.isCloze ? type.templates[0] : type.templates[min(ord, type.templates.count - 1)]
                let clozeOrd = type.isCloze ? ord + 1 : nil
                front = TemplateRenderer.render(tmpl.qfmt, fields: fieldMap, clozeOrdinal: clozeOrd)
                back = TemplateRenderer.render(tmpl.afmt, fields: fieldMap, frontSide: front,
                                               clozeOrdinal: clozeOrd, isAnswer: true)
            } else {
                front = note.fields.first ?? ""
                back = front + "<hr id=answer>" + (note.fields.count > 1 ? note.fields[1] : "")
            }
            front = media.embedImages(TemplateRenderer.clean(front))
            back = media.embedImages(TemplateRenderer.clean(back))
            if HTMLText.plain(front).isEmpty && !front.contains("<img") { continue }

            if decks[did] == nil {
                decks[did] = ImportedDeck(name: deckName, css: type?.css ?? "", cards: [])
                order.append(did)
            } else if let css = type?.css, !decks[did]!.css.contains(css) {
                decks[did]!.css += "\n" + css
            }
            decks[did]!.cards.append(ImportedCard(front: front, back: back))
        }
        progress(1)
        let result = order.compactMap { decks[$0] }.filter { !$0.cards.isEmpty }
        if result.isEmpty { throw ApkgError.empty }
        return result
    }
}

// MARK: - Medios: incrustar imágenes como data URI

private final class MediaEmbedder {
    let zip: ZipArchive
    /// nombre real del archivo → nombre de la entrada en el ZIP ("0", "1", …)
    var map: [String: String] = [:]
    var cache: [String: String] = [:]
    static let maxImageBytes = 3_000_000

    init(zip: ZipArchive) {
        self.zip = zip
        if let d = try? zip.extract("media"),
           let obj = try? JSONSerialization.jsonObject(with: d) as? [String: String] {
            for (k, v) in obj { map[v] = k }
        }
        // Si el archivo media es protobuf/zstd (formato nuevo) simplemente no habrá imágenes.
    }

    func embedImages(_ html: String) -> String {
        guard html.range(of: "<img", options: .caseInsensitive) != nil else { return html }
        let re = try! NSRegularExpression(pattern: "(<img[^>]*?src\\s*=\\s*)([\"']?)([^\"'>\\s]+)\\2", options: .caseInsensitive)
        let ns = html as NSString
        var out = ""
        var last = 0
        for m in re.matches(in: html, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let prefix = ns.substring(with: m.range(at: 1))
            let src = ns.substring(with: m.range(at: 3))
            let name = src.removingPercentEncoding ?? src
            if let uri = dataURI(for: name) {
                out += "\(prefix)\"\(uri)\""
            } else {
                out += ns.substring(with: m.range)
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }

    private func dataURI(for name: String) -> String? {
        if let c = cache[name] { return c }
        guard let entry = map[name], let data = try? zip.extract(entry),
              data.count <= Self.maxImageBytes else { return nil }
        let ext = (name as NSString).pathExtension.lowercased()
        let mime = switch ext {
        case "png": "image/png"
        case "gif": "image/gif"
        case "svg": "image/svg+xml"
        case "webp": "image/webp"
        default: "image/jpeg"
        }
        let uri = "data:\(mime);base64,\(data.base64EncodedString())"
        cache[name] = uri
        return uri
    }
}

// MARK: - Envoltura mínima de sqlite3 (API C)

private final class SQLiteDB {
    private var handle: OpaquePointer?

    init(path: String) throws {
        if sqlite3_open_v2(path, &handle, SQLITE_OPEN_READONLY, nil) != SQLITE_OK {
            let msg = handle.map { String(cString: sqlite3_errmsg($0)) } ?? "no se pudo abrir"
            sqlite3_close(handle)
            throw ApkgError.sqlite(msg)
        }
    }

    deinit { sqlite3_close(handle) }

    /// Ejecuta una consulta y devuelve cada fila como arreglo de strings.
    func query(_ sql: String) throws -> [[String]] {
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(handle, sql, -1, &stmt, nil) == SQLITE_OK else {
            throw ApkgError.sqlite(String(cString: sqlite3_errmsg(handle)))
        }
        defer { sqlite3_finalize(stmt) }
        var rows: [[String]] = []
        let cols = sqlite3_column_count(stmt)
        while true {
            let rc = sqlite3_step(stmt)
            if rc == SQLITE_DONE { break }
            guard rc == SQLITE_ROW else { throw ApkgError.sqlite(String(cString: sqlite3_errmsg(handle))) }
            var row: [String] = []
            row.reserveCapacity(Int(cols))
            for i in 0..<cols {
                if let text = sqlite3_column_text(stmt, i) {
                    row.append(String(cString: text))
                } else {
                    row.append("")
                }
            }
            rows.append(row)
        }
        return rows
    }
}
