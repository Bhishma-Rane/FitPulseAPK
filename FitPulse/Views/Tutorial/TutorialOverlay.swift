//
//  TutorialOverlay.swift
//  WorkoutTracker
//
//  The visual side of the guided tour: a dimmed screen with a spotlight cut
//  out around the real on-screen element being explained, a pulsing ring
//  around it, and a card with the step's text and buttons. On interactive
//  steps the cut-out lets taps through, so the user presses the actual
//  button. If a target can't be located, the card still shows (just without
//  a spotlight) and nothing is blocked, so the tour can never trap anyone.
//

import SwiftUI

// MARK: - Marking views as tour targets

struct TutorialAnchorKey: PreferenceKey {
    static var defaultValue: [TutorialTarget: Anchor<CGRect>] { [:] }

    static func reduce(value: inout [TutorialTarget: Anchor<CGRect>], nextValue: () -> [TutorialTarget: Anchor<CGRect>]) {
        value.merge(nextValue()) { current, _ in current }
    }
}

extension View {
    /// Lets the guided tour spotlight this view.
    @ViewBuilder
    func tutorialTarget(_ target: TutorialTarget, enabled: Bool = true) -> some View {
        if enabled {
            anchorPreference(key: TutorialAnchorKey.self, value: .bounds) { [target: $0] }
        } else {
            self
        }
    }
}

// MARK: - Overlay

struct TutorialOverlay: View {
    @Environment(TutorialManager.self) private var tutorial
    let anchors: [TutorialTarget: Anchor<CGRect>]

    var body: some View {
        if let step = tutorial.currentStep {
            GeometryReader { proxy in
                let size = proxy.size
                let spotlight = step.target
                    .flatMap { anchors[$0] }
                    .map { proxy[$0].insetBy(dx: -8, dy: -8) }

                ZStack {
                    dim(size: size, spotlight: spotlight, isAction: step.isAction)
                    if let spotlight {
                        PulsingRing(rect: spotlight)
                    }
                    cardContainer(step: step, spotlight: spotlight, size: size, insets: proxy.safeAreaInsets)
                }
            }
            .ignoresSafeArea()
            .transition(.opacity)
            .accessibilityAddTraits(.isModal)
        }
    }

    // MARK: Dim layer

    @ViewBuilder
    private func dim(size: CGSize, spotlight: CGRect?, isAction: Bool) -> some View {
        if isAction && spotlight == nil {
            // Interactive step whose target isn't on screen: don't dim or block anything.
            Color.clear.allowsHitTesting(false)
        } else {
            let path = dimPath(size: size, spotlight: spotlight)
            if isAction {
                // Taps inside the cut-out reach the real button underneath.
                path.fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .contentShape(path, eoFill: true)
            } else {
                path.fill(Color.black.opacity(0.55), style: FillStyle(eoFill: true))
                    .contentShape(Rectangle())
            }
        }
    }

    private func dimPath(size: CGSize, spotlight: CGRect?) -> Path {
        var path = Path(CGRect(origin: .zero, size: size))
        if let spotlight {
            path.addRoundedRect(in: spotlight, cornerSize: CGSize(width: 14, height: 14))
        }
        return path
    }

    // MARK: Card

    private func cardContainer(step: TutorialStep, spotlight: CGRect?, size: CGSize, insets: EdgeInsets) -> some View {
        let atTop = (spotlight?.midY ?? size.height) > size.height * 0.55
        return VStack {
            if atTop {
                card(step)
                Spacer(minLength: 0)
            } else {
                Spacer(minLength: 0)
                card(step)
            }
        }
        .padding(.top, insets.top + 8)
        // With no spotlight, float above the tab bar instead of covering it.
        .padding(.bottom, spotlight == nil ? insets.bottom + 64 : insets.bottom + 12)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }

    private func card(_ step: TutorialStep) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: step.icon)
                    .font(.title3)
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 38, height: 38)
                    .background(Color.accentColor.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text("Step \(tutorial.stepIndex + 1) of \(tutorial.steps.count)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(step.title)
                        .font(.headline)
                }
                Spacer()
                Button("Skip tour") {
                    withAnimation { tutorial.finish() }
                }
                .font(.caption)
            }

            Text(step.message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            ProgressView(value: Double(tutorial.stepIndex + 1), total: Double(tutorial.steps.count))
                .tint(.accentColor)

            HStack {
                if tutorial.stepIndex > 0 {
                    Button("Back") { withAnimation { tutorial.back() } }
                        .buttonStyle(.bordered)
                }
                Spacer()
                if step.isAction {
                    Button("Skip step") { withAnimation { tutorial.next() } }
                        .buttonStyle(.bordered)
                } else {
                    Button(tutorial.isLastStep ? "Done" : "Next") {
                        withAnimation { tutorial.next() }
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: 560)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.25), radius: 20, y: 8)
    }
}

private struct PulsingRing: View {
    let rect: CGRect
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .stroke(Color.white, lineWidth: 2.5)
            .frame(width: rect.width, height: rect.height)
            .scaleEffect(pulse ? 1.05 : 1)
            .opacity(pulse ? 0.55 : 1)
            .position(x: rect.midX, y: rect.midY)
            .allowsHitTesting(false)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
            }
    }
}
