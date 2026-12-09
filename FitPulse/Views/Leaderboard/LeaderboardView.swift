//
//  LeaderboardView.swift
//  FitPulse
//
//  Leaderboard & Friend System:
//  - Weekly XP leaderboard with Top 3 Podium
//  - Collectible rare badges (like Discord badges)
//  - Add friends by @handle or QR code (Duolingo-style)
//  - Friend request notifications & approvals
//

import SwiftUI
import CoreImage.CIFilterBuiltins

struct LeaderboardView: View {
    @Environment(LeaderboardManager.self) private var leaderboard
    @Environment(XPManager.self) private var xpManager
    @Environment(ProfileStore.self) private var profile

    @State private var showAddFriendSheet = false
    @State private var showPendingRequestsSheet = false
    @State private var selectedUserForBadges: LeaderboardEntry?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // MARK: - Level & XP Summary Card
                    userLevelHeader

                    // MARK: - Pending Requests Notification Banner
                    if !leaderboard.pendingRequests.isEmpty {
                        pendingRequestsBanner
                    }

                    // MARK: - Weekly Countdown & Header
                    weeklyHeader

                    // MARK: - Podium (Top 3)
                    if leaderboard.leaderboardEntries.count >= 1 {
                        PodiumView(
                            entries: Array(leaderboard.leaderboardEntries.prefix(3)),
                            onSelectEntry: { entry in selectedUserForBadges = entry }
                        )
                    }

                    // MARK: - Full Rankings List
                    VStack(spacing: 8) {
                        ForEach(leaderboard.leaderboardEntries) { entry in
                            LeaderboardRow(entry: entry)
                                .onTapGesture {
                                    selectedUserForBadges = entry
                                }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("Leaderboard")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !leaderboard.pendingRequests.isEmpty {
                        Button {
                            showPendingRequestsSheet = true
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "bell.badge.fill")
                                    .symbolRenderingMode(.multicolor)
                                Text("\(leaderboard.pendingRequests.count)")
                                    .font(.caption.bold())
                            }
                        }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showAddFriendSheet = true
                    } label: {
                        Label("Add Friend", systemImage: "person.badge.plus")
                    }
                }
            }
            .sheet(isPresented: $showAddFriendSheet) {
                AddFriendSheet()
            }
            .sheet(isPresented: $showPendingRequestsSheet) {
                PendingRequestsSheet()
            }
            .sheet(item: $selectedUserForBadges) { entry in
                BadgeShowcaseSheet(entry: entry)
            }
            .refreshable {
                await leaderboard.fetchFriends()
            }
        }
    }

    // MARK: - Subviews

    private var userLevelHeader: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.accentColor, Color.orange],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 54, height: 54)

                VStack(spacing: -2) {
                    Text("LVL")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.white.opacity(0.8))
                    Text("\(xpManager.level)")
                        .font(.system(size: 20, weight: .black, design: .rounded))
                        .foregroundStyle(.white)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(profile.displayName.isEmpty ? "Athlete" : profile.displayName)
                        .font(.headline)
                    Text(leaderboard.username)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                // XP Progress bar
                let currentLvlBaseXP = xpManager.level * xpManager.level * 100
                let nextLvlXP = (xpManager.level + 1) * (xpManager.level + 1) * 100
                let progress = Double(max(0, xpManager.totalXP - currentLvlBaseXP)) / Double(max(1, nextLvlXP - currentLvlBaseXP))

                ProgressView(value: min(max(progress, 0.0), 1.0))
                    .tint(Color.accentColor)

                HStack {
                    Text("\(xpManager.totalXP) Total XP")
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("+\(xpManager.weeklyXP) this week")
                        .font(.caption2.bold())
                        .foregroundStyle(Color.green)
                }
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.horizontal)
    }

    private var pendingRequestsBanner: some View {
        Button {
            showPendingRequestsSheet = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "person.crop.circle.badge.plus")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Friend Requests Pending")
                        .font(.subheadline.bold())
                        .foregroundStyle(.primary)
                    Text("You have \(leaderboard.pendingRequests.count) incoming friend request(s)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("View")
                    .font(.caption.bold())
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.accentColor)
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .padding()
            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal)
        }
        .buttonStyle(.plain)
    }

    private var weeklyHeader: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Weekly Championship")
                    .font(.headline)
                Text("Top 3 win rare badges & bonus XP on Sunday!")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Label("Resets Sunday", systemImage: "clock.arrow.circlepath")
                .font(.caption2.bold())
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.tertiarySystemBackground))
                .clipShape(Capsule())
        }
        .padding(.horizontal)
    }
}

// MARK: - Podium View (Top 3)

