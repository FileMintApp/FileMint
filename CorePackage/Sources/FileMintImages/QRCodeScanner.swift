import CoreImage
import FileMintCore
import Foundation
import ImageIO
import Vision

public enum QRCodeScanner {
    /// One entry per QR code. A nil entry means Vision found a code without a
    /// usable text payload. An empty array means no QR code was detected.
    public static func scan(_ file: FileInfoSelection, in roots: [URL],
                            cancellation: FileDigestCancellation = FileDigestCancellation()) throws -> [String?] {
        try cancellation.check()
        try file.validate(in: roots)
        let data: Data, metadata: FileInfoMetadata
        do {
            (data, metadata) = try FileDigestService.readContents(file,
                maximumBytes: ResourceToolsPolicy.maximumInputBytes, cancellation: cancellation)
        } catch FileContentCopyError.tooLarge {
            throw ResourceError.inputTooLarge
        }
        try cancellation.check()
        let codes = try autoreleasepool {
            let source = try ImageInput.validatedSource(data)
            let image = try ImageInput.decodeForRecognition(source)
            try cancellation.check()
            let request = VNDetectBarcodesRequest()
            if #available(macOS 14, *) { request.revision = VNDetectBarcodesRequestRevision4 }
            request.symbologies = [.qr, .microQR]
            request.preferBackgroundProcessing = true
            try VNImageRequestHandler(cgImage: image).perform([request])
            try cancellation.check()
            // Dark modules on a transparent PNG can look uniformly black to
            // Vision. Keep the original pass for light-on-transparent codes.
            if (request.results ?? []).isEmpty,
               try ImageInput.properties(source)[kCGImagePropertyHasAlpha] as? Bool == true {
                let input = CIImage(cgImage: image)
                let white = CIImage(color: .white).cropped(to: input.extent)
                try VNImageRequestHandler(ciImage: input.composited(over: white)).perform([request])
                try cancellation.check()
            }
            // Vision uses a bottom-left origin. Group nearly aligned centers
            // before ordering left to right, without merging identical payloads.
            let observations = (request.results ?? []).sorted {
                let lhs = ($0.boundingBox.midY * 100).rounded()
                let rhs = ($1.boundingBox.midY * 100).rounded()
                return lhs == rhs ? $0.boundingBox.minX < $1.boundingBox.minX : lhs > rhs
            }
            var bytes = 0
            return try observations.map { observation -> String? in
                guard let value = observation.payloadStringValue, !value.isEmpty else { return nil }
                bytes += value.utf8.count
                guard bytes <= 1_048_576 else { throw ResourceError.textTooLarge }
                return value
            }
        }
        try cancellation.check()
        try file.validate(in: roots)
        guard try FileDigestService.inspect(file) == metadata else { throw FileInfoError.changed }
        return codes
    }
}
