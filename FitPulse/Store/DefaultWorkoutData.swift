//
//  DefaultWorkoutData.swift
//  WorkoutTracker
//
//  The default starter plan: Sunday is a rest day, Monday has push-ups +
//  dips, Tuesday has a plank hold, Saturday is a cardio day, the rest are
//  rest days.
//

import Foundation

enum DefaultWorkoutData {
    static func seedWeek() -> [DayPlan] {
        var week: [DayPlan] = (0...6).map { DayPlan(id: $0, dayName: "\(DayPlan.weekdaySymbols[$0]) Plan", exercises: []) }

        week[1].exercises = [
            Exercise(
                name: "Incline Push-Up",
                mode: .manualReps,
                sets: 3,
                target: 12,
                info: "Hands on bench, body straight. Lower chest to hand level, 1s pause, push up."
            ),
            Exercise(
                name: "Chair Dips",
                mode: .manualReps,
                sets: 3,
                target: 12,
                info: "Hands on chair edge, legs out. Lower until elbows ~90deg, push back up."
            )
        ]

        week[2].exercises = [
            Exercise(
                name: "Plank Hold",
                mode: .timedHold,
                sets: 3,
                target: 45,
                info: "Forearms + toes on floor. Straight line head to heel."
            )
        ]

        week[6].exercises = [
            Exercise(
                name: "Cardio",
                mode: .freeTimer,
                sets: 1,
                target: 1800,
                info: "30 min steady jog or cycle."
            )
        ]

        return week
    }
}