private struct PodiumView: View {
    let entries: [LeaderboardEntry]
    let onSelectEntry: (LeaderboardEntry) -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 12) {
            // 2nd Place
            if entries.count >= 2 {
                PodiumColumn(
                    entry: entries[1],
                    rank: 2,
                    height: 110,
                    color: Color(white: 0.75),
                    medal: "🥈",
                    prize: "+100 XP"
                )
                .onTapGesture { onSelectEntry(entries[1]) }
            } else {
                Spacer().frame(maxWidth: .infinity)
            }

            // 1st Place
            if entries.count >= 1 {
                PodiumColumn(
                    entry: entries[0],
                    rank: 1,
                    height: 140,
                    color: Color.yellow,
                    medal: "🥇",
                    prize: "+200 XP"
                )
                .onTapGesture { onSelectEntry(entries[0]) }
            }

            // 3rd Place
            if entries.count >= 3 {
                PodiumColumn(
                    entry: entries[2],
                    rank: 3,
                    height: 90,
                    color: Color.brown,
                    medal: "🥉",
                    prize: "+50 XP"
                )
                .onTapGesture { onSelectEntry(entries[2]) }
            } else {
                Spacer().frame(maxWidth: .infinity)
            }
        }
        .padding(.horizontal)
        .padding(.top, 10)
    }
}

private struct PodiumColumn: View {
    let entry: LeaderboardEntry
    let rank: Int
    let height: CGFloat
    let color: Color
    let medal: String
    let prize: String

