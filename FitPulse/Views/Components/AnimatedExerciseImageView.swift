//
//  AnimatedExerciseImageView.swift
//  WorkoutTracker
//
//  free-exercise-db ships each exercise as 2 still frames (start/end
//  position) rather than an actual animated GIF. This view downloads and
//  caches both with AsyncImage, then flips between them on a timer to
//  approximate a looping demo animation — the same trick most fitness
//  apps use for this exact dataset.
//

import SwiftUI
import Combine

struct AnimatedExerciseImageView: View {
    let urls: [URL]

    @State private var frameIndex = 0
    private let timer = Timer.publish(every: 0.9, on: .main, in: .common).autoconnect()

    var body: some View {
        Group {
            if urls.isEmpty {
                placeholder
            } else {
                ZStack {
                    ForEach(Array(urls.enumerated()), id: \.offset) { index, url in
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().aspectRatio(contentMode: .fit)
                            case .failure:
                                placeholder
                            default:
                                ProgressView()
                            }
                        }
                        .opacity(index == frameIndex ? 1 : 0)
                    }
                }
                .onReceive(timer) { _ in
                    guard urls.count > 1 else { return }
                    frameIndex = (frameIndex + 1) % urls.count
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 220)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var placeholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text("No demo available")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}
