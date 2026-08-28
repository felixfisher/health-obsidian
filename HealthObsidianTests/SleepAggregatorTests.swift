//
//  SleepAggregatorTests.swift
//  HealthObsidianTests
//

import Foundation
import Testing
@testable import HealthObsidian

struct SleepAggregatorTests {
    private let window = DateInterval(
        start: Date(timeIntervalSince1970: 1_000),
        end: Date(timeIntervalSince1970: 5_000)
    )

    @Test func totalSleepUnionsAsleepStagesAndIgnoresInBed() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(0, 4_000, .inBed),
                sample(1_200, 1_800, .core),
                sample(1_800, 2_100, .deep),
                sample(2_100, 2_400, .rem),
                sample(2_400, 2_500, .unspecified),
                sample(2_500, 2_600, .awake)
            ],
            window: window
        )

        #expect(summary?.totalSleepSeconds == 1_300)
        #expect(summary?.coreSeconds == 600)
        #expect(summary?.deepSeconds == 300)
        #expect(summary?.remSeconds == 300)
        #expect(summary?.unspecifiedSeconds == 100)
        #expect(summary?.awakeSeconds == 100)
        #expect(summary?.sleepStart == Date(timeIntervalSince1970: 1_200))
        #expect(summary?.sleepEnd == Date(timeIntervalSince1970: 2_500))
    }

    @Test func overlappingSameStageIsUnionNotSum() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 1_800, .core),
                sample(1_500, 2_100, .core)
            ],
            window: window
        )

        #expect(summary?.coreSeconds == 900)
        #expect(summary?.totalSleepSeconds == 900)
    }

    @Test func overlappingDifferentStagesUseDeepOverREMOverCore() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 1_800, .core),
                sample(1_500, 1_800, .deep),
                sample(1_800, 2_000, .rem)
            ],
            window: window
        )

        #expect(summary?.coreSeconds == 300)
        #expect(summary?.deepSeconds == 300)
        #expect(summary?.remSeconds == 200)
        #expect(summary?.totalSleepSeconds == 800)
    }

    @Test func windowClippingCutsSamplesThatCrossBoundaries() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(800, 1_200, .core),
                sample(4_800, 5_400, .deep)
            ],
            window: window
        )

        #expect(summary?.coreSeconds == 200)
        #expect(summary?.deepSeconds == 200)
        #expect(summary?.totalSleepSeconds == 400)
        #expect(summary?.sleepStart == Date(timeIntervalSince1970: 1_000))
        #expect(summary?.sleepEnd == Date(timeIntervalSince1970: 5_000))
    }

    @Test func appleWatchIsPreferredOverLongerPhoneSleep() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 2_000, .core, source: "watch", watch: true),
                sample(1_200, 2_000, .deep, source: "watch", watch: true),
                sample(1_000, 4_000, .unspecified, source: "phone", watch: false)
            ],
            window: window
        )

        #expect(summary?.sourceLabel == "watch")
        #expect(summary?.totalSleepSeconds == 800)
    }

    @Test func fallbackPrefersMoreCompleteStagesThenLongerSleep() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 2_400, .unspecified, source: "oura", watch: false),
                sample(1_200, 1_500, .core, source: "autosleep", watch: false),
                sample(1_500, 1_800, .deep, source: "autosleep", watch: false)
            ],
            window: window
        )

        #expect(summary?.sourceLabel == "autosleep")
        #expect(summary?.totalSleepSeconds == 600)
        #expect(summary?.coreSeconds == 300)
        #expect(summary?.deepSeconds == 300)
    }

    @Test func inBedOnlyDoesNotFabricateSleep() {
        let summary = SleepAggregator.summarize(
            samples: [sample(1_000, 4_000, .inBed)],
            window: window
        )
        #expect(summary == nil)
    }

    @Test func emptySamplesDoNotFabricateSleep() {
        #expect(SleepAggregator.summarize(samples: [], window: window) == nil)
    }

    @Test func awakeWinsOverAsleepOverlapAndIsExcludedFromTotal() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 1_800, .core),
                sample(1_500, 1_800, .awake),
                sample(1_800, 2_100, .deep),
                sample(1_900, 2_000, .awake)
            ],
            window: window
        )

        #expect(summary?.coreSeconds == 300)
        #expect(summary?.deepSeconds == 200)
        #expect(summary?.awakeSeconds == 400)
        #expect(summary?.remSeconds == 0)
        #expect(summary?.unspecifiedSeconds == 0)
        #expect(summary?.totalSleepSeconds == 500)

        let asleep = (summary?.coreSeconds ?? 0)
            + (summary?.deepSeconds ?? 0)
            + (summary?.remSeconds ?? 0)
            + (summary?.unspecifiedSeconds ?? 0)
        let exclusiveStages = asleep + (summary?.awakeSeconds ?? 0)
        #expect(summary?.totalSleepSeconds == asleep)
        #expect(exclusiveStages == 900)
        #expect(summary?.sleepStart == Date(timeIntervalSince1970: 1_200))
        #expect(summary?.sleepEnd == Date(timeIntervalSince1970: 2_100))
    }

    @Test func awakeIsNotCountedInTotalSleep() {
        let summary = SleepAggregator.summarize(
            samples: [
                sample(1_200, 1_800, .core),
                sample(1_800, 2_000, .awake),
                sample(2_000, 2_200, .rem)
            ],
            window: window
        )

        #expect(summary?.totalSleepSeconds == 800)
        #expect(summary?.awakeSeconds == 200)
    }

    @Test func appleWatchDetectionDoesNotRelyOnLocalizedDisplayName() {
        let watch = SleepSourceIdentity(
            bundleIdentifier: "com.apple.health",
            productType: "Watch6,4",
            deviceName: "Felix 的 Apple Watch",
            deviceModel: "Watch",
            manufacturer: "Apple Inc."
        )
        let phone = SleepSourceIdentity(
            bundleIdentifier: "com.apple.health",
            productType: "iPhone17,1",
            deviceName: "iPhone",
            deviceModel: "iPhone",
            manufacturer: "Apple Inc."
        )
        let autosleep = SleepSourceIdentity(
            bundleIdentifier: "com.tantsissa.AutoSleep",
            productType: "iPhone17,1",
            deviceName: "AutoSleep",
            deviceModel: "iPhone",
            manufacturer: nil
        )

        #expect(AppleWatchSourceDetector.isAppleWatch(watch))
        #expect(!AppleWatchSourceDetector.isAppleWatch(phone))
        #expect(!AppleWatchSourceDetector.isAppleWatch(autosleep))
        #expect(!AppleWatchSourceDetector.isAppleWatch(
            SleepSourceIdentity(
                bundleIdentifier: "com.fake.sleep",
                productType: nil,
                deviceName: "Apple Watch",
                deviceModel: nil,
                manufacturer: nil
            )
        ))
    }

    private func sample(
        _ start: TimeInterval,
        _ end: TimeInterval,
        _ stage: SleepStage,
        source: String = "watch",
        watch: Bool = true
    ) -> SleepSampleInput {
        SleepSampleInput(
            start: Date(timeIntervalSince1970: start),
            end: Date(timeIntervalSince1970: end),
            stage: stage,
            sourceID: source,
            sourceLabel: source,
            isAppleWatch: watch
        )
    }
}
