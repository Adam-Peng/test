import CoreGraphics
import Vision

struct VisionSubjectDetector: Sendable {
    func detectCandidates(in cgImage: CGImage) -> [CandidateRect] {
        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage)

        do {
            try handler.perform([request])
            let rects = request.results?.first?.salientObjects?.map {
                CandidateRect(rect: $0.boundingBox, source: "saliency")
            }
            return rects ?? []
        } catch {
            return []
        }
    }
}
