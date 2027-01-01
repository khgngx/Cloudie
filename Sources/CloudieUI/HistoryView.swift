import SwiftUI
import Charts
import CloudieCore

/// The history window: percent used over time, one line per group and window.
public struct HistoryView: View {
    @ObservedObject var store: HistoryStore
    @State private var provider: ProviderID
    @State private var days: Int

    public init(store: HistoryStore, provider: ProviderID = .claude, days: Int = 1) {
        self.store = store
        _provider = State(initialValue: provider)
        _days = State(initialValue: days)
    }

    public var body: some View {
        let since = Date().addingTimeInterval(-Double(days) * 24 * 3600)
        let samples = store.history.samples(for: provider, since: since)
        VStack(spacing: 12) {
            HStack {
                Picker("Provider", selection: $provider) {
                    ForEach(ProviderID.allCases) { Text($0.displayName).tag($0) }
                }
                Picker("Range", selection: $days) {
                    Text("24 hours").tag(1)
                    Text("7 days").tag(7)
                    Text("14 days").tag(14)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)

            if samples.isEmpty {
                Text("No history yet. Points are added each time usage is refreshed.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Chart(samples, id: \.self) { sample in
                    LineMark(x: .value("Time", sample.date), y: .value("Used %", sample.percent))
                        .foregroundStyle(by: .value("Window", sample.series))
                    PointMark(x: .value("Time", sample.date), y: .value("Used %", sample.percent))
                        .foregroundStyle(by: .value("Window", sample.series))
                        .symbolSize(12)
                }
                .chartXScale(domain: since...Date())
                .chartYScale(domain: 0...100)
                .chartYAxisLabel("Used %")
            }
        }
        .padding(16)
        .frame(width: 560, height: 360)
    }
}
