//
//  ExerciseLibrary.swift
//  WorkoutTracker
//
//  A bundled, offline exercise reference (name, official step-by-step
//  instructions, and two image frames used to fake a looping GIF) sourced
//  from the free-exercise-db project (public domain / MIT-licensed data,
//  https://github.com/yuhonas/free-exercise-db). No API key, no network
//  dependency for the text; only the two demo images are fetched lazily
//  over HTTPS from GitHub's raw content CDN.
//
//  Exercise names in this app come from free-text AI generation or manual
//  entry, so they won't always match the library's naming exactly (e.g.
//  "Bodyweight Squats" vs "Bodyweight Squat"). `ExerciseLibrary.match(for:)`
//  does simple normalized/token-overlap matching to find the closest entry,
//  and returns nil rather than a wrong guess if nothing scores well enough.
//

import Foundation

struct LibraryExercise: Decodable {
    var name: String
    var instructions: [String]
    var images: [String]

    /// Full HTTPS URLs for this exercise's demo frames, hosted on GitHub's
    /// raw content CDN (no key, no rate-limit concerns for this volume).
    var imageURLs: [URL] {
        let base = "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/"
        return images.compactMap { path in
            guard let encoded = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { return nil }
            return URL(string: base + encoded)
        }
    }
}

enum ExerciseLibrary {

    private static let entries: [LibraryExercise] = {
        guard
            let url = Bundle.main.url(forResource: "ExerciseLibrary", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode([LibraryExercise].self, from: data)
        else {
            return []
        }
        return decoded
    }()

    /// Indexed by a normalized version of the name for fast exact/near
    /// lookups before falling back to token-overlap scoring.
    private static let byNormalizedName: [String: LibraryExercise] = {
        Dictionary(entries.map { (normalize($0.name), $0) }, uniquingKeysWith: { first, _ in first })
    }()

    private static func normalize(_ s: String) -> String {
        s.lowercased()
            .replacingOccurrences(of: "-", with: " ")
            .components(separatedBy: CharacterSet.alphanumerics.inverted.union(.whitespaces))
            .joined()
            .trimmingCharacters(in: .whitespaces)
    }

    private static func tokens(_ s: String) -> Set<String> {
        Set(s.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 2 }) // drop tiny/noise tokens like "of", "a"
    }

    /// Finds the closest library entry for a user/AI-generated exercise
    /// name, or nil if nothing matches well enough to show confidently.
    static func match(for exerciseName: String) -> LibraryExercise? {
        guard !entries.isEmpty else { return nil }

        let normalized = normalize(exerciseName)
        if let exact = byNormalizedName[normalized] { return exact }

        let queryTokens = tokens(exerciseName)
        guard !queryTokens.isEmpty else { return nil }

        var best: (entry: LibraryExercise, score: Double)?
        for entry in entries {
            let entryTokens = tokens(entry.name)
            guard !entryTokens.isEmpty else { continue }
            let overlap = queryTokens.intersection(entryTokens).count
            guard overlap > 0 else { continue }
            // Jaccard-style score, weighted toward covering the query fully
            // (e.g. "squat" alone shouldn't outrank "bodyweight squat" for
            // a query of "bodyweight squat").
            let score = Double(overlap) / Double(queryTokens.union(entryTokens).count)
                + Double(overlap) / Double(queryTokens.count) * 0.5
            if best == nil || score > best!.score {
                best = (entry, score)
            }
        }

        // Require a reasonably confident match; otherwise it's better to
        // show nothing than the wrong exercise's demo/instructions.
        guard let best, best.score > 0.35 else { return nil }
        return best.entry
    }
}
