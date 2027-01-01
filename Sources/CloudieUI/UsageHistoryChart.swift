import SwiftUI
import Charts
import CloudieCore

/// Compact history chart for one provider's quota window, built with Swift Charts (macOS 13+).
public struct UsageHistoryChartView: View {
    public let provider: ProviderID
    public let samples: [UsageSample]

    public init(provider: ProviderID, samples: [UsageSample]) {
        self.provider = provider
        self.samples = samples
    }

    public var body: some View {
        if samples.count < 2 {
            Text("Not enough history yet")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 56)
        } else {
            Chart(Array(samples.enumerated()), id: \.offset) { _, sample in
                AreaMark(
                    x: .value("Time", sample.recordedAt),
                    y: .value("Used %", sample.percent)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [provider.accent.opacity(0.28), provider.accent.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                LineMark(
                    x: .value("Time", sample.recordedAt),
                    y: .value("Used %", sample.percent)
                )
                .foregroundStyle(provider.accent)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
            .chartYScale(domain: 0...100)
            .chartYAxis {
                AxisMarks(position: .leading, values: [0, 50, 100]) { value in
                    AxisGridLine().foregroundStyle(Color.secondary.opacity(0.18))
                    AxisValueLabel {
                        if let intValue = value.as(Int.self) {
                            Text("\(intValue)%").font(.system(size: 9))
                        }
                    }
                }
            }
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 3)) { _ in
                    AxisValueLabel(format: .dateTime.hour().minute())
                        .font(.system(size: 9))
                }
            }
            .frame(height: 64)
        }
    }
}
