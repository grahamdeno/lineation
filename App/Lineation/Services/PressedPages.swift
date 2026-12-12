import UIKit

/// Small pictures of the pages a writer has pressed, kept on this iPhone so the Pressed filter can show them.
/// Stored as files in Application Support, never in the poem itself and never sent anywhere.
enum PressedPages {
    struct Page: Identifiable, Equatable {
        let url: URL
        let poemID: UUID
        let date: Date
        var id: URL { url }
    }

    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Pressed", isDirectory: true)
    }

    /// Keeps a picture of the page, about a third of full size, named by poem and time.
    static func keep(_ image: UIImage, poemID: UUID, at date: Date = .now) {
        let width: CGFloat = 360
        let size = CGSize(width: width, height: width * image.size.height / max(image.size.width, 1))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 2
        let small = UIGraphicsImageRenderer(size: size, format: f).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = small.jpegData(compressionQuality: 0.85) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let name = "\(poemID.uuidString)_\(Int(date.timeIntervalSince1970 * 1000)).jpg"
        try? data.write(to: folder.appendingPathComponent(name), options: [.atomic, .completeFileProtection])
        // The newest six pages of each poem are kept.
        for old in all().filter({ $0.poemID == poemID }).dropFirst(6) { try? FileManager.default.removeItem(at: old.url) }
    }

    /// Every kept page, newest first.
    static func all() -> [Page] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return urls.compactMap { url -> Page? in
            let parts = url.deletingPathExtension().lastPathComponent.split(separator: "_")
            guard parts.count == 2, let id = UUID(uuidString: String(parts[0])), let t = Double(parts[1]) else { return nil }
            // Names carry milliseconds; pages kept by build 1011's first version carried seconds.
            return Page(url: url, poemID: id, date: Date(timeIntervalSince1970: t > 10_000_000_000 ? t / 1000 : t))
        }
        .sorted { $0.date > $1.date }
    }

    /// Removes a poem's pages, when the poem itself is deleted for good.
    static func remove(poemID: UUID) {
        for p in all() where p.poemID == poemID { try? FileManager.default.removeItem(at: p.url) }
    }
}
