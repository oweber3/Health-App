import SwiftUI
import Charts

struct ActivityView: View {
    @StateObject private var vm = ActivityViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    if vm.isLoading && vm.todayMetrics == nil {
                        ProgressView().frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        todayGrid
                        workoutsSection
                        TappableChartCard(detail: .steps(today: vm.todayMetrics?.steps, avg: vm.weeklyAvgSteps, trends: vm.trends)) {
                            stepsTrendChart
                        }
                        TappableChartCard(detail: .activeEnergy(today: vm.todayMetrics?.activeEnergyBurned, avg: vm.weeklyAvgEnergy, trends: vm.trends)) {
                            energyTrendChart
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Activity")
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

    // MARK: Today Grid

    private var todayGrid: some View {
        MetricGrid {
            TappableChartCard(detail: .steps(today: vm.todayMetrics?.steps, avg: vm.weeklyAvgSteps, trends: vm.trends)) {
                stepsCard
            }
            TappableChartCard(detail: .activeEnergy(today: vm.todayMetrics?.activeEnergyBurned, avg: vm.weeklyAvgEnergy, trends: vm.trends)) {
                energyCard
            }
            TappableChartCard(detail: .exerciseMinutes(today: vm.todayMetrics?.exerciseMinutes)) {
                exerciseCard
            }
            TappableChartCard(detail: .standHours(today: vm.todayMetrics?.standHours)) {
                standCard
            }
        }
    }

    private var stepsCard: some View {
        Group {
            let steps = vm.todayMetrics?.steps ?? 0
            let sub: String? = vm.weeklyAvgSteps.map { avg in
                let d = Double(steps) - avg
                return d >= 0 ? "+\(Int(d)) vs avg" : "\(Int(d)) vs avg"
            }
            MetricCard(title: "Steps", value: steps.formatted(), unit: "",
                       symbol: "figure.walk", color: .orange, subtitle: sub)
        }
    }

    private var energyCard: some View {
        Group {
            let kcal = Int(vm.todayMetrics?.activeEnergyBurned ?? 0)
            let sub: String? = vm.weeklyAvgEnergy.map { avg in
                let d = Double(kcal) - avg
                return d >= 0 ? "+\(Int(d)) kcal vs avg" : "\(Int(d)) kcal vs avg"
            }
            MetricCard(title: "Active Cal", value: "\(kcal)", unit: "kcal",
                       symbol: "flame.fill", color: .pink, subtitle: sub)
        }
    }

    private var exerciseCard: some View {
        Group {
            let min = vm.todayMetrics?.exerciseMinutes ?? 0
            MetricCard(title: "Exercise", value: "\(min)", unit: "min",
                       symbol: "bolt.fill", color: .yellow)
        }
    }

    private var standCard: some View {
        Group {
            let hours = vm.todayMetrics?.standHours ?? 0
            MetricCard(title: "Stand", value: "\(hours)", unit: "hrs",
                       symbol: "figure.stand", color: .teal)
        }
    }

    // MARK: Workouts

    private var workoutsSection: some View {
        Group {
            if let workouts = vm.todayMetrics?.workouts, !workouts.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Workouts")
                    ForEach(workouts) { w in
                        NavigationLink {
                            MetricDetailView(content: .workout(w))
                        } label: {
                            WorkoutRow(workout: w)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    // MARK: Steps Trend

    private var stepsTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Steps — 7 Days")
            if vm.trends.isEmpty {
                NoDataCard(message: "Not enough step history")
            } else {
                Chart(vm.trends.suffix(7), id: \.date) { point in
                    BarMark(
                        x: .value("Day",   point.date.weekdayAbbreviation),
                        y: .value("Steps", point.steps)
                    )
                    .foregroundStyle(.orange.gradient)
                    .cornerRadius(4)

                    if let avg = vm.weeklyAvgSteps {
                        RuleMark(y: .value("Avg", avg))
                            .foregroundStyle(.secondary.opacity(0.5))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                    }
                }
                .frame(height: 160)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }

    // MARK: Energy Trend

    private var energyTrendChart: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Active Calories — 7 Days")
            if vm.trends.isEmpty {
                NoDataCard(message: "Not enough energy data")
            } else {
                Chart(vm.trends.suffix(7), id: \.date) { point in
                    BarMark(
                        x: .value("Day",  point.date.weekdayAbbreviation),
                        y: .value("kcal", point.activeEnergy)
                    )
                    .foregroundStyle(.pink.gradient)
                    .cornerRadius(4)
                }
                .frame(height: 160)
                .padding(14)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
    }
}

// MARK: - WorkoutRow

private struct WorkoutRow: View {
    let workout: WorkoutSummary

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: workout.activityType.symbolName)
                .font(.title3)
                .foregroundStyle(.orange)
                .frame(width: 36, height: 36)
                .background(.orange.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(workout.activityName)
                    .font(.subheadline.weight(.semibold))
                Text(workout.duration.hoursAndMinutes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text("\(Int(workout.energyBurned)) kcal")
                    .font(.subheadline.weight(.medium))
                Text(workout.startDate.timeString)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

#Preview {
    ActivityView()
}
