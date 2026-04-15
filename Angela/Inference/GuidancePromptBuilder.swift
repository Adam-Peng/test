import Foundation

struct GuidancePromptBuilder: Sendable {
    let registry: LUTRegistry

    func buildPrompt(for input: FrameAnalysisInput) -> String {
        let metricsJSON = """
        {"average_luma":\(format(input.metrics.averageLuma)),"highlight_ratio":\(format(input.metrics.highlightRatio)),"shadow_ratio":\(format(input.metrics.shadowRatio)),"contrast_score":\(format(input.metrics.contrastScore)),"roll_degrees":\(format(input.metrics.rollDegrees)),"orientation":"\(input.orientation.rawValue)","thermal_condition":"\(input.thermalCondition.rawValue)","subject_candidates":\(rects(input.subjectCandidates, coordinateKey: "bbox")),"crop_candidates":\(rects(input.cropCandidates, coordinateKey: "rect"))}
        """

        return """
        You are an on-device photography guidance engine for an iPhone camera.
        Return one strict JSON object only. Do not include markdown, explanations, or text outside JSON.

        mode: \(input.mode.rawValue)
        valid_lut_ids: [\(registry.ids.map { "\"\(jsonEscaped($0))\"" }.joined(separator: ","))]
        metrics:
        \(metricsJSON)

        JSON schema:
        {
          "schema_version": 1,
          "scene_type": "portrait|landscape|food|night|indoor|backlit|unknown",
          "subject_bbox": [0.0,0.0,1.0,1.0],
          "exposure_ev_suggestion": 0.0,
          "wb_shift": "cooler|neutral|warmer",
          "crop_rect": [0.0,0.0,1.0,1.0],
          "lut_id": "neutral_clean",
          "suggestions": [
            {"category":"exposure|composition|focus|white_balance|style|risk","title":"short command","reason":"short reason","confidence":0.0}
          ],
          "confidence": 0.0
        }
        """
    }

    private func rects(_ candidates: [CandidateRect], coordinateKey: String) -> String {
        let values = candidates.map { candidate in
            let r = candidate.rect
            return #"{"\#(jsonEscaped(coordinateKey))":[\#(format(Double(r.origin.x))),\#(format(Double(r.origin.y))),\#(format(Double(r.size.width))),\#(format(Double(r.size.height)))],"source":"\#(jsonEscaped(candidate.source))"}"#
        }
        return "[\(values.joined(separator: ","))]"
    }

    private func format(_ value: Double) -> String {
        String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), value)
            .replacingOccurrences(of: #"0+$"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #"\.$"#, with: ".0", options: .regularExpression)
    }

    private func jsonEscaped(_ value: String) -> String {
        var escaped = ""
        for scalar in value.unicodeScalars {
            switch scalar.value {
            case 0x22:
                escaped += "\\\""
            case 0x5C:
                escaped += "\\\\"
            case 0x0A:
                escaped += "\\n"
            case 0x0D:
                escaped += "\\r"
            case 0x09:
                escaped += "\\t"
            default:
                if scalar.value < 0x20 {
                    escaped += String(format: "\\u%04X", scalar.value)
                } else {
                    escaped.unicodeScalars.append(scalar)
                }
            }
        }
        return escaped
    }
}
