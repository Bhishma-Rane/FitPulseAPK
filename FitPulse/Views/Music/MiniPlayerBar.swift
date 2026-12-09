//
//  MiniPlayerBar.swift
//  WorkoutTracker
//
//  Small persistent control that can be dropped into the workout screens so
//  music keeps going without leaving the Workout tab.
//

import SwiftUI

struct MiniPlayerBar: View {
    @Environment(MusicPlayerManager.self) private var music

    var body: some View {
        if music.nowPlayingTitle != nil {
            HStack(spacing: 12) {
                Image(systemName: "music.note")
                    .foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text(music.nowPlayingTitle ?? "")
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                    if let artist = music.nowPlayingArtist {
                        Text(artist).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
                Button { music.togglePlayPause() } label: {
                    Image(systemName: music.isPlaying ? "pause.fill" : "play.fill")
                }
                Button { music.skipToNext() } label: {
                    Image(systemName: "forward.fill")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal)
        }
    }
}
