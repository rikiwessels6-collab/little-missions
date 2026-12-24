import UIKit
import ImageIO

/// Saves step photos as small JPEG files on this device.
enum PhotoStore {
    private static var folder: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StepPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    fileprivate static func url(for id: String) -> URL {
        folder.appendingPathComponent("\(id).jpg")
    }

    /// Shrinks the picture and saves it. Returns the new photo id.
    static func save(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 1200
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = renderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpeg = resized.jpegData(compressionQuality: 0.8) else { return nil }
        let id = UUID().uuidString
        do {
            try jpeg.write(to: url(for: id), options: [.atomic])
            return id
        } catch {
            return nil
        }
    }

    /// Draws at 1 pixel per point, so "1200" really means 1200 pixels
    /// (the default would multiply by the screen's 2x or 3x).
    private static func renderer(size: CGSize) -> UIGraphicsImageRenderer {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        return UIGraphicsImageRenderer(size: size, format: format)
    }

    /// Decoded pictures, kept in memory so views don't read the file on every redraw.
    private static let cache: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 48 * 1024 * 1024
        return cache
    }()

    /// The photo, ready to show. `maxPoints` is roughly how big it appears on
    /// screen; the picture is shrunk to that, so small thumbnails stay light.
    static func image(_ id: String?, maxPoints: CGFloat? = nil) -> UIImage? {
        guard let id else { return nil }
        let pixels = Int(((maxPoints ?? 0) * screenScale).rounded())
        let key = "\(id)#\(pixels)" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let fileURL = url(for: id)
        let image: UIImage?
        if pixels > 0 {
            image = thumbnail(at: fileURL, maxPixels: pixels)
        } else {
            image = UIImage(contentsOfFile: fileURL.path)
        }
        if let image, let cg = image.cgImage {
            cache.setObject(image, forKey: key, cost: cg.bytesPerRow * cg.height)
        }
        return image
    }

    /// Pixels per point to allow for (iPhones are 3x, iPads 2x).
    private static let screenScale: CGFloat = 3

    private static func thumbnail(at url: URL, maxPixels: Int) -> UIImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        let options = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// Forgets the cached pictures after a photo changes. NSCache can't list
    /// its keys to find one photo's sizes, and photos change rarely, so it clears all.
    fileprivate static func forgetCachedPictures() {
        cache.removeAllObjects()
    }

    static func delete(_ id: String?) {
        guard let id else { return }
        try? FileManager.default.removeItem(at: url(for: id))
        forgetCachedPictures()
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
        cache.removeAllObjects()
    }
}

extension PhotoStore {
    /// The saved JPEG bytes, for sending to linked phones.
    static func jpegData(_ id: String) -> Data? {
        try? Data(contentsOf: url(for: id))
    }

    /// Saves JPEG bytes that came from another device, under the same id.
    static func store(_ jpeg: Data, id: String) {
        try? jpeg.write(to: url(for: id), options: [.atomic])
        forgetCachedPictures()
    }

    static func exists(_ id: String) -> Bool {
        FileManager.default.fileExists(atPath: url(for: id).path)
    }

    /// Saves a smaller photo, for photo proof (keeps uploads light).
    static func saveSmall(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 800
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = renderer(size: size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let jpeg = resized.jpegData(compressionQuality: 0.7) else { return nil }
        let id = UUID().uuidString
        store(jpeg, id: id)
        return id
    }
}
