//
//  HealthExportManager.swift
//  HealthObsidian
//

import Combine
import Foundation

@MainActor
final class HealthExportManager: ObservableObject {
    enum State: Equatable {
        case idle
        case requestingAuthorization
        case readingHealth
        case writing
        case succeeded(fileName: String, exportedAt: Date, warnings: [String])
        case failed(message: String)

        var isBusy: Bool {
            switch self {
            case .requestingAuthorization, .readingHealth, .writing:
                true
            default:
                false
            }
        }
    }

    @Published private(set) var state: State = .idle

    private let healthProvider: any DailyHealthProviding
    private let vault: any VaultWriting
    private let calendar: Calendar
    private let locale: Locale
    private let now: () -> Date

    init(
        healthProvider: any DailyHealthProviding,
        vault: any VaultWriting,
        calendar: Calendar = .autoupdatingCurrent,
        locale: Locale = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.healthProvider = healthProvider
        self.vault = vault
        self.calendar = calendar
        self.locale = locale
        self.now = now
    }

    convenience init(
        stepProvider: any DailyHealthProviding,
        vault: any VaultWriting,
        calendar: Calendar = .autoupdatingCurrent,
        locale: Locale = .autoupdatingCurrent,
        now: @escaping () -> Date = { .now }
    ) {
        self.init(
            healthProvider: stepProvider,
            vault: vault,
            calendar: calendar,
            locale: locale,
            now: now
        )
    }

    func exportYesterday() async {
        guard !state.isBusy, !vault.isBusy else {
            return
        }

        if let folderMessage = vault.folderUnavailabilityMessage {
            state = .failed(message: folderMessage)
            return
        }

        let capturedNow = now()
        guard let snapshot = HealthTimeSnapshot.make(now: capturedNow, calendar: calendar) else {
            state = .failed(message: HealthKitError.dateRangeUnavailable.localizedDescription)
            return
        }

        do {
            state = .requestingAuthorization
            try await healthProvider.requestExportAuthorization()

            state = .readingHealth
            let health = try await healthProvider.fetchDailyHealth(snapshot: snapshot)
            let markdown = DailyHealthMarkdown.make(
                health,
                calendar: snapshot.calendar,
                locale: locale
            )
            let fileName = DailyHealthMarkdown.fileName(
                reportDate: health.reportDate,
                calendar: snapshot.calendar
            )

            state = .writing
            let outcome = try await vault.writeFile(text: markdown, fileName: fileName)
            state = .succeeded(
                fileName: outcome.fileName,
                exportedAt: snapshot.generatedAt,
                warnings: health.warnings
            )
        } catch {
            state = .failed(message: error.localizedDescription)
        }
    }
}
