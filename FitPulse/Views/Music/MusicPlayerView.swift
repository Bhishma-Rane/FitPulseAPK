//
//  MusicPlayerView.swift
//  WorkoutTracker
//
//  Music for your workout. Two sources, shown as two cards:
//   1. Downloaded Songs — a numbered list of free workout tracks; tap the
//      download button once and they play offline. For anyone without Apple
//      Music or a local library.
//   2. Apple Music & Library — pick songs from the device. Permission is only
//      requested when you tap this, so people who don't use it never see a
//      prompt.
//

import SwiftUI
import MediaPlayer

struct MusicPlayerView: View {
    @Environment(MusicPlayerManager.self) private var music
    @Environment(DownloadedSongsManager.self) private var songs

    @State private var showPicker = false
    @State private var libraryMessage: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    nowPlaying
                    downloadedSongsCard
                        .tutorialTarget(.downloadedSongs)
                    libraryCard
                }
                .padding()
            }
            .navigationTitle("Music")
            .task { await songs.refreshCatalog() }
            .sheet(isPresented: $showPicker) {
                MediaPickerRepresentable { items in
                    if !items.isEmpty { music.play(items: items) }
                }
            }
            .alert("Music library unavailable", isPresented: Binding(
                get: { libraryMessage != nil },
                set: { if !$0 { libraryMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(libraryMessage ?? "")
            }
            .alert("Download failed", isPresented: Binding(
                get: { songs.errorMessage != nil },
                set: { if !$0 { songs.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(songs.errorMessage ?? "")
            }
        }
    }

    // MARK: - Now playing

    private var nowPlaying: some View {
        VStack(spacing: 18) {
            artworkView
                .frame(width: 200, height: 200)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(radius: 12, y: 6)

            VStack(spacing: 4) {
                Text(music.nowPlayingTitle ?? "Nothing Playing")
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                if let artist = music.nowPlayingArtist {
                    Text(artist)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 40) {
                Button { music.skipToPrevious() } label: {
                    Image(systemName: "backward.fill").font(.title2)
                }
                Button { music.togglePlayPause() } label: {
                    Image(systemName: music.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 58))
                }
                Button { music.skipToNext() } label: {
                    Image(systemName: "forward.fill").font(.title2)
                }
            }
            .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var artworkView: some View {
        if let artwork = music.artwork,
           let image = artwork.image(at: CGSize(width: 200, height: 200)) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(LinearGradient(colors: [.purple, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "music.note")
                    .font(.system(size: 64))
                    .foregroundStyle(.white.opacity(0.85))
            }
        }
    }

    // MARK: - Downloaded songs

    private var downloadedSongsCard: some View {
        let list = songs.songList
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Downloaded Songs", systemImage: "arrow.down.circle.fill")
                    .font(.headline)
                Spacer()
                if songs.isLoadingCatalog { ProgressView() }
            }
            Text("No Apple Music? Tap the download button once — the song is saved on your phone and plays offline.")
                .font(.caption)
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(Array(list.enumerated()), id: \.element.id) { index, entry in
                    SongRow(number: index + 1, entry: entry)
                    if index < list.count - 1 { Divider() }
                }
            }

            if let note = songs.catalogNote {
                Text(note)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if songs.downloadedTracks.count > 1 {
                Button {
                    music.playDownloaded(songs.downloadedTracks)
                } label: {
                    Label("Play All", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .cardStyle()
    }

    // MARK: - Apple Music / library

    private var libraryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Apple Music & Library", systemImage: "music.note.list")
                .font(.headline)
            Text("Have songs on this device or in Apple Music? Pick them here.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button {
                Task { await openLibraryPicker() }
            } label: {
                Label("Choose from Library", systemImage: "music.note.list")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
        .cardStyle()
    }

    private func openLibraryPicker() async {
        guard MusicPlayerManager.isLibraryConfigured else {
            libraryMessage = "Library access isn't set up in this build (the target's Info settings are missing NSAppleMusicUsageDescription). Downloaded Songs above still work."
            return
        }
        if music.authorizationStatus != .authorized {
            await music.requestAuthorization()
        }
        if music.authorizationStatus == .authorized {
            showPicker = true
        } else {
            libraryMessage = "Allow access in Settings › Privacy & Security › Media & Apple Music, or use Downloaded Songs above."
        }
    }
}

/// One numbered row in the Downloaded Songs list.
private struct SongRow: View {
    @Environment(MusicPlayerManager.self) private var music
    @Environment(DownloadedSongsManager.self) private var songs

    let number: Int
    let entry: SongCatalogEntry

    var body: some View {
        let isDownloaded = songs.isDownloaded(entry)
        let downloadProgress = songs.progress[entry.id]
        let isCurrent = music.currentDownloadedID == entry.id

        HStack(spacing: 12) {
            Text("\(number).")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 26, alignment: .trailing)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                if let artist = entry.artist {
                    Text(artist)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            if isCurrent && music.isPlaying {
                Image(systemName: "waveform")
                    .foregroundStyle(Color.accentColor)
            }

            if let downloadProgress {
                ProgressView(value: downloadProgress)
                    .progressViewStyle(.circular)
                    .frame(width: 26, height: 26)
            } else if isDownloaded {
                Menu {
                    Button("Play", systemImage: "play.fill") { play() }
                    Button("Remove Download", systemImage: "trash", role: .destructive) { songs.remove(entry) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.title3)
                }
            } else {
                Button {
                    Task { await songs.download(entry) }
                } label: {
                    Image(systemName: "arrow.down.circle")
                        .font(.title3)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
            }
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture {
            if isDownloaded {
                play()
            } else if downloadProgress == nil {
                Task { await songs.download(entry) }
            }
        }
    }

    private func play() {
        let tracks = songs.downloadedTracks
        if let index = tracks.firstIndex(where: { $0.id == entry.id }) {
            music.playDownloaded(tracks, startAt: index)
        }
    }
}

/// UIKit bridge for MPMediaPickerController, letting the user choose songs
/// or a playlist from their own library.
struct MediaPickerRepresentable: UIViewControllerRepresentable {
    var onSelect: ([MPMediaItem]) -> Void

    func makeUIViewController(context: Context) -> MPMediaPickerController {
        let picker = MPMediaPickerController(mediaTypes: .music)
        picker.allowsPickingMultipleItems = true
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: MPMediaPickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onSelect: onSelect) }

    final class Coordinator: NSObject, MPMediaPickerControllerDelegate {
        let onSelect: ([MPMediaItem]) -> Void
        init(onSelect: @escaping ([MPMediaItem]) -> Void) { self.onSelect = onSelect }

        func mediaPicker(_ mediaPicker: MPMediaPickerController, didPickMediaItems mediaItemCollection: MPMediaItemCollection) {
            onSelect(mediaItemCollection.items)
            mediaPicker.dismiss(animated: true)
        }

        func mediaPickerDidCancel(_ mediaPicker: MPMediaPickerController) {
            mediaPicker.dismiss(animated: true)
        }
    }
}
