//
//  PlanEditorView.swift
//  WorkoutTracker
//
//  A native form-based editor for a day's exercise plan.
//

import SwiftUI

struct PlanEditorView: View {
    let dayId: Int

    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showAddSheet = false
    @State private var editingExercise: Exercise?

    private var day: DayPlan {
        store.week.first(where: { $0.id == dayId }) ?? DayPlan(id: dayId, dayName: "", exercises: [])
    }

    var body: some View {
        List {
            if day.exercises.isEmpty {
                ContentUnavailableView("No Exercises", systemImage: "figure.strengthtraining.traditional",
                                        description: Text("Add one below to turn this into a training day."))
            } else {
                ForEach(day.exercises) { exercise in
                    Button {
                        editingExercise = exercise
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise.name).font(.headline).foregroundStyle(.primary)
                            Text("\(exercise.mode.label) \u{2022} \(exercise.setsLabel) \u{2022} \(exercise.targetLabel)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .onDelete { offsets in
                    for index in offsets { store.deleteExercise(day.exercises[index], fromDay: dayId) }
                }
                .onMove { offsets, destination in
                    store.moveExercise(inDay: dayId, from: offsets, to: destination)
                }
            }
        }
        .navigationTitle("Edit \(day.dayName)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("Close") { dismiss() }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                EditButton()
                Button("Add", systemImage: "plus") { showAddSheet = true }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            ExerciseEditForm(dayId: dayId, exercise: nil)
        }
        .sheet(item: $editingExercise) { exercise in
            ExerciseEditForm(dayId: dayId, exercise: exercise)
        }
    }
}

private struct ExerciseEditForm: View {
    let dayId: Int
    var exercise: Exercise?

    @Environment(WorkoutStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var mode: ExerciseMode
    @State private var sets: Int
    @State private var target: Int
    @State private var info: String

    init(dayId: Int, exercise: Exercise?) {
        self.dayId = dayId
        self.exercise = exercise
        _name = State(initialValue: exercise?.name ?? "")
        _mode = State(initialValue: exercise?.mode ?? .manualReps)
        _sets = State(initialValue: exercise?.sets ?? 3)
        _target = State(initialValue: exercise?.target ?? 10)
        _info = State(initialValue: exercise?.info ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Exercise") {
                    TextField("Name", text: $name)
                    Picker("Mode", selection: $mode) {
                        ForEach([ExerciseMode.manualReps, .timedHold, .freeTimer]) { m in
                            Label(m.label, systemImage: m.systemImage).tag(m)
                        }
                    }
                }

                Section("Volume") {
                    Stepper("Sets: \(sets)", value: $sets, in: 1...10)
                    if mode.usesTarget {
                        Stepper("Target: \(target) \(mode.targetUnit)", value: $target, in: 1...600)
                    }
                }

                Section("Instructions") {
                    TextEditor(text: $info)
                        .frame(minHeight: 100)
                }

                if exercise != nil {
                    Section {
                        Button("Delete Exercise", role: .destructive) {
                            if let exercise { store.deleteExercise(exercise, fromDay: dayId) }
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(exercise == nil ? "Add Exercise" : "Edit Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let ex = Exercise(
            id: exercise?.id ?? UUID(),
            name: name,
            mode: mode,
            sets: sets,
            target: target,
            info: info
        )
        if exercise != nil {
            store.updateExercise(ex, inDay: dayId)
        } else {
            store.addExercise(ex, toDay: dayId)
        }
        dismiss()
    }
}
