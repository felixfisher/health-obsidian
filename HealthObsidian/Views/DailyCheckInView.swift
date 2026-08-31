//
//  DailyCheckInView.swift
//  HealthObsidian
//

import SwiftUI

struct DailyCheckInView: View {
    @Binding var reportDate: Date
    @ObservedObject var store: DailyCheckInStore

    @State private var energyLevel: Int?
    @State private var mood: DailyCheckIn.Mood?
    @State private var discomfort: DailyCheckIn.DiscomfortPresence?
    @State private var discomfortNote: String = ""
    @State private var alcohol: DailyCheckIn.AlcoholIntake?
    @State private var coffeeCups: Int?
    @State private var exerciseFeeling: DailyCheckIn.ExerciseFeeling?
    @State private var dailyNote: String = ""
    @State private var saveStatus: SaveStatus = .idle

    private var calendar: Calendar { .autoupdatingCurrent }

    private enum SaveStatus: Equatable {
        case idle
        case succeeded(String)
        case failed(String)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker(
                        "日报日期",
                        selection: $reportDate,
                        in: ...Date.now,
                        displayedComponents: .date
                    )
                    .datePickerStyle(.compact)
                } footer: {
                    Text("切换日期会载入当天已保存的身体感受。不能选择未来日期。")
                }

                Section("精力") {
                    Picker("精力", selection: $energyLevel) {
                        Text("未记录").tag(Optional<Int>.none)
                        ForEach(DailyCheckIn.energyRange, id: \.self) { value in
                            Text("\(value)").tag(Optional(value))
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("心情") {
                    Picker("心情", selection: $mood) {
                        Text("未记录").tag(Optional<DailyCheckIn.Mood>.none)
                        ForEach(DailyCheckIn.Mood.allCases, id: \.self) { value in
                            Text(value.chineseName).tag(Optional(value))
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("疼痛或不适") {
                    Picker("疼痛或不适", selection: $discomfort) {
                        Text("未记录").tag(Optional<DailyCheckIn.DiscomfortPresence>.none)
                        ForEach(DailyCheckIn.DiscomfortPresence.allCases, id: \.self) { value in
                            Text(value.chineseName).tag(Optional(value))
                        }
                    }
                    .pickerStyle(.segmented)

                    if discomfort == .present {
                        TextField("简短描述（可选）", text: $discomfortNote, axis: .vertical)
                            .lineLimit(1...3)
                    }
                }

                Section("是否饮酒") {
                    Picker("是否饮酒", selection: $alcohol) {
                        Text("未记录").tag(Optional<DailyCheckIn.AlcoholIntake>.none)
                        ForEach(DailyCheckIn.AlcoholIntake.allCases, id: \.self) { value in
                            Text(value.chineseName).tag(Optional(value))
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("咖啡摄入") {
                    Picker("咖啡摄入", selection: $coffeeCups) {
                        Text("未记录").tag(Optional<Int>.none)
                        ForEach(DailyCheckIn.coffeeRange, id: \.self) { value in
                            Text("\(value) 杯").tag(Optional(value))
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("运动感受") {
                    Picker("运动感受", selection: $exerciseFeeling) {
                        Text("未记录").tag(Optional<DailyCheckIn.ExerciseFeeling>.none)
                        ForEach(DailyCheckIn.ExerciseFeeling.allCases, id: \.self) { value in
                            Text(value.chineseName).tag(Optional(value))
                        }
                    }
                    .pickerStyle(.menu)
                }

                Section("一句话备注") {
                    TextEditor(text: $dailyNote)
                        .frame(minHeight: 88)
                    Text("可不填。保存时会去掉首尾空白。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        save()
                    } label: {
                        Text("保存身体感受")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                } footer: {
                    saveStatusFooter
                }
            }
            .navigationTitle("身体感受")
            .onAppear {
                normalizeAndLoad()
            }
            .onChange(of: reportDate) { _, newValue in
                let clamped = HealthDateRange.clampedReportDate(
                    newValue,
                    now: .now,
                    calendar: calendar
                )
                if clamped != newValue {
                    reportDate = clamped
                    return
                }
                load(for: clamped)
            }
        }
    }

    @ViewBuilder
    private var saveStatusFooter: some View {
        switch saveStatus {
        case .idle:
            Text("没有填写的项目会保持未记录，不会被写成 0 或否。")
        case let .succeeded(message):
            Text(message)
                .foregroundStyle(.green)
        case let .failed(message):
            Text(message)
                .foregroundStyle(.orange)
        }
    }

    private func normalizeAndLoad() {
        let clamped = HealthDateRange.clampedReportDate(
            reportDate,
            now: .now,
            calendar: calendar
        )
        if clamped != reportDate {
            reportDate = clamped
            return
        }
        load(for: clamped)
    }

    private func load(for date: Date) {
        let saved = store.checkIn(for: date, calendar: calendar)
        energyLevel = saved?.energyLevel
        mood = saved?.mood
        discomfort = saved?.discomfort
        discomfortNote = saved?.discomfortNote ?? ""
        alcohol = saved?.alcohol
        coffeeCups = saved?.coffeeCups
        exerciseFeeling = saved?.exerciseFeeling
        dailyNote = saved?.dailyNote ?? ""
        saveStatus = .idle
    }

    private func save() {
        let record = DailyCheckIn(
            dayKey: DailyCheckIn.dayKey(for: reportDate, calendar: calendar),
            energyLevel: energyLevel,
            mood: mood,
            discomfort: discomfort,
            discomfortNote: discomfortNote,
            alcohol: alcohol,
            coffeeCups: coffeeCups,
            exerciseFeeling: exerciseFeeling,
            dailyNote: dailyNote
        )

        do {
            try store.save(record)
            let dateText = ChineseDateFormatter.longDate(reportDate)
            saveStatus = .succeeded("已保存 \(dateText) 的身体感受")
        } catch {
            saveStatus = .failed(error.localizedDescription)
        }
    }
}
