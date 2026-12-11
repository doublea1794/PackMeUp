import SwiftUI

// MARK: - Bag counts

/// The Bags switch and, when it's on, a count for each kind of bag, the user's own named bags, and
/// a row to name another. Used in New trip and Edit bags. Goes inside a Form section.
struct BagPlanFields: View {
    @Binding var bringsBags: Bool
    @Binding var plan: BagPlan

    @State private var namingBag = false
    @State private var newBagName = ""

    var body: some View {
        Toggle("Bags", isOn: $bringsBags.animation())
            .tint(Theme.accent)
            .onChange(of: bringsBags) { _, isOn in
                // Turning bags on with none picked starts from one small suitcase.
                if isOn && plan.isEmpty { plan = .starter }
            }
        if bringsBags {
            ForEach(BagKind.allCases) { kind in
                row(title: kind.title, symbol: kind.symbol, count: $plan[kind])
            }
            ForEach($plan.custom) { $bag in
                row(title: bag.name, symbol: CustomBag.symbol, count: $bag.count)
            }
            .onDelete { offsets in
                withAnimation { plan.custom.remove(atOffsets: offsets) }
            }
            Button {
                newBagName = ""
                namingBag = true
            } label: {
                HStack(spacing: Space.m) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                        .frame(width: 32, height: 32)
                        .background(Theme.accentSoft, in: Circle())
                    Text("Add your own bag")
                        .font(.appBody)
                        .foregroundStyle(Theme.accentText)
                }
                .frame(minHeight: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .alert("Name your bag", isPresented: $namingBag) {
                TextField("Golf clubs, stroller…", text: $newBagName)
                    .textInputAutocapitalization(.sentences)
                Button("Cancel", role: .cancel) {}
                Button("Add") {
                    withAnimation { plan.addCustom(named: newBagName) }
                }
            }
        }
    }

    private func row(title: String, symbol: String, count: Binding<Int>) -> some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: symbol, size: 32)
            Text(title)
                .font(.appBody)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
            Spacer(minLength: Space.s)
            QuantityStepper(value: count, range: 0...BagPlan.maxPerKind, label: title)
        }
        .frame(minHeight: 48)
    }
}

// MARK: - On a trip

/// The trip's bags, under its progress. Pro adds the airline check: whether they'll cost extra.
/// Free users see only their bags, with no mention of airlines.
struct TripBagsCard: View {
    let trip: Trip
    let isPro: Bool
    var onEdit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                Image(systemName: BagKind.carryOn.symbol)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Bags")
                        .font(.appHeadline)
                        .foregroundStyle(Theme.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(trip.bagPlan.summary(keepingPartsTogether: true) ?? "None")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: Space.s)
                Button("Edit", action: onEdit)
                    .font(.appBody)
                    .foregroundStyle(Theme.accentText)
                    .accessibilityLabel("Edit bags")
            }

            if isPro && trip.showsAirline {
                if let airline = trip.airline {
                    AirlineBagCheck(airline: airline, plan: trip.bagPlan)
                } else {
                    Button(action: onEdit) {
                        HStack(spacing: Space.xs + 2) {
                            Image(systemName: "airplane")
                            Text("Pick your airline")
                        }
                    }
                    .buttonStyle(SoftButtonStyle())
                    .accessibilityHint("Checks whether your bags will cost extra")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .card(padding: CardRowMetrics.contentInset)
    }
}

/// The check for one airline, once its policy is in: reading it, or couldn't read it.
struct AirlineBagCheck: View {
    let airline: Airline
    let plan: BagPlan
    @Environment(BagPolicyStore.self) private var store

    var body: some View {
        Group {
            if let policy = store.policy(for: airline.code) {
                BagCheckView(check: BagCheck(plan: plan, policy: policy), policy: policy,
                             uncheckedBags: plan.custom.filter { $0.count > 0 }.map(\.name))
            } else if store.lookups[airline.code] == .unavailable {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Couldn't read \(airline.name)'s bag policy right now.")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Try again") { Task { await store.retry(airline.code) } }
                        .font(.appSubhead)
                        .foregroundStyle(Theme.accentText)
                        .frame(minHeight: 32)
                }
            } else {
                HStack(spacing: Space.s) {
                    ProgressView()
                    Text("Reading \(airline.name)'s bag policy…")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .task(id: airline.code) { await store.lookUp(airline.code) }
    }
}

/// The airline check: a headline, then each kind of bag with whether the fare includes it.
struct BagCheckView: View {
    let check: BagCheck
    let policy: AirlineBagPolicy
    /// The user's own named bags, which the check can't judge.
    var uncheckedBags: [String] = []

