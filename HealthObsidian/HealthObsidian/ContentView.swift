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
    @StateObject private var analysisHistory: HealthAnalysisHistoryStore
    @StateObject private var analysisManager: HealthAnalysisManager
    @State private var reportDate = Calendar.autoupdatingCurrent.startOfDay(for: .now)

    init() {
        let healthKit = HealthKitManager()
        let vault = VaultManager()
        let checkInStore = DailyCheckInStore()
        let noteSettings = NoteWriteSettingsStore()
        let analysisHistory = HealthAnalysisHistoryStore()
        let analysisManager = HealthAnalysisManager(
            healthProvider: healthKit,
            checkInStore: checkInStore,
            historyStore: analysisHistory
        )
        _healthKit = StateObject(wrappedValue: healthKit)
        _vault = StateObject(wrappedValue: vault)
        _checkInStore = StateObject(wrappedValue: checkInStore)
        _noteSettings = StateObject(wrappedValue: noteSettings)
        _analysisHistory = StateObject(wrappedValue: analysisHistory)
        _analysisManager = StateObject(wrappedValue: analysisManager)
        _exporter = StateObject(
            wrappedValue: HealthExportManager(
                stepProvider: healthKit,
                vault: vault,
                checkInProvider: checkInStore,
                settingsStore: noteSettings,
                historyStore: analysisHistory
            )
        )
    }

    var body: some View {
        TabView {
            HealthAnalysisView(
                analysisManager: analysisManager,
                historyStore: analysisHistory,
                reportDate: $reportDate
            )
            .tabItem {
                Label("健康分析", systemImage: "waveform.path.ecg")
            }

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
