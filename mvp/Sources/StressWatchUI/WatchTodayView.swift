#if os(watchOS)
import Foundation
import SwiftUI
import StressApplication
import StressDomain
import StressInfrastructure

public struct WatchTodayView: View {
    @StateObject private var connection = WatchDemoConnection()
    @State private var localSummary: WatchDemoSummary?
    @State private var loadFailed = false
    @State private var showsComparison = false

    public init() {}

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("合成資料 · 示範").font(.caption).foregroundStyle(.secondary)
                    if let summary = connection.received ?? localSummary {
                        Text(headline(summary)).font(.headline).accessibilityAddTraits(.isHeader)
                        if let value = summary.hrv {
                            Text("HRV \(value, format: .number.precision(.fractionLength(0...1))) 毫秒")
                                .monospacedDigit()
                        }
                        if let date = summary.measuredAt {
                            Text("量測 \(date.formatted(.dateTime.month().day().hour().minute()))")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            Text("沒有可用的量測時間").font(.caption)
                        }
                        Button {
                            showsComparison.toggle()
                        } label: {
                            Label(showsComparison ? "收起比較依據" : "比較依據",
                                  systemImage: showsComparison ? "chevron.up" : "chevron.down")
                                .font(.caption)
                        }
                        if showsComparison {
                            VStack(alignment: .leading, spacing: 6) {
                                if let lower = summary.lower, let upper = summary.upper {
                                    Text("示範參考範圍 \(lower, format: .number.precision(.fractionLength(0...1)))–\(upper, format: .number.precision(.fractionLength(0...1))) 毫秒")
                                }
                                Text(summary.direction == nil ? "這次資料無法與示範基準比較。" : "以量測值與示範歷史的常見範圍比較。")
                                Text("HRV 會受多種因素影響。")
                            }
                            .font(.caption)
                        }
                        Text(connection.received == nil ? "手錶本機示範" : "來自 iPhone 的示範")
                            .font(.caption2).foregroundStyle(.secondary)
                    } else if loadFailed {
                        Text("目前無法載入示範資料。")
                    } else {
                        ProgressView("載入示範")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
            }
            .navigationTitle("今日")
        }
        .task {
            connection.activate()
            guard let directory = try? LocalStore.appDirectory(for: "watch-synthetic") else {
                loadFailed = true
                return
            }
            let service = MVPService(provider: MockHealthDataProvider(), store: LocalStore(directory: directory), policy: .synthetic)
            let dashboard = await service.refresh()
            localSummary = WatchDemoSummary(dashboard.current)
            loadFailed = dashboard.storageFailed
        }
    }

    private func headline(_ summary: WatchDemoSummary) -> LocalizedStringKey {
        switch summary.direction {
        case .below: "比平常低"
        case .within: "和平常差不多"
        case .above: "比平常高"
        case nil:
            switch summary.status {
            case .stale: "量測已過期"
            case .buildingBaseline: "正在建立參考範圍"
            case .paused: "示範已暫停"
            default: "目前無法比較"
            }
        }
    }
}
#endif
