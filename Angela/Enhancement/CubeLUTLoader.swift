import Foundation

struct CubeLUT: Equatable, Sendable {
    let dimension: Int
    let data: Data
}

struct CubeLUTLoader: Sendable {
    enum LoaderError: Error, Equatable {
        case missingSize
        case invalidRow(String)
        case wrongRowCount(expected: Int, actual: Int)
    }

    func loadCube(at url: URL) throws -> CubeLUT {
        let contents = try String(contentsOf: url, encoding: .utf8)
        var dimension: Int?
        var rows: [Float] = []
        var rowCount = 0

        for rawLine in contents.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty, !line.hasPrefix("#"), !line.hasPrefix("TITLE") else {
                continue
            }

            if Self.metadataPrefixes.contains(where: { line.hasPrefix($0) }) {
                continue
            }

            if line.hasPrefix("LUT_3D_SIZE") {
                let parts = line.split(whereSeparator: { $0.isWhitespace })
                guard parts.count == 2, let parsed = Int(parts[1]) else {
                    throw LoaderError.missingSize
                }

                dimension = parsed
                continue
            }

            let parts = line.split(whereSeparator: { $0.isWhitespace })
            guard parts.count == 3,
                  let r = Float(parts[0]),
                  let g = Float(parts[1]),
                  let b = Float(parts[2]) else {
                throw LoaderError.invalidRow(line)
            }

            rows.append(r)
            rows.append(g)
            rows.append(b)
            rows.append(1.0)
            rowCount += 1
        }

        guard let dimension else {
            throw LoaderError.missingSize
        }

        let expected = dimension * dimension * dimension
        guard rowCount == expected else {
            throw LoaderError.wrongRowCount(expected: expected, actual: rowCount)
        }

        let data = rows.withUnsafeBufferPointer { Data(buffer: $0) }
        return CubeLUT(dimension: dimension, data: data)
    }

    private static let metadataPrefixes = [
        "DOMAIN_MIN",
        "DOMAIN_MAX",
        "LUT_3D_INPUT_RANGE"
    ]
}
