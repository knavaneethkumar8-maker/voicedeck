import Foundation
import AppKit

struct Recording: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var fileName: String
    var date: Date
    var duration: TimeInterval
}

struct Playlist: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var recordingIDs: [UUID] = []
}

@Observable
final class Store {
    var recordings: [Recording] = []
    var playlists: [Playlist] = []

    @ObservationIgnored private let base: URL
    @ObservationIgnored let dir: URL

    private struct DB: Codable { var recordings: [Recording]; var playlists: [Playlist] }

    init() {
        base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("VoiceDeck")
        dir = base.appendingPathComponent("Recordings")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: base.appendingPathComponent("library.json")),
           let db = try? JSONDecoder().decode(DB.self, from: data) {
            recordings = db.recordings; playlists = db.playlists
        }
    }

    private func save() {
        let enc = JSONEncoder(); enc.outputFormatting = .prettyPrinted
        if let data = try? enc.encode(DB(recordings: recordings, playlists: playlists)) {
            try? data.write(to: base.appendingPathComponent("library.json"))
        }
    }

    func url(for r: Recording) -> URL { dir.appendingPathComponent(r.fileName) }
    func urls(_ ids: Set<UUID>) -> [URL] { recordings.filter { ids.contains($0.id) }.map(url(for:)) }

    func recordings(in playlistID: UUID) -> [Recording] {
        guard let p = playlists.first(where: { $0.id == playlistID }) else { return [] }
        return p.recordingIDs.compactMap { id in recordings.first { $0.id == id } }
    }

    // MARK: Recordings
    func importRecording(tempURL: URL, duration: TimeInterval) {
        let id = UUID()
        let name = "\(id.uuidString).m4a"
        do { try FileManager.default.moveItem(at: tempURL, to: dir.appendingPathComponent(name)) } catch { return }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH.mm.ss"
        recordings.insert(Recording(id: id, title: "Recording \(f.string(from: Date()))",
                                    fileName: name, date: Date(), duration: duration), at: 0)
        save()
    }

    func rename(_ id: UUID, to title: String) {
        guard let i = recordings.firstIndex(where: { $0.id == id }), !title.isEmpty else { return }
        recordings[i].title = title; save()
    }

    func delete(_ ids: Set<UUID>) {
        for r in recordings where ids.contains(r.id) { try? FileManager.default.removeItem(at: url(for: r)) }
        recordings.removeAll { ids.contains($0.id) }
        for i in playlists.indices { playlists[i].recordingIDs.removeAll { ids.contains($0) } }
        save()
    }

    // MARK: Playlists
    @discardableResult
    func createPlaylist(_ name: String) -> UUID {
        let p = Playlist(name: name.isEmpty ? "Untitled Playlist" : name)
        playlists.append(p); save(); return p.id
    }
    func deletePlaylist(_ id: UUID) { playlists.removeAll { $0.id == id }; save() }
    func add(_ ids: Set<UUID>, to pid: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == pid }) else { return }
        for r in recordings where ids.contains(r.id) && !playlists[i].recordingIDs.contains(r.id) {
            playlists[i].recordingIDs.append(r.id)
        }
        save()
    }
    func remove(_ ids: Set<UUID>, from pid: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == pid }) else { return }
        playlists[i].recordingIDs.removeAll { ids.contains($0) }; save()
    }
    func move(in pid: UUID, from: IndexSet, to: Int) {
        guard let i = playlists.firstIndex(where: { $0.id == pid }) else { return }
        playlists[i].recordingIDs.move(fromOffsets: from, toOffset: to); save()
    }

    // MARK: Export
    @discardableResult
    func export(_ ids: Set<UUID>, to folder: URL) -> [URL] {
        var out: [URL] = []
        for r in recordings where ids.contains(r.id) {
            let safe = r.title.replacingOccurrences(of: "/", with: "-").replacingOccurrences(of: ":", with: "-")
            var dest = folder.appendingPathComponent("\(safe).m4a"); var n = 2
            while FileManager.default.fileExists(atPath: dest.path) {
                dest = folder.appendingPathComponent("\(safe) \(n).m4a"); n += 1
            }
            if (try? FileManager.default.copyItem(at: url(for: r), to: dest)) != nil { out.append(dest) }
        }
        return out
    }
}
