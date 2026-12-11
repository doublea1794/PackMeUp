import SwiftUI

/// Date rows for a trip form: the two toggles first, then the dates. One day uses a compact
/// picker. A multi-day trip shows Start and End with one calendar under them: picking the start
/// moves straight on to the end, so the next day tapped is the last day.
struct TripDateFields: View {
    @Binding var hasDate: Bool
    @Binding var start: Date
    @Binding var isMultiDay: Bool
    @Binding var end: Date

    enum RangeEnd { case start, end }
    @State private var editing = RangeEnd.start

    var body: some View {
        Toggle("Add dates", isOn: $hasDate.animation())
            .tint(Theme.accent)
        if hasDate {
            Toggle("Multi-day trip", isOn: $isMultiDay.animation())
                .tint(Theme.accent)
                .onChange(of: isMultiDay) { _, isOn in if isOn { editing = .start } }
            if isMultiDay {
                rangeRow(.start)
                rangeRow(.end)
                DatePicker(editing == .start ? "Start" : "End", selection: calendarSelection,
                           in: editing == .start ? Date.distantPast...Date.distantFuture : start...Date.distantFuture,
                           displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .labelsHidden()
            } else {
                DatePicker("Date", selection: $start, displayedComponents: .date)
            }
        }
    }

    /// The calendar picks whichever end is highlighted. Picking the start moves on to the end.
    private var calendarSelection: Binding<Date> {
        Binding {
            editing == .start ? start : end
        } set: { picked in
            switch editing {
            case .start:
                start = picked
                withAnimation(.easeOut(duration: 0.15)) { editing = .end }
            case .end:
                end = picked
            }
        }
    }

    private func rangeRow(_ which: RangeEnd) -> some View {
        let isEditing = editing == which
        let date = which == .start ? start : end
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { editing = which }
        } label: {
            HStack {
                Text(which == .start ? "Start" : "End")
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
                    .font(.appBody)
                    .foregroundStyle(isEditing ? Theme.accentText : Theme.textPrimary)
                    .padding(.horizontal, Space.s + 2)
                    .padding(.vertical, 6)
                    .background(isEditing ? Theme.accentSoft : Theme.surfaceMuted,
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isEditing ? .isSelected : [])
        .accessibilityHint(which == .start ? "Pick the first day on the calendar" : "Pick the last day on the calendar")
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
