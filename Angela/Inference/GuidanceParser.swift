import CoreGraphics
import Foundation

struct GuidanceParser: Sendable {
    let registry: LUTRegistry

    enum ParserError: Error, Equatable {
        case invalidData
        case invalidPayload
        case emptySuggestionReason
    }

    private struct Payload: Decodable {
        let schemaVersion: Int
        let sceneType: String
        let subjectBBox: [Double]
        let exposureEVSuggestion: Double
        let whiteBalanceShift: WhiteBalanceShift
        let cropRect: [Double]
        let lutID: String
        let suggestions: [SuggestionPayload]
        let confidence: Double

        enum CodingKeys: String, CodingKey {
            case schemaVersion = "schema_version"
            case sceneType = "scene_type"
            case subjectBBox = "subject_bbox"
            case exposureEVSuggestion = "exposure_ev_suggestion"
            case whiteBalanceShift = "wb_shift"
            case cropRect = "crop_rect"
            case lutID = "lut_id"
            case suggestions
            case confidence
        }
    }

    private struct SuggestionPayload: Decodable {
        let category: GuidanceCategory
        let title: String
        let reason: String
        let confidence: Double
    }

    func parse(_ raw: String) throws -> PhotoGuidanceResult {
        let json = try extractJSON(from: raw)
        guard let data = json.data(using: .utf8) else {
            throw ParserError.invalidData
        }

        let payload: Payload
        do {
            payload = try JSONDecoder().decode(Payload.self, from: data)
        } catch {
            throw ParserError.invalidPayload
        }

        guard payload.schemaVersion == 1,
              payload.subjectBBox.count == 4,
              payload.cropRect.count == 4 else {
            throw ParserError.invalidPayload
        }

        let suggestions = try payload.suggestions.map { suggestion in
            guard !suggestion.reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                throw ParserError.emptySuggestionReason
            }

            return GuidanceSuggestion(
                category: suggestion.category,
                title: suggestion.title,
                reason: suggestion.reason,
                confidence: clamp(suggestion.confidence, min: 0.0, max: 1.0)
            )
        }

        return PhotoGuidanceResult(
            schemaVersion: payload.schemaVersion,
            sceneType: payload.sceneType,
            subjectBBox: rect(from: payload.subjectBBox),
            exposureEVSuggestion: clamp(payload.exposureEVSuggestion, min: -1.0, max: 1.0),
            whiteBalanceShift: payload.whiteBalanceShift,
            cropRect: rect(from: payload.cropRect),
            lutID: registry.resolve(payload.lutID).id,
            suggestions: suggestions,
            confidence: clamp(payload.confidence, min: 0.0, max: 1.0)
        )
    }

    private func extractJSON(from raw: String) throws -> String {
        var candidate = raw
        if let thinkEnd = candidate.range(of: "</think>") {
            candidate = String(candidate[thinkEnd.upperBound...])
        }

        if let fenceStart = candidate.range(of: "```") {
            var fenced = String(candidate[fenceStart.upperBound...])
            if let fenceEnd = fenced.range(of: "```") {
                fenced = String(fenced[..<fenceEnd.lowerBound])
            }

            let trimmedFence = fenced.trimmingCharacters(in: .whitespacesAndNewlines)
            if let newline = trimmedFence.firstIndex(of: "\n") {
                let firstLine = trimmedFence[..<newline].trimmingCharacters(in: .whitespacesAndNewlines)
                if firstLine.lowercased() == "json" {
                    candidate = String(trimmedFence[trimmedFence.index(after: newline)...])
                } else {
                    candidate = trimmedFence
                }
            } else {
                candidate = trimmedFence
            }
        }

        guard let start = candidate.firstIndex(of: "{"),
              let end = candidate.lastIndex(of: "}"),
              start <= end else {
            throw ParserError.invalidData
        }

        return String(candidate[start...end])
    }

    private func rect(from values: [Double]) -> CGRect {
        let x = clamp(values[0], min: 0.0, max: 1.0)
        let y = clamp(values[1], min: 0.0, max: 1.0)
        let width = clamp(values[2], min: 0.0, max: 1.0 - x)
        let height = clamp(values[3], min: 0.0, max: 1.0 - y)

        return CGRect(
            x: x,
            y: y,
            width: width,
            height: height
        )
    }

    private func clamp(_ value: Double, min minimum: Double, max maximum: Double) -> Double {
        Swift.min(Swift.max(value, minimum), maximum)
    }
}
