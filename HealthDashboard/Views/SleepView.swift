import SwiftUI
import Charts

struct SleepView: View {
    @StateObject private var vm = SleepViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        TappableChartCard(detail: .sleep(vm.todayMetrics, avgHours: vm.averageDurationHours, trends: vm.trends)) {
                            lastNightCard
                        }
                        sleepStagesCard
                        TappableChartCard(detail: .sleep(vm.todayMetrics, avgHours: vm.averageDurationHours, trends: vm.trends)) {
                            sleepTrendChart
                        }
                        consistencyCard
                    }
                }
                .padding()
            }
            .navigationTitle("Sleep")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Task { await vm.load() } } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(vm.isLoading)
                }
            }
        }
        .task { await vm.load() }
    }

    // MARK: Last Night Summary

    private var lastNightCard: some View {
        Group {
            if let s = vm.todayMetrics {
                VStack(spacing: 0) {
                    HStack {
                        Label("Last Night", systemImage: "moon.stars.fill")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("Score \(s.score)")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(.indigo)
                    }

                    Spacer().frame(height: 16)

                    HStack {
                        VStack(alignment: .leading) {
                            Text(s.totalSleepDuration.hoursAndMinutes)
                                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                            Text("of sleep")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if s.timeInBed > 0 {
                            VStack(alignment: .trailing) {
                                Text(s.timeInBed.hoursAndMinutes)
                                    .font(.system(.title2, design: .rounded, weight: .semibold))
                                    .foregroundStyle(.secondary)
                                Text("in bed")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let start = s.sleepStart, let end = s.sleepEnd {
                        Divider().padding(.vertical, 10)
                        HStack {
                            Label(start.timeString, systemImage: "bed.double")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Label(end.timeString, systemImage: "sunrise")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(18)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                NoDataCard(message: "No sleep data for last night")
            }
        }
    }

    // MARK: Sleep Stages

    private var sleepStagesCard: some View {
        Group {
            if let stages = vm.todayMetrics?.stages {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Sleep Stages")
                    MetricGrid {
                        TappableMetricCard(title: "Deep", value: stages.deep.hoursAndMinutes,
                                   symbol: "zzz", color: .indigo,
                                   detail: .sleepStage(.deepSleep, duration: stages.deep, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "REM", value: stages.rem.hoursAndMinutes,
                                   symbol: "eye.fill", color: .purple,
                                   detail: .sleepStage(.remSleep, duration: stages.rem, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "Core", value: stages.core.hoursAndMinutes,
                                   symbol: "moon.fill", color: .blue,
                                   detail: .sleepStage(.coreSleep, duration: stages.core, total: stages.total, date: vm.todayMetrics?.date))
                        TappableMetricCard(title: "Awake", value: stages.awake.hoursAndMinutes,
                                   symbol: "sun.max.fill", color: .yellow,
                                   detail: .sleepStage(.awakeTime, duration: stages.awake, total: stages.total, date: vm.todayMetrics?.date))
                    }
                }
            }
        }
    }

    // MARK: 7-Day Chart

    private var sleepTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "7-Day Sleep")
            if vm.trends.isEmpty {
                NoDataCard(message: "Not enough sleep history")
            } else {
                Chart(vm.trends.suffix(7), id: \.date) { trend in
                    BarMark(
                        x: .value("Day",   trend.date.weekdayAbbreviation),
                        y: .value("Hours", trend.durationHours)
                    )
                    .foregroundStyle(.indigo.gradient)
                    .cornerRadius(4)

                    if let avg = vm.averageDurationHours {
                        RuleMark(y: .value("Avg", avg))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                            .annotation(position: .top, alignment: .trailing) {
                                Text("Avg \(String(format: "%.1f", avg))h")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                    }
                }
                .chartYAxis {
                    AxisMarks(values: .stride(by: 1)) { value in
                        AxisValueLabel { Text("\(value.as(Int.self) ?? 0)h") }
                        AxisGridLine()
                    }
                }
                .frame(height: 180)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: Consistency

    private var consistencyCard: some View {
        Group {
            if let avg = vm.averageDurationHours, let today = vm.todayMetrics {
                let diff = today.totalSleepDuration / 3600 - avg
                let diffText = diff >= 0
                    ? "+\(String(format: "%.1f", diff))h vs. avg"
                    : "\(String(format: "%.1f", diff))h vs. avg"
                TappableMetricCard(title: "7-Day Average", value: "\(String(format: "%.1f", avg))h",
                           unit: "sleep", symbol: "chart.xyaxis.line", color: .teal,
                           subtitle: diffText,
                           detail: .sleepConsistency(avgHours: avg, today: today))
            }
        }
    }
}

#Preview {
    SleepView()
}
