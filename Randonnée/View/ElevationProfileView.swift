import SwiftUI
import Charts

struct ElevationProfileView: View {
    let points: [ProfilePoint]
    @Binding var hover: ProfilePoint?

    var body: some View {
        let lo = points.map(\.ele).min() ?? 0
        let hi = points.map(\.ele).max() ?? 1
        let pad = max(20, (hi - lo) * 0.08)
        let maxKm = max(points.last?.km ?? 1, 0.1)

        Chart {
            ForEach(points) { p in
                AreaMark(x: .value("km", p.km),
                         yStart: .value("base", lo - pad),
                         yEnd: .value("Altitude", p.ele))
                    .foregroundStyle(LinearGradient(
                        colors: [Color.accentColor.opacity(0.35), Color.accentColor.opacity(0.03)],
                        startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("km", p.km), y: .value("Altitude", p.ele))
                    .foregroundStyle(Color.accentColor)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            if let h = hover {
                RuleMark(x: .value("km", h.km))
                    .foregroundStyle(.secondary.opacity(0.6))
                PointMark(x: .value("km", h.km), y: .value("Altitude", h.ele))
                    .symbolSize(70)
                    .foregroundStyle(Color.accentColor)
                    .annotation(position: .top, spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text("\(h.km.formatted(.number.precision(.fractionLength(0...1)).locale(appLocale))) km · \(metersText(h.ele))")
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.regularMaterial, in: Capsule())
                    }
            }
        }
        .chartXScale(domain: 0...maxKm)
        .chartYScale(domain: (lo - pad)...(hi + pad))
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let d = value.as(Double.self) { Text("\(Int(d)) km") }
                }
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine()
                AxisValueLabel {
                    if let d = value.as(Double.self) { Text(metersText(d)) }
                }
            }
        }
        .chartOverlay { proxy in
            GeometryReader { geo in
                Rectangle().fill(.clear).contentShape(Rectangle())
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            guard let plot = proxy.plotFrame else { return }
                            let x = location.x - geo[plot].origin.x
                            if let km = proxy.value(atX: x, as: Double.self) {
                                hover = points.min { abs($0.km - km) < abs($1.km - km) }
                            }
                        case .ended:
                            hover = nil
                        }
                    }
            }
        }
    }
}
