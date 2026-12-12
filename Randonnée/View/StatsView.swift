import SwiftUI
import Charts

struct StatsView: View {
    @EnvironmentObject var store: HikeStore
    @Environment(\.dismiss) private var dismiss
    @State private var year: Int?
    @State private var metric: Metric = .distance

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


    private var buckets: [Bucket] {
        if let year {
            let f = DateFormatter()
            f.locale = appLocale
            f.dateFormat = "MMM"
            return (1...12).map { m in
                let v = selected.filter { cal.component(.month, from: $0.date) == m }
                    .reduce(0) { $0 + value($1) }
                let d = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? Date()
                return Bucket(id: m, label: f.string(from: d), value: v)
            }
        }
        return years.reversed().map { y in
            let v = done.filter { cal.component(.year, from: $0.date) == y }
                .reduce(0) { $0 + value($1) }
            return Bucket(id: y, label: String(y), value: v)
        }
    }

    private var levels: [Level] {
        (1...6).map { l in
            Level(label: "T\(l)", count: selected.filter { $0.topLevel == l }.count)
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
        HStack {
            Label("Bilan", systemImage: "chart.bar.xaxis").font(.title2.bold())
            Spacer()
            Picker("Période", selection: $year) {
                Text("Toutes les années").tag(Int?.none)
                ForEach(years, id: \.self) { y in
                    Text(String(y)).tag(Optional(y))
                }
            }
            .frame(width: 200)
            Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction)
        }
        .padding(16)
    }

    private var tiles: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            StatTile(icon: "figure.hiking", label: "Sorties", value: "\(selected.count)")
            StatTile(icon: "point.topleft.down.to.point.bottomright.curvepath", label: "Distance totale",
                     value: "\(totalKm.formatted(.number.precision(.fractionLength(0...2)).locale(appLocale))) km")
            StatTile(icon: "arrow.up.right", label: "Dénivelé + total",
                     value: "\(totalAscent.formatted(.number.precision(.fractionLength(0...1)).locale(appLocale))) m")
            StatTile(icon: "clock", label: "Durée totale", value: durationString(totalMinutes))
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
                    .foregroundStyle(Color.accentColor.gradient)
            }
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
                        .background(difficultyColor(for: l.label), in: Capsule())
                        .foregroundStyle(difficultyTextColor(for: l.label))
                    GeometryReader { geo in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(difficultyColor(for: l.label).opacity(l.count > 0 ? 1 : 0.15))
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

    private var recordsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Records").font(.headline)
            HStack(alignment: .top, spacing: 10) {
                if let h = selected.max(by: { $0.distanceKm < $1.distanceKm }) {
                    recordTile("Plus longue distance", h, h.distanceText)
                }
                if let h = selected.max(by: { $0.ascent < $1.ascent }) {
                    recordTile("Plus gros dénivelé +", h, h.ascentText)
                }
                if let h = selected.max(by: { $0.durationMinutes < $1.durationMinutes }) {
                    recordTile("Plus longue durée", h, h.durationText)
                }
            }
        }
    }

    private func recordTile(_ title: String, _ h: Hike, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "trophy").foregroundStyle(.orange)
                Text(title).font(.caption).foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Text(value).font(.title3.bold())
            Text(h.name)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 100, alignment: .topLeading)
        .background(Color.gray.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
    }
}
