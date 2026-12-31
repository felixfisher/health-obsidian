//
//  ExportSettingsView.swift
//  HealthObsidian
//

import SwiftUI

struct ExportSettingsView: View {
    @ObservedObject var store: NoteWriteSettingsStore
    @Environment(\.dismiss) private var dismiss

    @State private var draft = NoteWriteSettings.default()
    @State private var validationMessage: String?
    @State private var expandedGroups: Set<HealthMetricGroup> = []

    private var calendar: Calendar { .autoupdatingCurrent }

    var body: some View {
        Form {
            pathSection
            languageSection
            metricsSection
            templateSection
            previewSection
            restoreSection
        }
        .navigationTitle("导出设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("完成") { dismiss() }
            }
        }
        .onAppear {
            draft = store.settings
            persistIfValid()
        }
        .onChange(of: draft) { _, _ in
            persistIfValid()
        }
    }

    private var pathSection: some View {
        Section("路径") {
            TextField("相对目录", text: $draft.relativeDirectoryTemplate)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            TextField("文件名", text: $draft.fileNameTemplate)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Text(pathPreviewText)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
            Text("只影响之后写入的新路径，不会移动或删除已有文件。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var languageSection: some View {
        Section("语言与 Frontmatter") {
            Picker("语言", selection: languageBinding) {
                ForEach(NoteLanguage.allCases, id: \.self) { language in
                    Text(language.displayName).tag(language)
                }
            }
            Toggle("写入 YAML frontmatter", isOn: $draft.frontmatterEnabled)
        }
    }

    private var metricsSection: some View {
        Section("指标") {
            ForEach(HealthMetricGroup.allCases, id: \.self) { group in
                DisclosureGroup(
                    isExpanded: expansionBinding(group)
                ) {
                    ForEach(group.metricIDs, id: \.self) { id in
                        metricEditor(id)
                    }
                } label: {
                    Text(group.settingsTitle)
                }
            }
        }
    }

    private var templateSection: some View {
        Section("正文模板") {
            TextEditor(text: $draft.bodyTemplate)
                .font(.system(.footnote, design: .monospaced))
                .frame(minHeight: 180)
            Text("只支持 {{date}}、{{activity_date}}、{{generated_at}} 以及健康分析/活动/步态/心率/听力/睡眠/身体/身体感受/警告区块标记。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var previewSection: some View {
        Section("预览") {
            if let validationMessage {
                Text(validationMessage)
                    .foregroundStyle(.orange)
            } else {
                Text(markdownPreview)
                    .font(.system(.footnote, design: .monospaced))
                    .textSelection(.enabled)
            }
        }
    }

    private var restoreSection: some View {
        Section {
            Button("恢复默认值", role: .destructive) {
                draft = .default()
                persistIfValid()
            }
        }
    }

    private func metricEditor(_ id: HealthMetricID) -> some View {
        let metric = draft.metric(id)
        return VStack(alignment: .leading, spacing: 8) {
            Toggle(id.settingsTitle, isOn: metricBinding(id, keyPath: \.enabled))
            if metric.enabled {
                TextField("YAML key", text: metricBinding(id, keyPath: \.yamlKey))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(.footnote.monospaced())
                if id.supportedUnits.count > 1 {
                    Picker("单位", selection: metricBinding(id, keyPath: \.unit)) {
                        ForEach(id.supportedUnits, id: \.self) { unit in
                            Text(unit.displaySymbol.isEmpty ? unit.rawValue : unit.displaySymbol).tag(unit)
                        }
                    }
                }
                if metric.unit.usesDecimalPlaces {
                    Stepper("小数位：\(metric.decimalPlaces)", value: metricBinding(id, keyPath: \.decimalPlaces), in: 0...3)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private var languageBinding: Binding<NoteLanguage> {
        Binding(
            get: { draft.language },
            set: { draft = draft.applyingLanguage($0) }
        )
    }

    private func expansionBinding(_ group: HealthMetricGroup) -> Binding<Bool> {
        Binding(
            get: { expandedGroups.contains(group) },
            set: { isExpanded in
                if isExpanded {
                    expandedGroups.insert(group)
                } else {
                    expandedGroups.remove(group)
                }
            }
        )
    }

    private func metricBinding<Value>(_ id: HealthMetricID, keyPath: WritableKeyPath<MetricWriteSettings, Value>) -> Binding<Value> {
        Binding(
            get: { draft.metric(id)[keyPath: keyPath] },
            set: { newValue in
                var metric = draft.metric(id)
                metric[keyPath: keyPath] = newValue
                draft.setMetric(metric)
            }
        )
    }

    private func persistIfValid() {
        do {
            try store.save(draft)
            validationMessage = nil
        } catch {
            validationMessage = error.localizedDescription
        }
    }

    private var pathPreviewText: String {
        let sampleDate = calendar.date(from: NoteWriteSettings.previewDateComponents) ?? Date()
        do {
            let resolved = try DailyNotePathResolver.resolve(
                directoryTemplate: draft.relativeDirectoryTemplate,
                fileNameTemplate: draft.fileNameTemplate,
                date: sampleDate,
                calendar: calendar
            )
            return resolved.relativePath
        } catch {
            return error.localizedDescription
        }
    }

    private var markdownPreview: String {
        let health = ManagedNoteRenderer.sampleHealth(calendar: calendar)
        let rendered = ManagedNoteRenderer.render(health, settings: draft, calendar: calendar)
        return ManagedNoteMerger.makeNewDocument(
            yamlInterior: draft.frontmatterEnabled ? rendered.yamlInterior : nil,
            bodyInterior: rendered.bodyInterior
        )
    }
}
