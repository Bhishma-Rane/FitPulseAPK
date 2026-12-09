//
//  AvatarView.swift
//  WorkoutTracker
//
//  Shows the user's profile photo (if set) or their initials as a fallback.
//  Used on the Dashboard, in Settings, and in the Coach Chat so the same
//  picture represents the user everywhere in the app.
//

import SwiftUI

struct AvatarView: View {
    @Environment(ProfileStore.self) private var profile
    var diameter: CGFloat = 44

    var body: some View {
        Group {
            if let data = profile.photoData, let uiImage = UIImage(data: data) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    Circle().fill(Color.accentColor.gradient)
                    Text(profile.initials)
                        .font(.system(size: diameter * 0.4, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: diameter, height: diameter)
        .clipShape(Circle())
    }
}
