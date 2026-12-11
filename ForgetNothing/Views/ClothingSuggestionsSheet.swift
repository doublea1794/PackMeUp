import SwiftUI

/// Clothes suggested for the trip's weather. Nothing is added until the user picks items and
/// taps Add: one at a time, or all of them with Select all.
struct ClothingSuggestionsSheet: View {
    let trip: Trip
    let weather: TripWeatherSummary

    @Environment(\.dismiss) private var dismiss
    @State private var result: ClothingSuggester.Result?
    @State private var picked: Set<UUID> = []

    private var suggestions: [ClothingSuggestion] { result?.suggestions ?? [] }
    private var allPicked: Bool { !suggestions.isEmpty && picked.count == suggestions.count }

    var body: some View {
        NavigationStack {
            Group {
                if let result {
                    if result.suggestions.isEmpty {
                        ContentUnavailableView("You're all set", systemImage: "checkmark.circle",
                                               description: Text("Your list already has everything we'd suggest for this weather."))
                    } else {
                        list(result)
                    }
                } else {
                    VStack(spacing: Space.m) {
                        ProgressView()
                        Text("Picking clothes for the weather…")
                            .font(.appSubhead)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .pageBackground()
            .navigationTitle("Suggested clothes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(action: addPicked) {
                        Text(picked.isEmpty ? "Add" : "Add \(picked.count)")
                            .foregroundStyle(picked.isEmpty ? Theme.textTertiary : Theme.onAccent)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .disabled(picked.isEmpty)
                }
            }
        }
        .foregroundStyle(Theme.textPrimary)
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
        .presentationDetents([.large])
        .task {
            guard result == nil else { return }
            result = await ClothingSuggester.suggest(for: weather, travelMode: trip.travelMode,
                                                     existingItems: trip.items.map(\.name))
        }
    }

    private func list(_ result: ClothingSuggester.Result) -> some View {
        List {
            Section {
                ForEach(result.suggestions) { suggestion in
                    row(suggestion)
                }
            } header: {
                HStack(alignment: .firstTextBaseline) {
                    SectionLabel(weather.description())
                    Spacer(minLength: Space.s)
                    Button(allPicked ? "Deselect all" : "Select all") {
                        withAnimation(.easeOut(duration: 0.15)) {
                            picked = allPicked ? [] : Set(result.suggestions.map(\.id))
                        }
                    }
                    .font(.appLabel)
                    .foregroundStyle(Theme.accentText)
                    .textCase(nil)
                }
            } footer: {
                Text(result.source == .onDeviceAI
                     ? "Suggested by Apple Intelligence on your device. Pick what you want to add."
                     : "Based on the \(weather.isForecast ? "forecast" : "usual weather"). Pick what you want to add.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func row(_ suggestion: ClothingSuggestion) -> some View {
        let isPicked = picked.contains(suggestion.id)
        return Button {
            withAnimation(.easeOut(duration: 0.15)) {
                if isPicked { picked.remove(suggestion.id) } else { picked.insert(suggestion.id) }
            }
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundStyle(isPicked ? Theme.accent : Theme.textTertiary)
                    .contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: Space.s) {
                        Text(suggestion.name)
                            .font(.appBody)
                            .foregroundStyle(Theme.textPrimary)
                        QuantityBadge(quantity: suggestion.quantity)
                    }
                    if !suggestion.reason.isEmpty {
                        Text(suggestion.reason)
                            .font(.appCaption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isPicked ? [.isButton, .isSelected] : .isButton)
    }

    private func addPicked() {
        for suggestion in suggestions where picked.contains(suggestion.id) {
            trip.addItem(suggestion.name, category: suggestion.category, quantity: suggestion.quantity)
        }
        dismiss()
    }
}
