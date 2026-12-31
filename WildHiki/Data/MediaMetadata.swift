import Foundation
import AVFoundation
import ImageIO

struct InfoRow: Identifiable {
    let label: String
    let value: String
    var id: String { label }
}

nonisolated func readMetadata(for url: URL, isVideo: Bool) async -> [InfoRow] {
    var rows = [InfoRow(label: "Nom", value: url.lastPathComponent)]
    
    if isVideo {
        let asset = AVURLAsset(url: url)
        if let d = try? await asset.load(.duration), d.seconds.isFinite {
            let s = Int(d.seconds.rounded())
            rows.append(InfoRow(label: "Durée", value: String(format: "%d:%02d", s / 60, s % 60)))
        }
        if let track = try? await asset.loadTracks(withMediaType: .video).first {
            if let size = try? await track.load(.naturalSize),
               let t = try? await track.load(.preferredTransform) {
                let r = size.applying(t)
                rows.append(InfoRow(label: "Dimensions",
                                    value: "\(Int(abs(r.width))) × \(Int(abs(r.height))) px"))
            }
            if let fps = try? await track.load(.nominalFrameRate), fps > 0 {
                rows.append(InfoRow(label: "Fréquence", value: "\(Int(fps.rounded())) images/s"))
            }
        }
    } else if let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] {
        if let w0 = p[kCGImagePropertyPixelWidth] as? Int, let h0 = p[kCGImagePropertyPixelHeight] as? Int {
            let orientation = p[kCGImagePropertyOrientation] as? Int ?? 1
            let (w, h) = (5...8).contains(orientation) ? (h0, w0) : (w0, h0)
            rows.append(InfoRow(label: "Dimensions", value: "\(w) × \(h) px"))
        }
        let tiff = p[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let exif = p[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        
        let make = tiff[kCGImagePropertyTIFFMake] as? String ?? ""
        let model = tiff[kCGImagePropertyTIFFModel] as? String ?? ""
        let camera = model.hasPrefix(make) ? model : "\(make) \(model)"
        if !camera.trimmingCharacters(in: .whitespaces).isEmpty {
            rows.append(InfoRow(label: "Appareil", value: camera.trimmingCharacters(in: .whitespaces)))
        }
        if let lens = exif[kCGImagePropertyExifLensModel] as? String {
            rows.append(InfoRow(label: "Objectif", value: lens))
        }
        
        var settings: [String] = []
        if let f = exif[kCGImagePropertyExifFNumber] as? Double {
            settings.append("ƒ/\(String(format: "%.1f", f))")
        }
        if let t = exif[kCGImagePropertyExifExposureTime] as? Double, t > 0 {
            settings.append(t <= 0.5 ? "1/\(Int((1 / t).rounded())) s" : String(format: "%g s", t))
        }
        if let iso = (exif[kCGImagePropertyExifISOSpeedRatings] as? [Int])?.first {
            settings.append("ISO \(iso)")
        }
        if let mm = exif[kCGImagePropertyExifFocalLength] as? Double {
            settings.append("\(Int(mm.rounded())) mm")
        }
        if !settings.isEmpty {
            rows.append(InfoRow(label: "Réglages", value: settings.joined(separator: " · ")))
        }
        
        if let gps = p[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           var lat = gps[kCGImagePropertyGPSLatitude] as? Double,
           var lon = gps[kCGImagePropertyGPSLongitude] as? Double {
            if (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S" { lat = -lat }
            if (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W" { lon = -lon }
            rows.append(InfoRow(label: "Position", value: String(format: "%.5f, %.5f", lat, lon)))
        }
    }
    
    if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
        rows.append(InfoRow(label: "Poids",
                            value: ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)))
    }
    return rows
}

extension HikeStore {
    
    nonisolated private static func nameOrder(_ a: URL, _ b: URL) -> Bool {
        a.lastPathComponent.localizedStandardCompare(b.lastPathComponent) == .orderedAscending
    }
    
    nonisolated static func sortByName(_ urls: [URL]) -> [URL] {
        urls.sorted(by: nameOrder)
    }
    
    nonisolated static func sortByDate(_ urls: [URL]) -> [URL] {
        let dated = urls.map { ($0, captureDate(of: $0)) }
        let known = dated.filter { $0.1 != .distantPast }
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : nameOrder($0.0, $1.0) }
            .map { $0.0 }
        let unknown = sortByName(dated.filter { $0.1 == .distantPast }.map { $0.0 })
        return known + unknown
    }
    
    nonisolated static func captureDate(of url: URL) -> Date {
        if imageExtensions.contains(url.pathExtension.lowercased()),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
           let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let s = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = posixFormatter("yyyy:MM:dd HH:mm:ss")
            if let d = f.date(from: s) { return d }
        }
        let v = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
        return v?.creationDate ?? v?.contentModificationDate ?? .distantPast
    }
}
