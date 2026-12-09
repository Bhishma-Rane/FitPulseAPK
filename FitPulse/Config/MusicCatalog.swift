//
//  MusicCatalog.swift
//  WorkoutTracker
//
//  Where the in-app "Downloaded Songs" list comes from. The app fetches a
//  small JSON manifest from your GitHub repo; each entry points at an .mp3
//  in the same repo. Users just tap a download button — no files to move.
//
//  To add or change songs: put the .mp3 in the repo's `Music/` folder, add an
//  entry to `Music/songs.json`, and commit. The app picks it up next time the
//  Music tab opens. (The repo must be PUBLIC for raw.githubusercontent.com
//  links to work from the app.)
//

import Foundation

enum MusicCatalog {

    /// JSON array of `SongCatalogEntry` values.
    static let manifestURL = URL(string: "https://raw.githubusercontent.com/Bhishma-Rane/FitPulse/main/Music/songs.json")!

    /// Shown before the manifest has ever loaded (first launch, offline).
    static let builtIn: [SongCatalogEntry] = [
        SongCatalogEntry(
            id: "workout-beats",
            title: "Workout Beats",
            artist: "FitPulse",
            url: URL(string: "https://raw.githubusercontent.com/Bhishma-Rane/FitPulse/main/Music/workout-beats.mp3")!
        )
    ]
}
