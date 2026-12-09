//
//  MusicPlayerManager.swift
//  WorkoutTracker
//
//  Plays music while you work out from either of two sources:
//
//   • Downloaded songs — MP3s the app downloaded itself (see
//     DownloadedSongsManager), played with AVPlayer. No Apple Music or
//     permissions needed.
//   • Apple Music / the device library — via MPMusicPlayerController, the
//     same player as the stock Music app. Needs an NSAppleMusicUsageDescription
//     entry in the target's Info settings (checked before asking, since
//     requesting access without it crashes the app).
//
//  Only one source plays at a time; starting one stops the other. The
//  play/pause/next/previous controls act on whichever is active.
//
//  For downloaded songs to keep playing with the screen locked, add the
//  "Audio, AirPlay, and Picture in Picture" Background Mode in Xcode
//  (Signing & Capabilities).
//

import Foundation
import MediaPlayer
import AVFoundation
import Observation

/// A downloaded song with the file it plays from.
struct DownloadedTrack: Identifiable, Hashable {
    let entry: SongCatalogEntry
    let url: URL
    var id: String { entry.id }
}

enum PlaybackSource {
    case appleMusic
    case downloaded
}

@Observable
final class MusicPlayerManager {

    private let player = MPMusicPlayerController.systemMusicPlayer

    private(set) var source: PlaybackSource = .appleMusic
    var isPlaying: Bool = false
    var nowPlayingTitle: String?
    var nowPlayingArtist: String?
    var artwork: MPMediaItemArtwork?
    var authorizationStatus: MPMediaLibraryAuthorizationStatus = MPMediaLibrary.authorizationStatus()

    // Downloaded-song playback state.
    private var avPlayer: AVPlayer?
    private var queue: [DownloadedTrack] = []
    private var queueIndex = 0
    private var trackEndObserver: NSObjectProtocol?
    private var remoteCommandsConfigured = false

    private var nowPlayingObserver: NSObjectProtocol?
    private var playbackStateObserver: NSObjectProtocol?

    /// True when the target declares why it needs the music library.
    /// Requesting access without this key is a hard crash.
    static var isLibraryConfigured: Bool {
        let value = Bundle.main.object(forInfoDictionaryKey: "NSAppleMusicUsageDescription") as? String
        return value?.isEmpty == false
    }

    init() {
        let center = NotificationCenter.default
        nowPlayingObserver = center.addObserver(
            forName: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player, queue: .main
        ) { [weak self] _ in self?.refreshNowPlaying() }

        playbackStateObserver = center.addObserver(
            forName: .MPMusicPlayerControllerPlaybackStateDidChange, object: player, queue: .main
        ) { [weak self] _ in
            guard let self, self.source == .appleMusic else { return }
            self.isPlaying = self.player.playbackState == .playing
        }

        player.beginGeneratingPlaybackNotifications()
        refreshNowPlaying()
    }

    deinit {
        player.endGeneratingPlaybackNotifications()
        if let nowPlayingObserver { NotificationCenter.default.removeObserver(nowPlayingObserver) }
        if let playbackStateObserver { NotificationCenter.default.removeObserver(playbackStateObserver) }
        if let trackEndObserver { NotificationCenter.default.removeObserver(trackEndObserver) }
    }

    func requestAuthorization() async {
        guard Self.isLibraryConfigured else { return }
        let status = await MPMediaLibrary.requestAuthorization()
        await MainActor.run { authorizationStatus = status }
    }

    /// The downloaded song currently loaded, if the downloaded source is active.
    var currentDownloadedID: String? {
        guard source == .downloaded, queue.indices.contains(queueIndex) else { return nil }
        return queue[queueIndex].id
    }

    // MARK: - Controls (route to the active source)

    func play() {
        if source == .downloaded { avPlayer?.play() } else { player.play() }
        isPlaying = true
    }

    func pause() {
        if source == .downloaded { avPlayer?.pause() } else { player.pause() }
        isPlaying = false
    }

