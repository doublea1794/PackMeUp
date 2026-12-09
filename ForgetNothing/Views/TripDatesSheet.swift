import SwiftUI

/// Date rows for a trip form: the two toggles first, then the date pickers stacked together
/// (one date, or start above end for a multi-day trip).
struct TripDateFields: View {
    @Binding var hasDate: Bool
    @Binding var start: Date
    @Binding var isMultiDay: Bool
    @Binding var end: Date

    var body: some View {
        Toggle("Add dates", isOn: $hasDate.animation())
            .tint(Theme.accent)
        if hasDate {
            Toggle("Multi-day trip", isOn: $isMultiDay.animation())
                .tint(Theme.accent)
            DatePicker(isMultiDay ? "Start" : "Date", selection: $start, displayedComponents: .date)
            if isMultiDay {
                DatePicker("End", selection: $end, in: start..., displayedComponents: .date)
            }
        }
    }

    /// Keeps the end date after the start whenever the start moves past it.
    static func adjustedEnd(_ end: Date, forStart start: Date) -> Date {
        end > start ? end : (Calendar.current.date(byAdding: .day, value: 1, to: start) ?? start)
    }
}

/// Edit an existing trip's dates.
struct TripDatesSheet: View {
    @Bindable var trip: Trip
    @Environment(\.dismiss) private var dismiss

    @State private var hasDate: Bool
    @State private var start: Date
    @State private var isMultiDay: Bool
    @State private var end: Date

    init(trip: Trip) {
        self.trip = trip
        let start = trip.date ?? Calendar.current.date(byAdding: .day, value: 7, to: .now) ?? .now
        _hasDate = State(initialValue: trip.date != nil)
        _start = State(initialValue: start)
        _isMultiDay = State(initialValue: trip.endDate != nil)
        _end = State(initialValue: trip.endDate ?? TripDateFields.adjustedEnd(start, forStart: start))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TripDateFields(hasDate: $hasDate, start: $start, isMultiDay: $isMultiDay, end: $end)
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .onChange(of: start) { _, newStart in end = TripDateFields.adjustedEnd(end, forStart: newStart) }
            .navigationTitle("Trip dates")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: save) { Text("Save").foregroundStyle(Theme.onAccent) }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium, .large])
    }

    private func save() {
        trip.date = hasDate ? start : nil
        trip.endDate = hasDate && isMultiDay ? end : nil
        dismiss()
    }
}