    var body: some View {
        VStack(spacing: 6) {
            Text(medal)
                .font(.system(size: 26))

            // User Photo / Initials
            LeaderboardAvatarView(entry: entry, diameter: rank == 1 ? 52 : 44)
                .overlay(
                    Circle().stroke(color, lineWidth: 2.5)
                )

            Text(entry.displayName)
                .font(.caption.bold())
                .lineLimit(1)

            Text("\(entry.weeklyXP) XP")
                .font(.caption2.bold())
                .foregroundStyle(Color.accentColor)

            // Podium Pillar
            VStack {
                Text("\(rank)")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
                Text(prize)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                LinearGradient(
                    colors: [color.opacity(0.85), color.opacity(0.65)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Leaderboard Row

private struct LeaderboardRow: View {
    let entry: LeaderboardEntry

    var body: some View {
        HStack(spacing: 12) {
            Text("\(entry.rank)")
                .font(.subheadline.bold())
                .foregroundStyle(entry.rank <= 3 ? Color.accentColor : Color.secondary)
                .frame(width: 24)

            LeaderboardAvatarView(entry: entry, diameter: 40)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.displayName)
                        .font(.subheadline.bold())
                    if entry.isCurrentUser {
                        Text("You")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color.accentColor.opacity(0.15))
                            .foregroundStyle(Color.accentColor)
                            .clipShape(Capsule())
                    }
                }

                HStack(spacing: 4) {
                    Text(entry.username)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    // Small badges preview
                    ForEach(entry.badges.prefix(3)) { badge in
                        Image(systemName: badge.icon)
                            .font(.system(size: 9))
                            .foregroundStyle(badge.rarity.color)
                            .padding(3)
                            .background(badge.rarity.color.opacity(0.15))
                            .clipShape(Circle())
                    }
                }
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(entry.weeklyXP) XP")
                    .font(.subheadline.bold())
                Text("Lvl \(entry.level)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(
            entry.isCurrentUser ? Color.accentColor.opacity(0.08) : Color(.secondarySystemBackground),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(entry.isCurrentUser ? Color.accentColor.opacity(0.4) : Color.clear, lineWidth: 1)
        )
    }
}

// MARK: - Avatar helper

private struct LeaderboardAvatarView: View {
    let entry: LeaderboardEntry
    let diameter: CGFloat

    var body: some View {
        Group {
            if let base64 = entry.photoBase64,
               let data = Data(base64Encoded: base64),
               let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                Circle()
                    .fill(Color.accentColor.gradient)
                    .overlay(
                        Text(entry.displayName.prefix(1).uppercased())
                            .font(.system(size: diameter * 0.45, weight: .bold))
                            .foregroundStyle(.white)
                    )
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
    }
}

// MARK: - Add Friend Sheet (Handle & QR Code)

private struct AddFriendSheet: View {
    @Environment(LeaderboardManager.self) private var leaderboard
    @Environment(\.dismiss) private var dismiss

    @State private var mode = 0 // 0 = Handle, 1 = My QR Code
    @State private var searchHandle = ""
    @State private var isSending = false
    @State private var resultMessage: String?
    @State private var isSuccess = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Picker("Mode", selection: $mode) {
                    Text("Search Handle").tag(0)
                    Text("My QR Code").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if mode == 0 {
                    // Search handle mode
                    VStack(spacing: 16) {
                        HStack {
                            Image(systemName: "at")
                                .foregroundStyle(.secondary)
                            TextField("Enter username handle (e.g. @bhishma_1234)", text: $searchHandle)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }
                        .padding()
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                        if let message = resultMessage {
                            Text(message)
                                .font(.footnote)
                                .foregroundStyle(isSuccess ? .green : .red)
                        }

                        Button {
                            Task { await sendRequest() }
                        } label: {
                            if isSending {
                                ProgressView().frame(maxWidth: .infinity)
                            } else {
                                Text("Send Friend Request")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(searchHandle.trimmingCharacters(in: .whitespaces).isEmpty || isSending)

                        Spacer()
                    }
                    .padding()
                } else {
                    // My QR Code (Duolingo style)
                    VStack(spacing: 20) {
                        Text("Let your friend scan this QR code")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        if let qrImage = generateQRCode(from: leaderboard.qrCodePayload()) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 220, height: 220)
                                .padding(16)
                                .background(Color.white)
                                .clipShape(RoundedRectangle(cornerRadius: 18))
                                .shadow(color: .black.opacity(0.1), radius: 10)
                        }

                        VStack(spacing: 4) {
                            Text(leaderboard.username)
                                .font(.title3.bold())
                            Text("Scan with FitPulse or Camera")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding()
                }
            }
            .navigationTitle("Add Friends")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func sendRequest() async {
        isSending = true
        resultMessage = nil
        defer { isSending = false }

        var handle = searchHandle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !handle.hasPrefix("@") { handle = "@" + handle }

        let success = await leaderboard.sendFriendRequest(toHandle: handle)
        isSuccess = success
        if success {
            resultMessage = "Friend request sent to \(handle)!"
            searchHandle = ""
        } else {
            resultMessage = leaderboard.errorMessage ?? "Failed to send request."
        }
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(string.utf8)
        if let outputImage = filter.outputImage {
            let transform = CGAffineTransform(scaleX: 10, y: 10)
            let scaledImage = outputImage.transformed(by: transform)
            if let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) {
                return UIImage(cgImage: cgImage)
            }
        }
        return nil
    }
}

// MARK: - Pending Requests Sheet

private struct PendingRequestsSheet: View {
    @Environment(LeaderboardManager.self) private var leaderboard
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if leaderboard.pendingRequests.isEmpty {
                    ContentUnavailableView(
                        "No Requests",
                        systemImage: "person.crop.circle.badge.questionmark",
                        description: Text("You don't have any pending friend requests.")
                    )
                } else {
                    ForEach(leaderboard.pendingRequests) { req in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(Color.accentColor.gradient)
                                .frame(width: 44, height: 44)
                                .overlay(
                                    Text(req.fromDisplayName.prefix(1).uppercased())
                                        .font(.headline.bold())
                                        .foregroundStyle(.white)
                                )

                            VStack(alignment: .leading, spacing: 2) {
                                Text(req.fromDisplayName)
                                    .font(.headline)
                                Text(req.fromUsername)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer()

                            Button {
                                Task { await leaderboard.respond(to: req, accept: true) }
                            } label: {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.green)
                            }
                            .buttonStyle(.plain)

                            Button {
                                Task { await leaderboard.respond(to: req, accept: false) }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Friend Requests")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Badge Showcase Sheet (Discord-style badges)

private struct BadgeShowcaseSheet: View {
    let entry: LeaderboardEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Profile Header
                    LeaderboardAvatarView(entry: entry, diameter: 72)
                    VStack(spacing: 4) {
                        Text(entry.displayName)
                            .font(.title2.bold())
                        Text(entry.username)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Level \(entry.level) Athlete • \(entry.totalXP) Total XP")
                            .font(.caption.bold())
                            .foregroundStyle(Color.accentColor)
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("COLLECTED BADGES (\(entry.badges.count))")
                            .font(.caption.bold())
                            .foregroundStyle(.secondary)

                        if entry.badges.isEmpty {
                            Text("No badges earned yet. Complete workouts, log meals, and climb the weekly leaderboard to earn rare badges!")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .padding(.vertical, 20)
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                                ForEach(entry.badges) { badge in
                                    BadgeCard(badge: badge)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)
                }
                .padding(.vertical)
            }
            .navigationTitle("Athlete Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct BadgeCard: View {
    let badge: EarnedBadge

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(badge.rarity.color.opacity(0.18))
                    .frame(width: 50, height: 50)

                Image(systemName: badge.icon)
                    .font(.title3)
                    .foregroundStyle(badge.rarity.color)
            }

            VStack(spacing: 3) {
                Text(badge.name)
                    .font(.caption.bold())
                    .multilineTextAlignment(.center)
                    .lineLimit(1)

                Text(badge.rarity.label.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .foregroundStyle(badge.rarity.color)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(badge.rarity.color.opacity(0.15))
                    .clipShape(Capsule())

                Text(badge.description)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(badge.rarity.color.opacity(0.4), lineWidth: 1)
        )
    }
}
