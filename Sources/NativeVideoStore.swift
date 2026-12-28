import SwiftUI
import AVFoundation
import MediaPlayer
import Combine

@MainActor final class NativeVideoStore: ObservableObject {
    static let shared = NativeVideoStore()
    @Published private(set) var entries: [NativeVideo] = []
    @Published private(set) var currentID: UUID?
    @Published private(set) var playing = false
    @Published var message = ""
    @Published var carPlayStatus = "CarPlay test scene is not connected."
    let player = AVPlayer()
    private var endToken: NSObjectProtocol?
    private var timeToken: Any?
    private var statusObservation: NSKeyValueObservation?
    private var rateObservation: NSKeyValueObservation?
    private var remoteTargets: [(MPRemoteCommand, Any)] = []
    private var isNativeActive = false
    private init() {
        if let data = UserDefaults.standard.data(forKey: "native.queue.v1"),
           let decoded = try? JSONDecoder().decode([NativeVideo].self, from: data) { entries = decoded }
        player.allowsExternalPlayback = true
        player.usesExternalPlaybackWhileExternalScreenIsActive = true
        rateObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.playing = self.player.timeControlStatus == .playing
                self.publishNowPlaying()
            }
        }
        timeToken = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main) { [weak self] _ in
            Task { @MainActor in self?.publishNowPlaying() }
        }
        configureRemoteCommands()
    }
    var current: NativeVideo? { entries.first { $0.id == currentID } }
    var position: Int? { entries.firstIndex { $0.id == currentID } }
    var canPrevious: Bool { (position ?? 0) > 0 }
    var canNext: Bool { position.map { $0 + 1 < entries.count } ?? false }

    func importMovie(_ source: URL) {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        do {
            let base = try FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            let folder = base.appendingPathComponent("ImportedVideos", isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: nil)
            let id = UUID()
            let filename = id.uuidString + "." + (source.pathExtension.isEmpty ? "mov" : source.pathExtension)
            try FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(filename))
            let item = NativeVideo(id: id, title: source.deletingPathExtension().lastPathComponent, location: filename, local: true)
            entries.append(item); persist(); message = ""
        } catch { message = "Import failed: \(error.localizedDescription)" }
    }

    @discardableResult func addURL(_ input: String, title: String) -> Bool {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https", let host = url.host?.lowercased(),
              !host.contains("youtube"), host != "youtu.be", !host.contains("googlevideo"),
              ["mp4", "mov", "m4v", "m3u8"].contains(url.pathExtension.lowercased()) else {
            message = "Use an authorized HTTPS MP4, MOV, M4V or HLS (.m3u8) URL, not a YouTube link."
            return false
        }
        let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        entries.append(.init(id: UUID(), title: name.isEmpty ? url.deletingPathExtension().lastPathComponent : name, location: trimmed, local: false))
        persist(); message = ""; return true
    }

    func select(_ item: NativeVideo, play: Bool = true) {
        guard entries.contains(item), let url = item.url else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { message = "Audio session: \(error.localizedDescription)" }
        player.pause()
        let asset = AVPlayerItem(url: url)
        currentID = item.id
        isNativeActive = true
        player.replaceCurrentItem(with: asset)
        statusObservation = asset.observe(\.status, options: [.new]) { [weak self, weak asset] _, _ in
            Task { @MainActor in
                guard let self = self, let asset = asset, self.player.currentItem === asset else { return }
                if asset.status == .failed { self.message = asset.error?.localizedDescription ?? "Video could not be played."; self.player.pause() }
            }
        }
        if let endToken = endToken { NotificationCenter.default.removeObserver(endToken) }
        endToken = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: asset, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.player.pause(); self?.publishNowPlaying() }
        }
        message = ""
        if play { player.play() }
        publishNowPlaying()
    }
    func previous() { if let p = position, p > 0 { select(entries[p - 1]) } }
    func next() { if let p = position, p + 1 < entries.count { select(entries[p + 1]) } }
    func toggle() {
        guard current != nil, player.currentItem != nil else { return }
        isNativeActive = true
        if player.timeControlStatus == .playing || player.timeControlStatus == .waitingToPlayAtSpecifiedRate { player.pause() }
        else {
            if let item = player.currentItem, item.duration.seconds.isFinite, player.currentTime().seconds >= item.duration.seconds - 0.1 { player.seek(to: .zero) }
            player.play()
        }
        publishNowPlaying()
    }
    func stop() {
        player.pause(); isNativeActive = false
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        refreshCommands()
    }
    func remove(_ item: NativeVideo) {
        if currentID == item.id {
            stop(); player.replaceCurrentItem(with: nil); currentID = nil
        }
        entries.removeAll { $0.id == item.id }; persist()
        if item.local, let url = item.url { try? FileManager.default.removeItem(at: url) }
    }
    private func persist() { UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: "native.queue.v1") }
    private func configureRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        func register(_ command: MPRemoteCommand, _ action: @escaping @MainActor (NativeVideoStore) -> Void) {
            let target = command.addTarget { [weak self] _ in
                Task { @MainActor in if let self = self, self.isNativeActive { action(self) } }
                return .success
            }
            remoteTargets.append((command, target))
        }
        register(c.nextTrackCommand) { $0.next() }
        register(c.previousTrackCommand) { $0.previous() }
        register(c.togglePlayPauseCommand) { $0.toggle() }
        register(c.playCommand) { $0.player.play() }
        register(c.pauseCommand) { $0.player.pause() }
        refreshCommands()
    }
    private func refreshCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.nextTrackCommand.isEnabled = isNativeActive && canNext
        c.previousTrackCommand.isEnabled = isNativeActive && canPrevious
        c.playCommand.isEnabled = isNativeActive; c.pauseCommand.isEnabled = isNativeActive
        c.togglePlayPauseCommand.isEnabled = isNativeActive
    }
    private func publishNowPlaying() {
        guard isNativeActive, let current = current else { return }
        var info: [String: Any] = [MPMediaItemPropertyTitle: current.title,
                                  MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.video.rawValue,
                                  MPNowPlayingInfoPropertyPlaybackRate: player.rate]
        let elapsed = player.currentTime().seconds
        if elapsed.isFinite { info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed }
        if let duration = player.currentItem?.duration.seconds, duration.isFinite { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        refreshCommands()
    }
}