    private var source: String {
        guard let checkedAt = policy.checkedAt else { return "Fares and routes differ." }
        return "Checked against their site \(checkedAt.formatted(.dateTime.month(.abbreviated).day())). Fares and routes differ."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.s) {
                Image(systemName: check.isAllIncluded ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                    .foregroundStyle(check.isAllIncluded ? Theme.accentText : Theme.dangerText)
                Text(check.headline)
                    .font(.appSubheadStrong)
                    .foregroundStyle(Theme.textPrimary)
            }
            ForEach(check.lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                    Text(line.kind.countText(line.bringing))
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textPrimary)
                    Spacer(minLength: Space.s)
                    Text(line.verdict)
                        .font(.appSubhead)
                        .foregroundStyle(line.extra > 0 ? Theme.dangerText : Theme.textSecondary)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
            if !uncheckedBags.isEmpty {
                Text("Check \(ListFormatter.localizedString(byJoining: uncheckedBags)) with \(policy.name) directly.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("Estimate for \(policy.name) \(policy.fare). \(source)")
                .font(.appCaption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Link(destination: policy.url) {
                HStack(spacing: Space.xs) {
                    Text("\(policy.name) bag fees")
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 12, weight: .semibold))
                }
                .font(.appCaption)
                .foregroundStyle(Theme.accentText)
                .frame(minHeight: 32)
            }
        }
    }
}

// MARK: - Edit a trip's bags

/// Change the trip's bags, and for Pro, its airline. Free users see only the bag counts.
struct TripBagsSheet: View {
    @Bindable var trip: Trip
    @Environment(\.dismiss) private var dismiss
    @Environment(Entitlements.self) private var entitlements

    @State private var bringsBags: Bool
    @State private var plan: BagPlan
    @State private var airline: Airline?
    @State private var travelMode: TravelMode?
    @State private var showingPaywall = false

    init(trip: Trip) {
        self.trip = trip
        _travelMode = State(initialValue: trip.travelMode)
        _bringsBags = State(initialValue: trip.bringsBags)
        _plan = State(initialValue: trip.bringsBags ? trip.bagPlan : .starter)
        _airline = State(initialValue: trip.airline)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TravelModePicker(selection: $travelMode)
                } header: {
                    SectionLabel("How will you get there?")
                }
                .listRowBackground(Theme.surface)

                Section {
                    BagPlanFields(bringsBags: $bringsBags, plan: $plan)
                }
                .listRowBackground(Theme.surface)

                if bringsBags && !entitlements.isPro && (travelMode == nil || travelMode == .air) {
                    Section {
                        Button { showingPaywall = true } label: {
                            HStack(spacing: Space.m) {
                                CategoryChip(symbol: "airplane", size: 32)
                                Text("Airline bag check")
                                    .foregroundStyle(Theme.textPrimary)
                                Spacer()
                                Text("Pro")
                                    .font(.appCaption)
                                    .foregroundStyle(Theme.accentText)
                                    .padding(.horizontal, Space.s)
                                    .padding(.vertical, Space.xs)
                                    .background(Theme.accentSoft, in: Capsule())
                            }
                        }
                    } header: {
                        SectionLabel("Bag fees")
                    } footer: {
                        Text("With Pro, pick your airline to see if your bags will cost extra.")
                            .font(.appCaption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }

                if bringsBags && entitlements.isPro && (travelMode == nil || travelMode == .air) {
                    Section {
                        NavigationLink {
                            AirlinePicker(selection: $airline)
                        } label: {
                            HStack {
                                Text("Airline")
                                Spacer()
                                Text(airline?.name ?? "None")
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }
                        if let airline, !plan.isEmpty {
                            AirlineBagCheck(airline: airline, plan: plan)
                                .padding(.vertical, Space.xs)
                        }
                    } header: {
                        SectionLabel("Bag fees")
                    } footer: {
                        Text("Pick the airline you're flying to see if your bags will cost extra.")
                            .font(.appCaption)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .listRowBackground(Theme.surface)
                }
            }
            .pageBackground()
            .navigationTitle("Bags")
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
        .presentationDetents([.large])
        .sheet(isPresented: $showingPaywall) { ProPaywallView() }
    }

    private func save() {
        let plan = plan.withoutEmptyCustomBags
        trip.travelMode = travelMode
        trip.bringsBags = bringsBags && !plan.isEmpty
        trip.bagPlan = trip.bringsBags ? plan : BagPlan()
        if entitlements.isPro { trip.airline = airline }
        dismiss()
    }
}

/// Pick the airline a trip flies, or none. Every listed airline can be picked: one the server
/// hasn't read yet gets read when it's picked.
struct AirlinePicker: View {
    @Binding var selection: Airline?
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private var matches: [Airline] {
        let query = query.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return Airline.directory }
        return Airline.directory.filter {
            $0.name.localizedStandardContains(query) || $0.code.caseInsensitiveCompare(query) == .orderedSame
        }
    }

    var body: some View {
        List {
            Section {
                if query.isEmpty { row(nil) }
                ForEach(matches) { row($0) }
            } footer: {
                Text("Bag rules are read from each airline's own site and checked again every week.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .pageBackground()
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Airline")
        .overlay {
            if matches.isEmpty { ContentUnavailableView.search(text: query) }
        }
        .navigationTitle("Airline")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(_ airline: Airline?) -> some View {
        Button {
            selection = airline
            dismiss()
        } label: {
            HStack {
                Text(airline?.name ?? "None")
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                if selection == airline {
                    Image(systemName: "checkmark")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accentText)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selection == airline ? .isSelected : [])
    }
}

// MARK: - Getting there

/// By air, by land or by sea, as a segmented control. Nothing is picked until the user taps one.
struct TravelModePicker: View {
    @Binding var selection: TravelMode?

    var body: some View {
        Picker("How will you get there?", selection: $selection.animation()) {
            ForEach(TravelMode.allCases) { mode in
                Text(mode.title).tag(Optional(mode))
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .accessibilityLabel("How will you get there?")
        .padding(.vertical, Space.xs)
    }
}
