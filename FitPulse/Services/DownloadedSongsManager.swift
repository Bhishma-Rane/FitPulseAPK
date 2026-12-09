//
//  DownloadedSongsManager.swift
//  WorkoutTracker
//
//  Built-in song library for people who don't use Apple Music. Loads the
//  list of available songs from GitHub, downloads the ones the user taps
//  into the app's own storage (so they play offline), and remembers what's
//  been downloaded. The user never touches a file.
//

import Foundation
import Observation

@Observable
final class DownloadedSongsManager {

    /// Songs offered for download (from the GitHub manifest, cached locally).
    private(set) var catalog: [SongCatalogEntry]
    /// Songs whose files are on this device.
    private(set) var downloaded: [SongCatalogEntry]
    /// 0...1 for songs currently downloading.
    private(set) var progress: [String: Double] = [:]
    private(set) var isLoadingCatalog = false
    /// Soft, non-blocking note (e.g. "offline — showing saved list").
    private(set) var catalogNote: String?
    /// Set when a download fails; the Music screen shows it in an alert.
    var errorMessage: String?

    private let directory: URL
    private let indexURL: URL
    private let catalogCacheURL: URL

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var dir = base.appendingPathComponent("DownloadedSongs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        // Re-downloadable content doesn't belong in iCloud/device backups.
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? dir.setResourceValues(values)

        let indexFile = dir.appendingPathComponent("downloaded.json")
        let catalogFile = dir.appendingPathComponent("catalog.json")
        let decoder = JSONDecoder()

        let cachedCatalog = (try? Data(contentsOf: catalogFile))
            .flatMap { try? decoder.decode([SongCatalogEntry].self, from: $0) } ?? []
        let savedIndex = (try? Data(contentsOf: indexFile))
            .flatMap { try? decoder.decode([SongCatalogEntry].self, from: $0) } ?? []

        directory = dir
        indexURL = indexFile
        catalogCacheURL = catalogFile
        catalog = cachedCatalog.isEmpty ? MusicCatalog.builtIn : cachedCatalog
        // Forget entries whose files have gone missing (e.g. storage cleanup).
        downloaded = savedIndex.filter {
            FileManager.default.fileExists(atPath: Self.fileURL(for: $0, in: dir).path)
        }
    }

    // MARK: - Reading

    /// Everything to show in the list: the catalog, plus anything downloaded
    /// that has since been removed from the catalog (so it stays playable).
    var songList: [SongCatalogEntry] {
        let catalogIDs = Set(catalog.map(\.id))
        return catalog + downloaded.filter { !catalogIDs.contains($0.id) }
    }

    func isDownloaded(_ entry: SongCatalogEntry) -> Bool {
        downloaded.contains { $0.id == entry.id }
    }

    /// Downloaded songs in list order, ready to hand to the player.
    var downloadedTracks: [DownloadedTrack] {
        songList.compactMap { entry in
            guard isDownloaded(entry) else { return nil }
            let url = fileURL(for: entry)
            guard FileManager.default.fileExists(atPath: url.path) else { return nil }
            return DownloadedTrack(entry: entry, url: url)
        }
    }

    // MARK: - Catalog

    @MainActor
    func refreshCatalog() async {
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        do {
            let (data, response) = try await URLSession.shared.data(from: MusicCatalog.manifestURL)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let decoded = try JSONDecoder().decode([SongCatalogEntry].self, from: data)

            // Defensive: https only, and no duplicate ids (they'd break the list).
            var seen = Set<String>()
            let clean = decoded.filter { $0.url.scheme == "https" && seen.insert($0.id).inserted }
            guard !clean.isEmpty else { throw URLError(.cannotParseResponse) }

            catalog = clean
            catalogNote = nil
            try? data.write(to: catalogCacheURL, options: .atomic)
        } catch {
            catalogNote = "Couldn't refresh the song list — showing the saved one."
        }
    }

    // MARK: - Downloading

    @MainActor
    func download(_ entry: SongCatalogEntry) async {
        guard progress[entry.id] == nil, !isDownloaded(entry) else { return }
        progress[entry.id] = 0
        defer { progress[entry.id] = nil }

        let downloader = SongDownloader { [weak self] fraction in
            Task { @MainActor in
                guard let self, self.progress[entry.id] != nil else { return }
                self.progress[entry.id] = fraction
            }
        }
        do {
            let temp = try await downloader.download(entry.url)
            let destination = fileURL(for: entry)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: temp, to: destination)
            downloaded.append(entry)
            saveIndex()
        } catch {
            errorMessage = "Couldn't download “\(entry.title)”. Check your connection and try again."
        }
    }

    func remove(_ entry: SongCatalogEntry) {
        try? FileManager.default.removeItem(at: fileURL(for: entry))
        downloaded.removeAll { $0.id == entry.id }
        saveIndex()
    }

    // MARK: - Storage

    private func fileURL(for entry: SongCatalogEntry) -> URL {
        Self.fileURL(for: entry, in: directory)
    }

    private static func fileURL(for entry: SongCatalogEntry, in directory: URL) -> URL {
        let safeID = entry.id.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? String($0) : "_" }.joined()
        let rawExt = entry.url.pathExtension
        let ext = (!rawExt.isEmpty && rawExt.allSatisfy { $0.isLetter || $0.isNumber }) ? rawExt : "mp3"
        return directory.appendingPathComponent("\(safeID).\(ext)")
    }

    private func saveIndex() {
        guard let data = try? JSONEncoder().encode(downloaded) else { return }
        try? data.write(to: indexURL, options: .atomic)
    }
}

/// One-shot downloader that reports progress and rejects non-200 responses
/// (GitHub answers a missing file with a 404 *page*, which would otherwise be
/// saved as a "song" that can't play).
private final class SongDownloader: NSObject, URLSessionDownloadDelegate {

    private var continuation: CheckedContinuation<URL, Error>?
    private let onProgress: (Double) -> Void
    private var session: URLSession!

    init(onProgress: @escaping (Double) -> Void) {
        self.onProgress = onProgress
        super.init()
        session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
    }

    func download(_ url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            session.downloadTask(with: url).resume()
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64,
                    totalBytesExpectedToWrite: Int64) {
        guard totalBytesExpectedToWrite > 0 else { return }
        onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let http = downloadTask.response as? HTTPURLResponse, http.statusCode != 200 {
            finish(.failure(URLError(.badServerResponse)))
            return
        }
        // The system deletes `location` when this method returns, so move it now.
        let temp = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        do {
            try FileManager.default.moveItem(at: location, to: temp)
            finish(.success(temp))
        } catch {
            finish(.failure(error))
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        if let error { finish(.failure(error)) }
    }

    private func finish(_ result: Result<URL, Error>) {
        session.finishTasksAndInvalidate()
        continuation?.resume(with: result)
        continuation = nil
    }
}
