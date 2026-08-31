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
    @State private var reportDate = Calendar.autoupdatingCurrent.startOfDay(for: .now)

    init() {
        let healthKit = HealthKitManager()
        let vault = VaultManager()
        let checkInStore = DailyCheckInStore()
        _healthKit = StateObject(wrappedValue: healthKit)
        _vault = StateObject(wrappedValue: vault)
        _checkInStore = StateObject(wrappedValue: checkInStore)
        _exporter = StateObject(
            wrappedValue: HealthExportManager(
                stepProvider: healthKit,
                vault: vault,
                checkInProvider: checkInStore
            )
        )
    }

    var body: some View {
        TabView {
            HealthExportView(
                healthKit: healthKit,
                vault: vault,
                exporter: exporter,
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
