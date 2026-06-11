import Foundation
import SwiftUI

// MARK: - HealthJournalStore
//
// Local persistence for manual lifestyle tags and the daily check-in.
// Backed by UserDefaults + JSON — no HealthKit dependency, so it works
// identically on device, in the Simulator, and in previews.
//
// One entry per calendar day. Dates are normalized to start-of-day before
// any save or comparison so lookups are stable regardless of the time of day.

@MainActor
final class HealthJournalStore: ObservableObject {

    @Published private(set) var entries: [DailyHealthJournalEntry] = []

    private let defaults: UserDefaults
    private let storageKey = "dailyHealthJournalEntries.v1"

    init(defaults: UserDefaults = .standard, seed: [DailyHealthJournalEntry] = []) {
        self.defaults = defaults
        load()
        // Seed previews/simulator only when there is nothing persisted yet.
        if entries.isEmpty && !seed.isEmpty {
            entries = seed
                .map(normalized)
                .sorted { $0.date > $1.date }
        }
    }

    // MARK: Lookups

    /// Returns the stored entry for the given day, or a fresh empty entry
    /// (not yet persisted) anchored to that day's start.
    func entry(for date: Date) -> DailyHealthJournalEntry {
        let day = Calendar.current.startOfDay(for: date)
        return entries.first { Calendar.current.isDate($0.date, inSameDayAs: day) }
            ?? DailyHealthJournalEntry(date: day)
    }

    func hasEntry(for date: Date) -> Bool {
        let day = Calendar.current.startOfDay(for: date)
        return entries.contains { Calendar.current.isDate($0.date, inSameDayAs: day) && $0.hasContent }
    }

    // MARK: Mutations

    func upsert(_ entry: DailyHealthJournalEntry) {
        let normalizedEntry = normalized(entry)
        entries.removeAll { Calendar.current.isDate($0.date, inSameDayAs: normalizedEntry.date) }
        entries.append(normalizedEntry)
        entries.sort { $0.date > $1.date }
        persist()
    }

    func setTag(_ tag: LifestyleTag, enabled: Bool, for date: Date) {
        var entry = entry(for: date)
        if enabled { entry.tags.insert(tag) } else { entry.tags.remove(tag) }
        upsert(entry)
    }

    func updateCheckIn(date: Date,
                       energy: Int?,
                       mood: Int?,
                       soreness: Int?,
                       stress: Int?,
                       sickSymptoms: Bool,
                       notes: String?) {
        var entry = entry(for: date)
        entry.energy = energy
        entry.mood = mood
        entry.soreness = soreness
        entry.stress = stress
        entry.sickSymptoms = sickSymptoms
        entry.notes = (notes?.isEmpty == true) ? nil : notes
        upsert(entry)
    }

    // MARK: Persistence

    private func load() {
        guard let data = defaults.data(forKey: storageKey) else { return }
        if let decoded = try? JSONDecoder().decode([DailyHealthJournalEntry].self, from: data) {
            entries = decoded
                .map(normalized)
                .sorted { $0.date > $1.date }
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(entries) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private func normalized(_ entry: DailyHealthJournalEntry) -> DailyHealthJournalEntry {
        var copy = entry
        copy.date = Calendar.current.startOfDay(for: entry.date)
        return copy
    }
}
