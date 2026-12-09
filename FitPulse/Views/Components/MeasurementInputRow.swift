//
//  MeasurementInputRow.swift
//  WorkoutTracker
//
//  Height/weight inputs where the unit itself is switchable inline (cm / in
//  / ft+in for height, kg / lb for weight) via a segmented control, rather
//  than being fixed to one unit. The underlying value stays canonical (cm,
//  kg) everywhere else in the app; only the displayed/edited unit changes.
//  The chosen unit is remembered across launches.
//

import SwiftUI

enum HeightUnit: String, CaseIterable, Identifiable {
    case cm, inches, feetInches

    var id: String { rawValue }
    var label: String {
        switch self {
        case .cm: "cm"
        case .inches: "in"
        case .feetInches: "ft/in"
        }
    }
}

enum WeightUnit: String, CaseIterable, Identifiable {
    case kg, lb

    var id: String { rawValue }
    var label: String {
        switch self {
        case .kg: "kg"
        case .lb: "lb"
        }
    }
}

/// A height entry row: segmented unit switch + the matching control(s) for
/// whichever unit is selected, all bound to a single canonical `heightCm`.
struct HeightInputRow: View {
    @Binding var heightCm: Double

    @State private var unit: HeightUnit = {
        HeightUnit(rawValue: UserDefaults.standard.string(forKey: "heightInputUnit") ?? "") ?? .cm
    }()

    // Local editable state per unit, kept in sync with heightCm so switching
    // units mid-edit doesn't lose precision or jump around.
    @State private var feet: Int = 5
    @State private var inches: Double = 7

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Height")
                Spacer()
                Picker("", selection: $unit) {
                    ForEach(HeightUnit.allCases) { u in Text(u.label).tag(u) }
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
                .onChange(of: unit) { _, newValue in
                    UserDefaults.standard.set(newValue.rawValue, forKey: "heightInputUnit")
                    syncLocalFromCm()
                }
            }

            switch unit {
            case .cm:
                Stepper(value: $heightCm, in: 100...230, step: 1) {
                    LabeledContent("Value", value: "\(Int(heightCm)) cm")
                }
            case .inches:
                Stepper(value: totalInchesBinding, in: 39...91, step: 0.5) {
                    LabeledContent("Value", value: String(format: "%.1f in", totalInchesBinding.wrappedValue))
                }
            case .feetInches:
                HStack(spacing: 20) {
                    Stepper(value: $feet, in: 3...7) {
                        LabeledContent("Feet", value: "\(feet) ft")
                    }
                    Stepper(value: $inches, in: 0...11.5, step: 0.5) {
                        LabeledContent("Inches", value: String(format: "%.1f in", inches))
                    }
                }
                .onChange(of: feet) { _, _ in commitFeetInches() }
                .onChange(of: inches) { _, _ in commitFeetInches() }
            }
        }
        .onAppear { syncLocalFromCm() }
    }

    private var totalInchesBinding: Binding<Double> {
        Binding(
            get: { heightCm / 2.54 },
            set: { heightCm = $0 * 2.54 }
        )
    }

    private func syncLocalFromCm() {
        let totalInches = heightCm / 2.54
        feet = Int(totalInches / 12)
        inches = (totalInches - Double(feet * 12)).rounded(toNearestHalf: true)
    }

    private func commitFeetInches() {
        heightCm = (Double(feet * 12) + inches) * 2.54
    }
}

/// A weight entry row: segmented unit switch (kg/lb) + a matching stepper,
/// bound to a single canonical `weightKg`.
struct WeightInputRow: View {
    var title: String = "Weight"
    @Binding var weightKg: Double

    @State private var unit: WeightUnit = {
        WeightUnit(rawValue: UserDefaults.standard.string(forKey: "weightInputUnit") ?? "") ?? .kg
    }()

    private static let kgPerLb = 0.45359237

    var body: some View {
        Group {
            HStack {
                Text(title)
                Spacer()
                Picker("", selection: $unit) {
                    ForEach(WeightUnit.allCases) { u in Text(u.label).tag(u) }
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
                .onChange(of: unit) { _, newValue in
                    UserDefaults.standard.set(newValue.rawValue, forKey: "weightInputUnit")
                }
            }

            switch unit {
            case .kg:
                Stepper(value: $weightKg, in: 30...250, step: 0.5) {
                    LabeledContent("Value", value: String(format: "%.1f kg", weightKg))
                }
            case .lb:
                Stepper(value: poundsBinding, in: 66...550, step: 1) {
                    LabeledContent("Value", value: String(format: "%.0f lb", poundsBinding.wrappedValue))
                }
            }
        }
    }

    private var poundsBinding: Binding<Double> {
        Binding(
            get: { weightKg / Self.kgPerLb },
            set: { weightKg = $0 * Self.kgPerLb }
        )
    }
}

private extension Double {
    func rounded(toNearestHalf: Bool) -> Double {
        toNearestHalf ? (self * 2).rounded() / 2 : self.rounded()
    }
}
