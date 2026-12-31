//
//  SleepAggregator.swift
//  HealthObsidian
//

import Foundation

nonisolated enum SleepAggregator {
    static func summarize(
        samples: [SleepSampleInput],
        window: DateInterval
    ) -> SleepSummary? {
        let clipped = samples.compactMap { clip($0, to: window) }
        guard !clipped.isEmpty else {
            return nil
        }

        let grouped = Dictionary(grouping: clipped, by: \.sourceID)
        var candidates: [SourceScore] = []
        candidates.reserveCapacity(grouped.count)

        for (sourceID, group) in grouped {
            let resolved = resolve(group)
            guard let totalSleep = resolved.totalSleepSeconds, totalSleep > 0 else {
                continue
            }

            candidates.append(
                SourceScore(
                    sourceID: sourceID,
                    label: group.first?.sourceLabel ?? sourceID,
                    isAppleWatch: group.contains(where: \.isAppleWatch),
                    completeness: resolved.asleepStageCount,
                    totalSleep: totalSleep,
                    coverage: resolved.coverageSeconds,
                    summary: resolved.summary(label: group.first?.sourceLabel ?? sourceID)
                )
            )
        }

        guard let winner = selectWinner(candidates) else {
            return nil
        }
        return winner.summary
    }

    static func clip(_ sample: SleepSampleInput, to window: DateInterval) -> SleepSampleInput? {
        let start = max(sample.start, window.start)
        let end = min(sample.end, window.end)
        guard end > start else {
            return nil
        }

        var clipped = sample
        clipped.start = start
        clipped.end = end
        return clipped
    }

    static func resolve(_ samples: [SleepSampleInput]) -> ResolvedSleep {
        let segments = collapse(samples)
        var core: TimeInterval = 0
        var deep: TimeInterval = 0
        var rem: TimeInterval = 0
        var awake: TimeInterval = 0
        var unspecified: TimeInterval = 0
        var sleepStart: Date?
        var sleepEnd: Date?

        for segment in segments {
            let duration = segment.end.timeIntervalSince(segment.start)
            switch segment.stage {
            case .core:
                core += duration
            case .deep:
                deep += duration
            case .rem:
                rem += duration
            case .unspecified:
                unspecified += duration
            case .awake:
                awake += duration
            case .inBed:
                continue
            }

            if segment.stage.isAsleep {
                if sleepStart == nil || segment.start < sleepStart! {
                    sleepStart = segment.start
                }
                if sleepEnd == nil || segment.end > sleepEnd! {
                    sleepEnd = segment.end
                }
            }
        }

        let totalSleep = core + deep + rem + unspecified
        return ResolvedSleep(
            sleepStart: sleepStart,
            sleepEnd: sleepEnd,
            totalSleepSeconds: totalSleep > 0 ? totalSleep : nil,
            coreSeconds: core,
            deepSeconds: deep,
            remSeconds: rem,
            awakeSeconds: awake,
            unspecifiedSeconds: unspecified
        )
    }

    private static func collapse(_ samples: [SleepSampleInput]) -> [SleepSegment] {
        struct Event {
            var time: Date
            var isStart: Bool
            var stage: SleepStage
        }

        var events: [Event] = []
        events.reserveCapacity(samples.count * 2)
        for sample in samples where sample.end > sample.start {
            events.append(Event(time: sample.start, isStart: true, stage: sample.stage))
            events.append(Event(time: sample.end, isStart: false, stage: sample.stage))
        }

        events.sort { lhs, rhs in
            if lhs.time != rhs.time {
                return lhs.time < rhs.time
            }
            if lhs.isStart != rhs.isStart {
                return !lhs.isStart && rhs.isStart
            }
            return lhs.stage.conflictPriority < rhs.stage.conflictPriority
        }

        var activeCounts: [SleepStage: Int] = [:]
        var cursor: Date?
        var segments: [SleepSegment] = []

        func currentStage() -> SleepStage? {
            activeCounts
                .filter { $0.value > 0 }
                .max { lhs, rhs in
                    if lhs.key.conflictPriority != rhs.key.conflictPriority {
                        return lhs.key.conflictPriority < rhs.key.conflictPriority
                    }
                    return lhs.key.rawValue < rhs.key.rawValue
                }?
                .key
        }

        for event in events {
            if let cursor, event.time > cursor, let stage = currentStage() {
                segments.append(SleepSegment(start: cursor, end: event.time, stage: stage))
            }

            let delta = event.isStart ? 1 : -1
            activeCounts[event.stage, default: 0] += delta
            cursor = event.time
        }

        return segments
    }

    private static func selectWinner(_ candidates: [SourceScore]) -> SourceScore? {
        guard !candidates.isEmpty else {
            return nil
        }

        let pool = candidates.contains(where: \.isAppleWatch)
            ? candidates.filter(\.isAppleWatch)
            : candidates

        return pool.sorted { lhs, rhs in
            if lhs.completeness != rhs.completeness {
                return lhs.completeness > rhs.completeness
            }
            if lhs.totalSleep != rhs.totalSleep {
                return lhs.totalSleep > rhs.totalSleep
            }
            if lhs.coverage != rhs.coverage {
                return lhs.coverage > rhs.coverage
            }
            return lhs.sourceID < rhs.sourceID
        }.first
    }

    struct ResolvedSleep: Equatable {
        var sleepStart: Date?
        var sleepEnd: Date?
        var totalSleepSeconds: TimeInterval?
        var coreSeconds: TimeInterval
        var deepSeconds: TimeInterval
        var remSeconds: TimeInterval
        var awakeSeconds: TimeInterval
        var unspecifiedSeconds: TimeInterval

        var asleepStageCount: Int {
            [
                coreSeconds > 0,
                deepSeconds > 0,
                remSeconds > 0,
                unspecifiedSeconds > 0
            ].filter { $0 }.count
        }

        var coverageSeconds: TimeInterval {
            guard let sleepStart, let sleepEnd, sleepEnd > sleepStart else {
                return 0
            }
            return sleepEnd.timeIntervalSince(sleepStart)
        }

        func summary(label: String) -> SleepSummary {
            SleepSummary(
                sleepStart: sleepStart,
                sleepEnd: sleepEnd,
                totalSleepSeconds: totalSleepSeconds,
                coreSeconds: coreSeconds,
                deepSeconds: deepSeconds,
                remSeconds: remSeconds,
                awakeSeconds: awakeSeconds,
                unspecifiedSeconds: unspecifiedSeconds,
                sourceLabel: label
            )
        }
    }

    private struct SleepSegment {
        var start: Date
        var end: Date
        var stage: SleepStage
    }

    private struct SourceScore {
        var sourceID: String
        var label: String
        var isAppleWatch: Bool
        var completeness: Int
        var totalSleep: TimeInterval
        var coverage: TimeInterval
        var summary: SleepSummary
    }
}
