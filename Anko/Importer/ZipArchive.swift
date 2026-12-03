import Foundation
import Compression

/// Lector mínimo de archivos ZIP (un .apkg es un ZIP).
/// Soporta entradas "stored" (0) y "deflate" (8) usando el framework Compression de Apple.
/// No soporta ZIP64 ni cifrado.
struct ZipArchive {
    struct Entry {
        let name: String
        let method: UInt16
        let compressedSize: Int
        let uncompressedSize: Int
        let localHeaderOffset: Int
    }

    enum ZipError: LocalizedError {
        case notZip, unsupportedMethod(UInt16), corrupt(String)
        var errorDescription: String? {
            switch self {
            case .notZip: "El archivo no es un .apkg válido (no es un ZIP)."
            case .unsupportedMethod(let m): "Método de compresión ZIP no soportado (\(m))."
            case .corrupt(let n): "El archivo está dañado: no se pudo extraer \(n)."
            }
        }
    }

    let data: Data
    private(set) var entries: [String: Entry] = [:]

    init(data: Data) throws {
        self.data = data
        try readCentralDirectory()
    }

    private func u16(_ o: Int) -> UInt16 {
        data.withUnsafeBytes { UInt16(littleEndian: $0.loadUnaligned(fromByteOffset: o, as: UInt16.self)) }
    }
    private func u32(_ o: Int) -> UInt32 {
        data.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: o, as: UInt32.self)) }
    }

    private mutating func readCentralDirectory() throws {
        // Buscar "End of central directory" (0x06054b50) desde el final.
        guard data.count >= 22 else { throw ZipError.notZip }
        var eocd = -1
        let minStart = max(0, data.count - 22 - 65_535)
        var i = data.count - 22
        while i >= minStart {
            if u32(i) == 0x0605_4b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw ZipError.notZip }

        let count = Int(u16(eocd + 10))
        var p = Int(u32(eocd + 16))
        for _ in 0..<count {
            guard p + 46 <= data.count, u32(p) == 0x0201_4b50 else { throw ZipError.notZip }
            let method = u16(p + 10)
            let csize = Int(u32(p + 20))
            let usize = Int(u32(p + 24))
            let nameLen = Int(u16(p + 28))
            let extraLen = Int(u16(p + 30))
            let commentLen = Int(u16(p + 32))
            let offset = Int(u32(p + 42))
            let nameData = data.subdata(in: (p + 46)..<(p + 46 + nameLen))
            let name = String(data: nameData, encoding: .utf8) ?? String(decoding: nameData, as: UTF8.self)
            entries[name] = Entry(name: name, method: method, compressedSize: csize,
                                  uncompressedSize: usize, localHeaderOffset: offset)
            p += 46 + nameLen + extraLen + commentLen
        }
    }

    func contains(_ name: String) -> Bool { entries[name] != nil }

    func extract(_ name: String) throws -> Data {
        guard let e = entries[name] else { throw ZipError.corrupt(name) }
        let h = e.localHeaderOffset
        guard h + 30 <= data.count, u32(h) == 0x0403_4b50 else { throw ZipError.corrupt(name) }
        let start = h + 30 + Int(u16(h + 26)) + Int(u16(h + 28))
        guard start + e.compressedSize <= data.count else { throw ZipError.corrupt(name) }
        let raw = data.subdata(in: start..<(start + e.compressedSize))

        switch e.method {
        case 0:
            return raw
        case 8:
            if e.uncompressedSize == 0 { return Data() }
            var out = Data(count: e.uncompressedSize)
            let written = out.withUnsafeMutableBytes { dst in
                raw.withUnsafeBytes { src in
                    // COMPRESSION_ZLIB = DEFLATE "crudo" (RFC 1951), exactamente lo que usa ZIP.
                    compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, e.uncompressedSize,
                                              src.bindMemory(to: UInt8.self).baseAddress!, e.compressedSize,
                                              nil, COMPRESSION_ZLIB)
                }
            }
            guard written == e.uncompressedSize else { throw ZipError.corrupt(name) }
            return out
        default:
            throw ZipError.unsupportedMethod(e.method)
        }
    }
}
