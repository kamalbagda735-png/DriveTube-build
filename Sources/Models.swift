import Foundation
import SwiftUI

struct YouTubeEntry: Codable, Identifiable, Equatable {
    let id: String
    var title: String
    static func videoID(from text: String) -> String? {
        let input = text.trimmingCharacters(in: .whitespacesAndNewlines)
        func valid(_ value: String?) -> String? {
            guard let value = value, value.range(of: "^[A-Za-z0-9_-]{11}$", options: .regularExpression) != nil else { return nil }
            return value
        }
        if let direct = valid(input) { return direct }
        guard let url = URLComponents(string: input), let host = url.host?.lowercased(),
              ["https", "http"].contains(url.scheme?.lowercased() ?? "") else { return nil }
        let segments = url.path.split(separator: "/").map(String.init)
        if host == "youtu.be" { return valid(segments.first) }
        guard ["youtube.com", "www.youtube.com", "m.youtube.com", "music.youtube.com"].contains(host) else { return nil }
        if url.path == "/watch" { return valid(url.queryItems?.first(where: { $0.name == "v" })?.value) }
        if segments.count == 2, ["shorts", "embed", "live"].contains(segments[0]) { return valid(segments[1]) }
        return nil
    }
    var watchURL: URL { URL(string: "https://www.youtube.com/watch?v=\(id)")! }
}

@MainActor final class YouTubeQueue: ObservableObject {
    @Published private(set) var entries: [YouTubeEntry] = []
    @Published private(set) var selectedID: String?
    @Published var message = ""
    private let storage = UserDefaults.standard
    init() {
        if let data = storage.data(forKey: "youtube.queue.v1"),
           let decoded = try? JSONDecoder().decode([YouTubeEntry].self, from: data) {
            entries = decoded.filter { YouTubeEntry.videoID(from: $0.id) == $0.id }
        }
        selectedID = storage.string(forKey: "youtube.selected.v1")
        if current == nil { selectedID = entries.first?.id }
    }
    var current: YouTubeEntry? { entries.first { $0.id == selectedID } }
    var position: Int? { entries.firstIndex { $0.id == selectedID } }
    var canPrevious: Bool { (position ?? 0) > 0 }
    var canNext: Bool { position.map { $0 + 1 < entries.count } ?? false }
    @discardableResult func add(_ input: String, title: String) -> Bool {
        guard let id = YouTubeEntry.videoID(from: input) else {
            message = "Enter a YouTube video link or an 11-character video ID."
            return false
        }
        if entries.contains(where: { $0.id == id }) {
            select(id); message = "Already in your queue."; return true
        }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        entries.append(.init(id: id, title: name.isEmpty ? "Video \(entries.count + 1)" : name))
        if selectedID == nil { selectedID = id }
        save(); message = ""; return true
    }
    func select(_ id: String) {
        guard entries.contains(where: { $0.id == id }) else { return }
        selectedID = id; save()
    }
    func previous() { if let i = position, i > 0 { select(entries[i - 1].id) } }
    func next() { if let i = position, i + 1 < entries.count { select(entries[i + 1].id) } }
    func remove(_ id: String) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        entries.remove(at: index)
        if selectedID == id { selectedID = entries.isEmpty ? nil : entries[min(index, entries.count - 1)].id }
        save()
    }
    private func save() {
        storage.set(try? JSONEncoder().encode(entries), forKey: "youtube.queue.v1")
        storage.set(selectedID, forKey: "youtube.selected.v1")
    }
}

struct NativeVideo: Identifiable, Codable, Equatable {
    let id: UUID
    let title: String
    let location: String
    let local: Bool
    var url: URL? {
        if local {
            guard let base = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
            return base.appendingPathComponent("ImportedVideos", isDirectory: true).appendingPathComponent(location)
        }
        return URL(string: location)
    }
}
