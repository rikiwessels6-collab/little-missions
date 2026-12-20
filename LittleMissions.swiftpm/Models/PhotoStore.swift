import UIKit

/// Saves step photos as small JPEG files on this device.
enum PhotoStore {
    private static var folder: URL {
        let url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StepPhotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private static func url(for id: String) -> URL {
        folder.appendingPathComponent("\(id).jpg")
    }

    /// Shrinks the picture and saves it. Returns the new photo id.
    static func save(_ data: Data) -> String? {
        guard let image = UIImage(data: data) else { return nil }
        let maxSide: CGFloat = 1200
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in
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

    static func image(_ id: String?) -> UIImage? {
        guard let id else { return nil }
        return UIImage(contentsOfFile: url(for: id).path)
    }

    static func delete(_ id: String?) {
        guard let id else { return }
        try? FileManager.default.removeItem(at: url(for: id))
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }
}
