import Foundation

actor TemporaryImageStore {
    private var urls: Set<URL> = []

    func track(_ url: URL) {
        urls.insert(url)
    }

    func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        urls.remove(url)
    }

    func cleanupAll() {
        for url in urls {
            try? FileManager.default.removeItem(at: url)
        }
        urls.removeAll()
    }
}