    func togglePlayPause() { isPlaying ? pause() : play() }

    func skipToNext() {
        if source == .downloaded {
            guard !queue.isEmpty else { return }
            queueIndex = (queueIndex + 1) % queue.count
            startCurrentTrack()
        } else {
            player.skipToNextItem()
            refreshNowPlaying()
        }
    }

    func skipToPrevious() {
        if source == .downloaded {
            guard !queue.isEmpty else { return }
            // Like most players: restart the song if it's already a few seconds in.
            if let seconds = avPlayer?.currentTime().seconds, seconds > 3 {
                avPlayer?.seek(to: .zero)
            } else {
                queueIndex = (queueIndex - 1 + queue.count) % queue.count
                startCurrentTrack()
            }
        } else {
            player.skipToPreviousItem()
            refreshNowPlaying()
        }
    }

    // MARK: - Apple Music / library

    /// Plays a chosen collection of media items (e.g. from the media picker).
    func play(items: [MPMediaItem]) {
        stopDownloadedPlayback()
        source = .appleMusic
        let collection = MPMediaItemCollection(items: items)
        player.setQueue(with: collection)
        player.play()
        isPlaying = true
    }

    // MARK: - Downloaded songs

    /// Plays downloaded songs from `index`, looping through the list.
    func playDownloaded(_ tracks: [DownloadedTrack], startAt index: Int = 0) {
        guard tracks.indices.contains(index) else { return }
        player.pause()   // stop the system Music player if it was going
        source = .downloaded
        queue = tracks
        queueIndex = index
        configureAudioSession()
        configureRemoteCommandsIfNeeded()
        startCurrentTrack()
    }

    private func startCurrentTrack() {
        guard queue.indices.contains(queueIndex) else { return }
        let track = queue[queueIndex]
        let item = AVPlayerItem(url: track.url)

        if let trackEndObserver { NotificationCenter.default.removeObserver(trackEndObserver) }
        trackEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            guard let self, !self.queue.isEmpty else { return }
            // Loop the whole list (and a single song loops itself).
            self.queueIndex = (self.queueIndex + 1) % self.queue.count
            self.startCurrentTrack()
        }

        if let avPlayer {
            avPlayer.replaceCurrentItem(with: item)
        } else {
            avPlayer = AVPlayer(playerItem: item)
        }
        avPlayer?.play()

        isPlaying = true
        nowPlayingTitle = track.entry.title
        nowPlayingArtist = track.entry.artist
        artwork = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: track.entry.title,
            MPMediaItemPropertyArtist: track.entry.artist ?? "FitPulse",
            MPNowPlayingInfoPropertyPlaybackRate: 1.0
        ]
    }

    private func stopDownloadedPlayback() {
        avPlayer?.pause()
        avPlayer?.replaceCurrentItem(with: nil)
        queue = []
        queueIndex = 0
        if let trackEndObserver {
            NotificationCenter.default.removeObserver(trackEndObserver)
            self.trackEndObserver = nil
        }
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    /// Lock-screen / Control Center buttons for downloaded-song playback.
    private func configureRemoteCommandsIfNeeded() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let commands = MPRemoteCommandCenter.shared()
        commands.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.play() }
            return .success
        }
        commands.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.pause() }
            return .success
        }
        commands.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.togglePlayPause() }
            return .success
        }
        commands.nextTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.skipToNext() }
            return .success
        }
        commands.previousTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.skipToPrevious() }
            return .success
        }
    }

    // MARK: - Now playing (system player)

    private func refreshNowPlaying() {
        guard source == .appleMusic else { return }
        guard let item = player.nowPlayingItem else {
            nowPlayingTitle = nil
            nowPlayingArtist = nil
            artwork = nil
            return
        }
        nowPlayingTitle = item.title
        nowPlayingArtist = item.artist
        artwork = item.artwork
        isPlaying = player.playbackState == .playing
    }
}
