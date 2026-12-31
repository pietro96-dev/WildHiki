import AppKit
import ImageIO

nonisolated func downsampledImage(at url: URL, maxPixel: CGFloat) -> NSImage? {
    let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
    guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
        return nil
    }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixel
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
        return nil
    }
    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
}

final class ImageCache {
    private let storage = NSCache<NSURL, NSImage>()
    
    init(countLimit: Int = 7, megabytes: Int = 400) {
        storage.countLimit = countLimit
        storage.totalCostLimit = megabytes * 1_024 * 1_024
    }
    
    subscript(url: URL) -> NSImage? {
        get { storage.object(forKey: url as NSURL) }
        set {
            if let image = newValue {
                let cost = Int(image.size.width * image.size.height * 4)
                storage.setObject(image, forKey: url as NSURL, cost: cost)
            } else {
                storage.removeObject(forKey: url as NSURL)
            }
        }
    }
    
    func removeAll() { storage.removeAllObjects() }
}
