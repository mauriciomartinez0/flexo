import Charts
import FlexoKit
import SwiftUI

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var ringSize: CGFloat = 112

    var body: some View {
        NavigationStack {
            let stats = model.stats
            let flex = stats.flexometer()
            ScrollView {
                VStack(alignment: .leading, spacing: Space.m) {
                    flexometer(flex)
                    metrics(stats)
                    SectionTitle("Últimas 4 semanas").padding(.top, Space.s)
                    chart(stats)
                    if !stats.topAreas().isEmpty {
                        SectionTitle("Zonas más trabajadas").padding(.top, Space.s)
                        Text(stats.topAreas().map(\.displayName).joined(separator: ", "))
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .card()
                    }
                    SectionTitle("Historial").padding(.top, Space.s)
                    history(stats)
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.s)
            }
            .background(Theme.canvas)
            .floatingTabBarInset()
            .navigationTitle("Progreso")
        }
    }

    private func flexometer(_ flex: Int) -> some View {
        HStack(spacing: Space.l + Space.xs) {
            ZStack {
                ProgressRing(progress: Double(flex) / 100, lineWidth: 10,
                             animation: reduceMotion ? nil : .smooth(duration: 0.8))
                    .padding(5)
                Text("\(flex)")
                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(flex)))
            }
            .frame(width: min(ringSize, 140), height: min(ringSize, 140))
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Flexómetro").font(.title3.weight(.semibold))
                Text("Tu constancia en las últimas 3 semanas. Los días recientes cuentan más.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .card()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Flexómetro: \(flex) de 100")
    }

    private func metrics(_ stats: ProgressStats) -> some View {
        let streak = stats.currentStreak(), best = stats.longestStreak()
        return Grid(horizontalSpacing: Space.m, verticalSpacing: Space.m) {
            GridRow {
                Metric(value: streak, unit: dayUnit(streak), label: "Racha actual").card()
                Metric(value: best, unit: dayUnit(best), label: "Mejor racha").card()
            }
            GridRow {
                Metric(value: stats.minutes(inLast: 7), unit: "min", label: "Últimos 7 días").card()
                Metric(value: stats.totalMinutes, unit: "min", label: "Total").card()
            }
        }
    }

    private func chart(_ stats: ProgressStats) -> some View {
        Chart(stats.activity(weeks: 4)) { item in
            BarMark(x: .value("Día", item.day, unit: .day), y: .value("Minutos", item.minutes))
                .foregroundStyle(Theme.accent)
                .clipShape(.continuous(3))
        }
        .chartXAxis {
            AxisMarks(values: .stride(by: .weekOfYear)) { _ in
                AxisValueLabel(format: .dateTime.day().month(.abbreviated), centered: false)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(.quaternary)
                AxisValueLabel().foregroundStyle(Theme.secondaryText)
            }
        }
        .chartYAxisLabel("min")
        .frame(height: 168)
        .card()
    }

    @ViewBuilder
    private func history(_ stats: ProgressStats) -> some View {
        if stats.records.isEmpty {
            ContentUnavailableView {
                Label("Aún no hay sesiones", systemImage: "chart.bar")
            } description: {
                Text("¡Empieza una rutina!")
            }
            .frame(maxWidth: .infinity)
            .card()
        } else {
            CardRows(items: Array(stats.records.prefix(50))) { r in
                VStack(alignment: .leading, spacing: 2) {
                    Text(r.routineTitle)
                    Text("\(r.date.formatted(date: .abbreviated, time: .shortened)) · \(r.seconds.durationText)")
                        .font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.m)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
