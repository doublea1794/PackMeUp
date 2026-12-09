import SwiftUI

/// Set or clear a trip's "pack by" reminder.
struct ReminderSheet: View {
    @Bindable var trip: Trip

    @Environment(\.dismiss) private var dismiss
    @State private var isOn: Bool
    @State private var packBy: Date
    @State private var permissionDenied = false

    init(trip: Trip) {
        self.trip = trip
        _isOn = State(initialValue: trip.packBy != nil)
        _packBy = State(initialValue: trip.packBy ?? ReminderSheet.defaultTime(for: trip))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Remind me to pack", isOn: $isOn.animation())
                        .tint(Theme.accent)
                    if isOn {
                        DatePicker("Pack by", selection: $packBy, in: Date()...)
                    }
                } footer: {
                    Group {
                        if permissionDenied {
                            Text("Notifications are turned off for Forget Nothing. Turn them on in Settings to get this reminder.")
                                .foregroundStyle(Theme.dangerText)
                        } else if isOn {
                            Text("You'll get a notification at this time.")
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .font(.appCaption)
                }
                .listRowBackground(Theme.surface)
            }
            .pageBackground()
            .navigationTitle("Reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { Task { await save() } } label: { Text("Save").foregroundStyle(Theme.onAccent) }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.medium])
    }

    private func save() async {
        guard isOn else {
            trip.packBy = nil
            ReminderScheduler.cancel(for: trip)
            dismiss()
            return
        }
        let allowed = await ReminderScheduler.requestAuthorization()
        trip.packBy = packBy
        ReminderScheduler.schedule(for: trip)
        if allowed {
            dismiss()
        } else {
            permissionDenied = true
        }
    }

    /// Default to 6pm the evening before the trip, or tomorrow evening if there's no date.
    private static func defaultTime(for trip: Trip) -> Date {
        let calendar = Calendar.current
        let base = trip.date.flatMap { calendar.date(byAdding: .day, value: -1, to: $0) }
            ?? calendar.date(byAdding: .day, value: 1, to: .now) ?? .now
        let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: base) ?? base
        return max(evening, Date().addingTimeInterval(3600))
    }
}
