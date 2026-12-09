//
//  OnboardingView.swift
//  FitPulse
//
//  Beautiful first-install introduction shown exactly once (device-global).
//  Five animated pages with gradient backgrounds, SF Symbol animations, and
//  smooth page transitions — welcoming the user to FitPulse's features.
//

import SwiftUI

struct OnboardingView: View {
    let onComplete: () -> Void

    @State private var currentPage = 0
    @State private var animateHero = false

    private let pages: [OnboardingPage] = [
        OnboardingPage(
            gradient: [Color(hex: "FF6B35"), Color(hex: "F7C948")],
            icon: "bolt.heart.fill",
            title: "Welcome to FitPulse",
            subtitle: "Your personal fitness companion — smart, beautiful, and built around you."
        ),
        OnboardingPage(
            gradient: [Color(hex: "4776E6"), Color(hex: "8E54E9")],
            icon: "figure.strengthtraining.traditional",
            title: "Track Every Workout",
            subtitle: "Build your weekly plan, log every set, and watch your streaks grow day by day."
        ),
        OnboardingPage(
            gradient: [Color(hex: "11998E"), Color(hex: "38EF7D")],
            icon: "fork.knife.circle.fill",
            title: "Fuel Your Body",
            subtitle: "Log meals in seconds — snap a photo and AI fills in the macros automatically."
        ),
        OnboardingPage(
            gradient: [Color(hex: "FC5C7D"), Color(hex: "6A82FB")],
            icon: "sparkles",
            title: "AI-Powered Coaching",
            subtitle: "Get a personalized weekly routine from your AI coach. Ask anything, anytime."
        ),
        OnboardingPage(
            gradient: [Color(hex: "F7971E"), Color(hex: "FFD200")],
            icon: "trophy.fill",
            title: "Compete & Conquer",
            subtitle: "Earn XP, collect rare badges, and challenge friends on the weekly leaderboard."
        )
    ]

    var body: some View {
        ZStack {
            // Animated gradient background
            LinearGradient(
                colors: pages[currentPage].gradient,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.6), value: currentPage)

            VStack(spacing: 0) {
                Spacer()

                // Hero icon with animation
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.15))
                        .frame(width: animateHero ? 180 : 140, height: animateHero ? 180 : 140)
                        .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: animateHero)

                    Circle()
                        .fill(.white.opacity(0.1))
                        .frame(width: animateHero ? 220 : 160, height: animateHero ? 220 : 160)
                        .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true).delay(0.3), value: animateHero)

                    Image(systemName: pages[currentPage].icon)
                        .font(.system(size: 72, weight: .semibold))
                        .foregroundStyle(.white)
                        .symbolEffect(.bounce, value: currentPage)
                }
                .padding(.bottom, 48)

                // Text content
                VStack(spacing: 16) {
                    Text(pages[currentPage].title)
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .transition(.asymmetric(
                            insertion: .move(edge: .trailing).combined(with: .opacity),
                            removal: .move(edge: .leading).combined(with: .opacity)
                        ))
                        .id(currentPage)

                    Text(pages[currentPage].subtitle)
                        .font(.system(size: 17, weight: .regular, design: .rounded))
                        .foregroundStyle(.white.opacity(0.85))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                        .transition(.opacity)
                        .id("sub-\(currentPage)")
                }

                Spacer()

                // Page indicators
                HStack(spacing: 8) {
                    ForEach(0..<pages.count, id: \.self) { idx in
                        Capsule()
                            .fill(.white.opacity(idx == currentPage ? 1 : 0.4))
                            .frame(width: idx == currentPage ? 24 : 8, height: 8)
                            .animation(.spring(response: 0.3), value: currentPage)
                    }
                }
                .padding(.bottom, 32)

                // Action buttons
                VStack(spacing: 12) {
                    if currentPage == pages.count - 1 {
                        Button {
                            withAnimation(.spring()) { onComplete() }
                        } label: {
                            Text("Get Started")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(pages[currentPage].gradient.first ?? .orange)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .padding(.horizontal, 32)

                    } else {
                        Button {
                            withAnimation(.spring(response: 0.4)) { currentPage += 1 }
                        } label: {
                            Text("Next")
                                .font(.system(size: 18, weight: .bold, design: .rounded))
                                .foregroundStyle(pages[currentPage].gradient.first ?? .orange)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 16)
                                .background(.white)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .padding(.horizontal, 32)

                        Button("Skip") { onComplete() }
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.75))
                    }
                }
                .padding(.bottom, 48)
            }
        }
        .gesture(
            DragGesture()
                .onEnded { value in
                    if value.translation.width < -50 && currentPage < pages.count - 1 {
                        withAnimation(.spring(response: 0.4)) { currentPage += 1 }
                    } else if value.translation.width > 50 && currentPage > 0 {
                        withAnimation(.spring(response: 0.4)) { currentPage -= 1 }
                    }
                }
        )
        .onAppear { animateHero = true }
    }
}

private struct OnboardingPage {
    let gradient: [Color]
    let icon: String
    let title: String
    let subtitle: String
}

// MARK: - Hex color helper

private extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default: (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(.sRGB,
                  red: Double(r) / 255,
                  green: Double(g) / 255,
                  blue: Double(b) / 255,
                  opacity: Double(a) / 255)
    }
}
