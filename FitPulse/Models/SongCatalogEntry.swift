//
//  SongCatalogEntry.swift
//  WorkoutTracker
//
//  One song in the downloadable "Downloaded Songs" list. The list itself is
//  a small JSON file hosted on GitHub (see Config/MusicCatalog.swift and the
//  Music/ folder), so new tracks can be added without shipping an app update.
//

import Foundation

struct SongCatalogEntry: Codable, Identifiable, Hashable {
    /// Stable, unique id (also used for the on-disk file name), e.g. "workout-beats".
    var id: String
    var title: String
    var artist: String?
    /// Direct https link to the audio file (an .mp3 on GitHub's raw host).
    var url: URL
}
