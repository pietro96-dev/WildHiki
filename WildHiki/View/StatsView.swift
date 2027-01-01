import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var store: HikeStore
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int?
    private var periodOptions: [Int?] { [nil] + years.map { Optional($0) } }
    @State private var metric: Metric = .distance
    @State private var hoveredLabel: String?
    
    enum Metric: String, CaseIterable, Identifiable {
        case distance = "Distance (km)"
        case ascent = "Dénivelé + (m)"
        var id: String { rawValue }
    }
    
    struct Bucket: Identifiable {
        let id: Int
        let label: String
        let value: Double
    }
    
    struct Level: Identifiable {
        let label: String
        let count: Int
        var id: String { label }
    }
    
    private let cal = Calendar.current
    
    private var done: [Hike] { store.hikes.filter { !$0.isPlanned } }
    private var years: [Int] { Set(done.map { cal.component(.year, from: $0.date) }).sorted(by: >) }
    private var selected: [Hike] {
        guard let year else { return done }
        return done.filter { cal.component(.year, from: $0.date) == year }
    }
    
    private var totalKm: Double { selected.reduce(0) { $0 + $1.distanceKm } }
    private var totalAscent: Double { selected.reduce(0) { $0 + $1.ascent } }
    private var totalMinutes: Int { selected.reduce(0) { $0 + $1.durationMinutes } }
    
    private func value(_ h: Hike) -> Double {
        metric == .distance ? h.distanceKm : h.ascent
    }
    private var barWidth: MarkDimension { buckets.count > 3 ? .automatic : .fixed(60) }
    
    private var maxValue: Double { buckets.map(\.value).max() ?? 0 }
    private var buckets: [Bucket] {
        if let year {
            return (1...12).map { m in
                let v = selected.filter { cal.component(.month, from: $0.date) == m }
                    .reduce(0) { $0 + value($1) }
                let d = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
                return Bucket(id: m, label: d.monthShortText, value: v)
            }
        }
        return years.reversed().map { y in
            let v = done.filter { cal.component(.year, from: $0.date) == y }
                .reduce(0) { $0 + value($1) }
            return Bucket(id: y, label: String(y), value: v)
        }
    }
    
    private var levels: [Level] {
        Cotation.basic.map { label in
            let l = Cotation.level(label)
            return Level(label: label, count: selected.filter { $0.topLevel == l }.count)
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if selected.isEmpty {
                Text("Aucune randonnée faite pour cette période.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 16) {
                        tiles
                        chartCard
                        levelsCard
                        recordsCard
                    }
                    .padding(20)
                }
            }
        }
        .frame(width: 700, height: 740)
    }
    
    private var header: some View {
        HStack(spacing: 10) {
            Label("Bilan", systemImage: "chart.bar.xaxis").font(.title2.bold())
            Spacer()
            HoverMenu(options: periodOptions, selection: $year, icon: "calendar") { y in
                y.map { String($0) } ?? "Toutes les années"
            }
            .help("Choisir la période")
            ViewerIconButton(icon: "xmark", help: "Fermer (Échap)", hoverColor: .primary, onLight: true) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
        }
        .padding(16)
    }
    
    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            StatTile(icon: "figure.hiking", label: "Sorties", value: "\(selected.count)", color: .indigo)
            StatTile(icon: "point.topleft.down.to.point.bottomright.curvepath", label: "Distance totale",
                     value: "\(numberText(totalKm, maxDecimals: 2)) km", color: .blue)
            StatTile(icon: "arrow.up.right", label: "Dénivelé + total",
                     value: "\(numberText(totalAscent, maxDecimals: 1)) m")
            StatTile(icon: "clock", label: "Durée totale", value: durationString(totalMinutes), color: .gray)
        }
    }
    
    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(year == nil ? "Par année" : "Par mois").font(.headline)
                Spacer()
                Picker("", selection: $metric) {
                    ForEach(Metric.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)
            }
            Chart(buckets) { b in
                BarMark(x: .value("Période", b.label), y: .value(metric.rawValue, b.value), width: barWidth)
                    .foregroundStyle(HoverTheme.color.gradient)
                    .opacity(hoveredLabel == nil || hoveredLabel == b.label ? 1 : 0.4)
                    .annotation(position: .top, spacing: 4) {
                        if b.value > 0 {
                            let isHovered = hoveredLabel == b.label
                            Text(numberText(b.value, maxDecimals: metric == .distance ? 1 : 0))
                                .font(.caption2.weight(isHovered ? .bold : .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isHovered ? Color.primary : Color.secondary)
                                .scaleEffect(isHovered ? 1.2 : 1)
                        }
                    }
            }
            .chartXSelection(value: $hoveredLabel)
            .animation(.easeOut(duration: 0.12), value: hoveredLabel)
            .chartYScale(domain: 0...max(maxValue * 1.15, 1))
            .frame(height: 200)
        }
        .padding(14)
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
    
    private var levelsCard: some View {
        let maxCount = max(levels.map(\.count).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 10) {
            Text("Répartition par difficulté").font(.headline)
            ForEach(levels) { l in
                HStack(spacing: 10) {
                    Text(l.label)
                        .font(.caption.bold())
                        .frame(width: 36)
                        .padding(.vertical, 3)
                        .background(Cotation.color(for: l.label), in: Capsule())
                        .foregroundStyle(Cotation.textColor(for: l.label))
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Cotation.color(for: l.label).opacity(l.count > 0 ? 1 : 0.15))
                            .frame(width: max(4, geo.size.width * CGFloat(l.count) / CGFloat(maxCount)))
                    }
                    .frame(height: 14)
                    Text("\(l.count)")
                        .font(.callout.monospacedDigit())
                        .frame(width: 28, alignment: .trailing)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
    
    @ViewBuilder
    private var recordsCard: some View {
        let longest = selected.max(by: { $0.distanceKm < $1.distanceKm })
        let climb = selected.max(by: { $0.ascent < $1.ascent })
        let slowest = selected.max(by: { $0.durationMinutes < $1.durationMinutes })
        let hasRecord = (longest?.distanceKm ?? 0) > 0
            || (climb?.ascent ?? 0) > 0
            || (slowest?.durationMinutes ?? 0) > 0
        
        if hasRecord {
            VStack(alignment: .leading, spacing: 10) {
                Text("Records").font(.headline)
                HStack(alignment: .top, spacing: 10) {
                    if let h = longest, h.distanceKm > 0 {
                        recordTile("Plus longue distance", "point.topleft.down.to.point.bottomright.curvepath",
                                   .blue, h, h.distanceText)
                    }
                    if let h = climb, h.ascent > 0 {
                        recordTile("Plus gros dénivelé +", "arrow.up.right", HoverTheme.color, h, h.ascentText)
                    }
                    if let h = slowest, h.durationMinutes > 0 {
                        recordTile("Plus longue durée", "clock", .gray, h, h.durationText)
                    }
                }
            }
        }
    }
    
    private func recordTile(_ title: String, _ icon: String, _ color: Color,
                            _ h: Hike, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 30, height: 30)
                    .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                Text(title).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 0)
                Image(systemName: "trophy.fill").font(.callout).foregroundStyle(.orange)
            }
            Text(value)
                .font(.title2.bold()).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.7)
            VStack(alignment: .leading, spacing: 2) {
                Text(h.name).font(.callout).lineLimit(2).multilineTextAlignment(.leading)
                Text(h.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}
