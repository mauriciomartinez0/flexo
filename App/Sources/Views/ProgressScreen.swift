import Charts
import FlexoKit
import SwiftUI

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            let stats = model.stats
            List {
                Section {
                    HStack(spacing: 24) {
                        Gauge(value: Double(stats.flexometer()), in: 0...100) {
                            Text("Flexómetro")
                        } currentValueLabel: {
                            Text("\(stats.flexometer())")
                        }
                        .gaugeStyle(.accessoryCircular)
                        .tint(Gradient(colors: [.orange, .teal]))
                        .scaleEffect(1.4)
                        .frame(width: 80, height: 80)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Flexómetro").font(.headline)
                            Text("Tu constancia en las últimas 3 semanas. Los días recientes cuentan más.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                }
                Section {
                    LabeledContent("Racha actual", value: "\(stats.currentStreak()) días")
                    LabeledContent("Mejor racha", value: "\(stats.longestStreak()) días")
                    LabeledContent("Últimos 7 días", value: "\(stats.minutes(inLast: 7)) min")
                    LabeledContent("Total", value: "\(stats.totalMinutes) min")
                    if !stats.topAreas().isEmpty {
                        LabeledContent("Zonas más trabajadas", value: stats.topAreas().map(\.displayName).joined(separator: ", "))
                    }
                }
                Section("Últimas 4 semanas") {
                    Chart(stats.activity(weeks: 4)) { item in
                        BarMark(x: .value("Día", item.day, unit: .day), y: .value("Minutos", item.minutes))
                            .foregroundStyle(.teal)
                    }
                    .chartYAxisLabel("min")
                    .frame(height: 160)
                }
                Section("Historial") {
                    if stats.records.isEmpty {
                        Text("Aún no hay sesiones. ¡Empieza una rutina!").foregroundStyle(.secondary)
                    }
                    ForEach(stats.records.prefix(50)) { r in
                        VStack(alignment: .leading) {
                            Text(r.routineTitle)
                            Text("\(r.date.formatted(date: .abbreviated, time: .shortened)) · \(r.seconds.durationText)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Progreso")
        }
    }
}
