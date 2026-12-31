import SwiftUI
import Charts

struct ElevationProfileView: View {
    let points: [ProfilePoint]
    @Binding var hover: ProfilePoint?
    
    var body: some View {
        let lo = points.map(\.ele).min() ?? 0
        let hi = points.map(\.ele).max() ?? 1
        let pad = max(30, (hi - lo) * 0.18)
        let padBottom = max(60, (hi - lo) * 0.35)
        let maxKm = max(points.last?.km ?? 1, 0.1)
        
        Chart {
            ForEach(points) { p in
                AreaMark(x: .value("km", p.km),
                         yStart: .value("base", lo - padBottom),
                         yEnd: .value("Altitude", p.ele))
                .foregroundStyle(LinearGradient(
                    colors: [HoverTheme.color.opacity(0.35), HoverTheme.color.opacity(0.03)],
                    startPoint: .top, endPoint: .bottom))
                .interpolationMethod(.monotone)
                LineMark(x: .value("km", p.km), y: .value("Altitude", p.ele))
                    .foregroundStyle(HoverTheme.color)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                    .interpolationMethod(.monotone)
            }
            if let top = points.max(by: { $0.ele < $1.ele }) {
                PointMark(x: .value("km", top.km), y: .value("Altitude", top.ele))
                    .symbolSize(60)
                    .foregroundStyle(.red)
                    .annotation(position: .top, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .plot), y: .disabled)) {
                        extremeLabel(top, color: .red)
                    }
            }
            if let bottom = points.min(by: { $0.ele < $1.ele }) {
                PointMark(x: .value("km", bottom.km), y: .value("Altitude", bottom.ele))
                    .symbolSize(60)
                    .foregroundStyle(.blue)
                    .annotation(position: .bottom, spacing: 4,
                                overflowResolution: .init(x: .fit(to: .plot), y: .disabled)) {
                        extremeLabel(bottom, color: .blue)
                    }
            }
            if let h = hover {
                RuleMark(x: .value("km", h.km))
                    .foregroundStyle(.secondary.opacity(0.6))
                PointMark(x: .value("km", h.km), y: .value("Altitude", h.ele))
                    .symbolSize(70)
                    .foregroundStyle(HoverTheme.color)
                    .annotation(position: .top, spacing: 6,
                                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)) {
                        Text(hoverText(h))
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.regularMaterial, in: Capsule())
                    }
            }
        }
        .chartXScale(domain: 0...maxKm)
        .chartYScale(domain: (lo - padBottom)...(hi + pad))
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 6)) { value in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                AxisValueLabel {
                    if let d = value.as(Double.self) {
                        Text("\(numberText(d, maxDecimals: 1)) km").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks { value in
                AxisGridLine().foregroundStyle(.secondary.opacity(0.2))
                AxisValueLabel {
                    if let d = value.as(Double.self) {
                        Text(metersText(d)).font(.caption).foregroundStyle(.secondary)
                    }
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
    
    private func extremeLabel(_ p: ProfilePoint, color: Color) -> some View {
        HStack(spacing: 4) {
            Text(metersText(p.ele)).fontWeight(.semibold)
            if let t = p.time {
                Text(t.formatted(date: .omitted, time: .shortened))
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(color.opacity(0.18), in: Capsule())
        .background(.regularMaterial, in: Capsule())
    }
    
    private func hoverText(_ h: ProfilePoint) -> String {
        var s = "\(numberText(h.km, maxDecimals: 1)) km · \(metersText(h.ele))"
        if let t = h.time {
            s += " · " + t.formatted(date: .omitted, time: .shortened)
        }
        return s
    }
}
