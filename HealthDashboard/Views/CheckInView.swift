import SwiftUI

// MARK: - Daily Check-In
//
// A light, non-clinical place to log how the day felt plus any lifestyle
// tags. Writes one entry per calendar day to `HealthJournalStore`.

struct CheckInView: View {
    @EnvironmentObject private var store: HealthJournalStore
    @Environment(\.dismiss) private var dismiss

    /// The day this check-in applies to (defaults to today).
    var date: Date = .startOfToday
    /// When true (presented modally), the view dismisses after saving.
    var dismissOnSave: Bool = false

    @State private var energy: Int?
    @State private var mood: Int?
    @State private var soreness: Int?
    @State private var stress: Int?
    @State private var sickSymptoms = false
    @State private var selectedTags: Set<LifestyleTag> = []
    @State private var notes = ""
    @State private var didSave = false

    private let tagColumns = [GridItem(.flexible(), spacing: 10),
                              GridItem(.flexible(), spacing: 10)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    dateHeader
                    feelSection
                    tagsSection
                    notesSection
                    saveButton
                }
                .padding()
                .padding(.bottom, Theme.tabBarClearance)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("Daily Check-In")
            .navigationBarTitleDisplayMode(.large)
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                if dismissOnSave {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close") { dismiss() }
                    }
                }
            }
        }
        .onAppear(perform: loadExisting)
    }

    // MARK: Header

    private var dateHeader: some View {
        HStack(spacing: 6) {
            Image(systemName: "calendar")
                .foregroundStyle(.secondary)
            Text(isToday ? "Today" : date.longDayString)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }

    private var isToday: Bool {
        Calendar.current.isDateInToday(date)
    }

    // MARK: How do you feel?

    private var feelSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: "How do you feel?")
            ratingRow(title: "Energy", caption: "low → high",
                      selection: $energy)
            ratingRow(title: "Mood", caption: "poor → great",
                      selection: $mood)
            ratingRow(title: "Soreness", caption: "none → very sore",
                      selection: $soreness)
            ratingRow(title: "Stress", caption: "low → very high",
                      selection: $stress)
            Toggle(isOn: $sickSymptoms) {
                Label("Sick symptoms", systemImage: "thermometer.medium")
                    .font(.subheadline)
            }
            .tint(.indigo)
        }
        .cardSurface()
    }

    private func ratingRow(title: String, caption: String, selection: Binding<Int?>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title).font(.subheadline.weight(.medium))
                Spacer()
                Text(caption).font(.caption2).foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        selection.wrappedValue = (selection.wrappedValue == value) ? nil : value
                    } label: {
                        Text("\(value)")
                            .font(.callout.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selection.wrappedValue == value
                                          ? Color.indigo
                                          : Color(.tertiarySystemBackground))
                            )
                            .foregroundStyle(selection.wrappedValue == value ? .white : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Tags

    private var tagsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Tags")
            LazyVGrid(columns: tagColumns, spacing: 10) {
                ForEach(LifestyleTag.allCases) { tag in
                    tagChip(tag)
                }
            }
        }
    }

    private func tagChip(_ tag: LifestyleTag) -> some View {
        let isOn = selectedTags.contains(tag)
        return Button {
            if isOn { selectedTags.remove(tag) } else { selectedTags.insert(tag) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: tag.symbolName)
                    .font(.footnote.weight(.semibold))
                Text(tag.title)
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isOn ? Color.indigo : Color(.secondarySystemBackground))
            )
            .foregroundStyle(isOn ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    // MARK: Notes

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Notes")
            TextField("Anything worth remembering…", text: $notes, axis: .vertical)
                .lineLimit(3...6)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.secondarySystemBackground))
                )
        }
    }

    // MARK: Save

    private var saveButton: some View {
        Button(action: save) {
            Label(didSave ? "Saved" : "Save Check-In",
                  systemImage: didSave ? "checkmark.circle.fill" : "square.and.arrow.down")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 50)
        }
        .buttonStyle(.borderedProminent)
        .tint(didSave ? .green : .indigo)
    }

    // MARK: Actions

    private func loadExisting() {
        let entry = store.entry(for: date)
        energy = entry.energy
        mood = entry.mood
        soreness = entry.soreness
        stress = entry.stress
        sickSymptoms = entry.sickSymptoms
        selectedTags = entry.tags
        notes = entry.notes ?? ""
    }

    private func save() {
        var entry = store.entry(for: date)
        entry.energy = energy
        entry.mood = mood
        entry.soreness = soreness
        entry.stress = stress
        entry.sickSymptoms = sickSymptoms
        entry.tags = selectedTags
        entry.notes = notes.isEmpty ? nil : notes
        store.upsert(entry)

        withAnimation { didSave = true }
        if dismissOnSave {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { dismiss() }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { didSave = false }
            }
        }
    }
}

#Preview {
    CheckInView()
        .environmentObject(HealthJournalStore(seed: MockHealthData.journalEntries))
        .preferredColorScheme(.dark)
}
