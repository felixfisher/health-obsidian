//
//  ContentView.swift
//  HealthObsidian
//
//  Created by felix on 2026/8/28.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var healthKit: HealthKitManager
    @StateObject private var vault: VaultManager
    @StateObject private var exporter: HealthExportManager
    @StateObject private var checkInStore: DailyCheckInStore
    @StateObject private var noteSettings: NoteWriteSettingsStore
    @State private var reportDate = Calendar.autoupdatingCurrent.startOfDay(for: .now)

    init() {
        let healthKit = HealthKitManager()
        let vault = VaultManager()
        let checkInStore = DailyCheckInStore()
        let noteSettings = NoteWriteSettingsStore()
        _healthKit = StateObject(wrappedValue: healthKit)
        _vault = StateObject(wrappedValue: vault)
        _checkInStore = StateObject(wrappedValue: checkInStore)
        _noteSettings = StateObject(wrappedValue: noteSettings)
        _exporter = StateObject(
            wrappedValue: HealthExportManager(
                stepProvider: healthKit,
                vault: vault,
                checkInProvider: checkInStore,
                settingsStore: noteSettings
            )
        )
    }

    var body: some View {
        TabView {
            HealthExportView(
                healthKit: healthKit,
                vault: vault,
                exporter: exporter,
                settingsStore: noteSettings,
                reportDate: $reportDate
            )
            .tabItem {
                Label("健康导出", systemImage: "heart.text.clipboard")
            }

            DailyCheckInView(
                reportDate: $reportDate,
                store: checkInStore
            )
            .tabItem {
                Label("身体感受", systemImage: "face.smiling")
            }
        }
    }
}

#Preview {
    ContentView()
}
