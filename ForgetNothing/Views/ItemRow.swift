import SwiftUI

/// One checklist row. Tap the circle to check the item off; tap anywhere else on the row to edit it.
struct ItemRow: View {
    let item: PackingItem
    var onToggle: () -> Void
    var onEdit: () -> Void

    var body: some View {
        EditableCardRow(itemName: item.name, quantity: item.quantity, onEdit: onEdit) {
            Button(action: onToggle) {
                CheckCircle(isOn: item.isPacked)
                    // The padding is part of the button, so the row's whole left end checks it off.
                    .padding(.leading, CardRowMetrics.contentInset)
                    .padding(.trailing, Space.m)
                    .frame(minHeight: CardRowMetrics.rowHeight)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(item.name)
            .accessibilityValue(item.isPacked ? "Packed" : "Not packed")
            .accessibilityAddTraits(.isToggle)
        } content: {
            HStack(spacing: Space.s) {
                Text(item.name)
                    .font(.appBody)
                    .strikethrough(item.isPacked, color: Theme.textTertiary)
                    .foregroundStyle(item.isPacked ? Theme.textSecondary : Theme.textPrimary)
                QuantityBadge(quantity: item.quantity)
            }
        }
        .opacity(item.isPacked ? 0.6 : 1)
        .sensoryFeedback(.selection, trigger: item.isPacked)
    }
}

private struct CheckCircle: View {
    let isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(isOn ? Theme.accent : Theme.textTertiary, lineWidth: 1.5)
            if isOn {
                Circle().fill(Theme.accent)
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
            }
        }
        .frame(width: 24, height: 24)
        .scaleEffect(isOn ? 1 : 0.94)
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0.45), value: isOn)
    }
}

// MARK: - Card rows you tap to edit

enum CardRowMetrics {
    /// Inset from a card's edge to its content. Category headers, the trip title and the progress
    /// card use it too, so icons, check circles and text all start on one vertical line.
    static let contentInset: CGFloat = Space.l + Space.xs
    /// Gap between the screen edge and a card in a plain list, matching an inset-grouped list's
    /// side margin on iPhone, so cards line up on every screen.
    static let listMargin: CGFloat = Space.l + Space.xs
    /// Shortest a row gets, which keeps its tap targets comfortably large.
    static let rowHeight: CGFloat = 52
}

/// A list row on a card. Tapping the row edits the item; a pencil at its right end is the cue.
/// `leading` holds a control with its own action, such as the checklist's circle, and brings its
/// own inset from the card's edge. Use inside an inset-grouped `List` section.
struct EditableCardRow<Leading: View, Content: View>: View {
    let itemName: String
    let quantity: Int
    var onEdit: () -> Void
    @ViewBuilder var leading: Leading
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 0) {
            leading
            Button(action: onEdit) {
                HStack(spacing: Space.m) {
                    content
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "pencil")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                        .accessibilityHidden(true)
                }
                .padding(.leading, Leading.self == EmptyView.self ? CardRowMetrics.contentInset : 0)
                .padding(.trailing, CardRowMetrics.contentInset)
                .frame(minHeight: CardRowMetrics.rowHeight)
                .contentShape(Rectangle())
            }
            // Plain, so a leading control in the same row keeps its own tap.
            .buttonStyle(.plain)
            .accessibilityLabel("\(itemName), quantity \(quantity)")
            .accessibilityHint("Edits this item")
        }
        .listRowInsets(EdgeInsets())
        .listRowBackground(Theme.surface)
        .listRowSeparatorTint(Theme.border)
    }
}

extension EditableCardRow where Leading == EmptyView {
    init(itemName: String, quantity: Int, onEdit: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.init(itemName: itemName, quantity: quantity, onEdit: onEdit, leading: { EmptyView() }, content: content)
    }
}
