//
//  ReminderSettingsView.swift
//  FitPulse
//
//  Configure workout reminder notifications: preferred time of day, active
//  days of week, and permission status.
//

import SwiftUI
import UserNotifications

struct ReminderSettingsView: View {
    @Environment(ReminderManager.self) private var reminderManager

    @State private var isEnabled: Bool = false
    @State private var selectedTime: Date = Date()
    @State private var selectedDays: Set<Int> = [2, 3, 4, 5, 6] // Mon-Fri

    private let weekdays = [
        (2, "Mon"),
        (3, "Tue"),
        (4, "Wed"),
        (5, "Thu"),
        (6, "Fri"),
        (7, "Sat"),
        (1, "Sun")
    ]

    var body: some View {
        Form {
            Section {
                Toggle("Workout Reminders", isOn: $isEnabled)
                    .onChange(of: isEnabled) { _, newValue in
                        if newValue && reminderManager.permissionStatus != .authorized {
                            Task { await reminderManager.requestPermission() }
                        }
                        saveSettings()
                    }
            } footer: {
                Text("FitPulse sends a motivating local reminder at your preferred time on workout days.")
            }

            if isEnabled {
                Section("Preferred Time") {
                    DatePicker(
                        "Reminder Time",
                        selection: $selectedTime,
                        displayedComponents: .hourAndMinute
                    )
                    .onChange(of: selectedTime) { _, _ in
                        saveSettings()
                    }
                }

                Section("Repeat On") {
                    HStack {
                        ForEach(weekdays, id: \.0) { dayId, dayName in
                            let isSelected = selectedDays.contains(dayId)
                            Button {
                                if isSelected {
                                    if selectedDays.count > 1 { selectedDays.remove(dayId) }
                                } else {
                                    selectedDays.insert(dayId)
                                }
                                saveSettings()
                            } label: {
                                Text(dayName)
                                    .font(.caption.bold())
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(isSelected ? Color.accentColor : Color(.secondarySystemBackground))
                                    .foregroundStyle(isSelected ? .white : .primary)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                if reminderManager.permissionStatus == .denied {
                    Section {
                        Label("Notifications Disabled in iOS Settings", systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.footnote)
                        Text("Please allow notifications for FitPulse in your iPhone's Settings app to receive reminders.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Workout Reminders")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadCurrentSettings()
        }
    }

    private func loadCurrentSettings() {
        let settings = reminderManager.settings
        isEnabled = settings.isEnabled
        selectedDays = Set(settings.weekdays)

        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = settings.hour
        comps.minute = settings.minute
        selectedTime = Calendar.current.date(from: comps) ?? Date()
    }

    private func saveSettings() {
        let cal = Calendar.current
        let hour = cal.component(.hour, from: selectedTime)
        let minute = cal.component(.minute, from: selectedTime)

        var newSettings = ReminderSettings()
        newSettings.isEnabled = isEnabled
        newSettings.hour = hour
        newSettings.minute = minute
        newSettings.weekdays = Array(selectedDays).sorted()

        reminderManager.updateSettings(newSettings)
    }
}
