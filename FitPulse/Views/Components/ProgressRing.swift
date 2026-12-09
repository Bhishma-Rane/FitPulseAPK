//
//  ProgressRing.swift
//  WorkoutTracker
//

import SwiftUI

struct ProgressRing: View {
    /// 0...1
    var progress: Double
    var lineWidth: CGFloat = 14
    var tint: Color = .accentColor

    var body: some View {
        ZStack {
            Circle()
                .stroke(tint.opacity(0.15), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: progress)
        }
    }
}

struct LinearProgressBar: View {
    var progress: Double
    var tint: Color = .accentColor
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(tint.opacity(0.15))
                Capsule()
                    .fill(tint)
                    .frame(width: proxy.size.width * min(max(progress, 0), 1))
                    .animation(.easeOut(duration: 0.2), value: progress)
            }
        }
        .frame(height: height)
    }
}
