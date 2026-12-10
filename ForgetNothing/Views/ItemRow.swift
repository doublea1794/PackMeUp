import SwiftUI

/// One checklist row. Tap anywhere to check it off; use the pencil beside it, swipe or long-press to edit.
struct ItemRow: View {
    let item: PackingItem
    var onToggle: () -> Void
    var onEdit: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            CheckCircle(isOn: item.isPacked)
            Text(item.name)
                .font(.appBody)
                .strikethrough(item.isPacked, color: Theme.textTertiary)
                .foregroundStyle(item.isPacked ? Theme.textSecondary : Theme.textPrimary)
            QuantityBadge(quantity: item.quantity)
            Spacer(minLength: 0)
        }
        .frame(minHeight: 52)
        .opacity(item.isPacked ? 0.6 : 1)
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .sensoryFeedback(.selection, trigger: item.isPacked)
        .contextMenu {
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.name), quantity \(item.quantity)")
        .accessibilityValue(item.isPacked ? "Packed" : "Not packed")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Edit", onEdit)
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

// MARK: - Card rows with an edit button beside them

enum CardRowMetrics {
    /// Width of the column right of the card that holds each row's pencil.
    static let editColumn: CGFloat = 44
    /// Corner radius of the card. At least as round as an inset-grouped list section, which clips
    /// the left corners, so the left and right corners match.
    static let cornerRadius: CGFloat = 26
}

/// A list row drawn as one slice of a card that stops short of the right edge, with a pencil
/// button in the gap. Use inside an inset-grouped `List` section; pass where the row sits so the
/// card's corners are rounded on its first and last rows.
struct EditableCardRow<Content: View>: View {
    let itemName: String
    let isFirst: Bool
    let isLast: Bool
    var onEdit: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 0) {
            content
                .padding(.leading, Space.l)
                .padding(.trailing, Space.m)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onEdit) {
                Image(systemName: "pencil")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: CardRowMetrics.editColumn, height: 44)
                    .contentShape(Rectangle())
            }
            // Borderless, so only the pencil edits; the rest of the row keeps its own action.
            .buttonStyle(.borderless)
            .accessibilityLabel("Edit \(itemName)")
        }
        .alignmentGuide(.listRowSeparatorTrailing) { d in d.width - CardRowMetrics.editColumn }
        .listRowInsets(EdgeInsets())
        .listRowBackground(CardRowBackground(isFirst: isFirst, isLast: isLast))
        .listRowSeparatorTint(Theme.border)
    }
}

private struct CardRowBackground: View {
    let isFirst: Bool
    let isLast: Bool

    var body: some View {
        let radius = CardRowMetrics.cornerRadius
        UnevenRoundedRectangle(topLeadingRadius: isFirst ? radius : 0,
                               bottomLeadingRadius: isLast ? radius : 0,
                               bottomTrailingRadius: isLast ? radius : 0,
                               topTrailingRadius: isFirst ? radius : 0,
                               style: .continuous)
            .fill(Theme.surface)
            .padding(.trailing, CardRowMetrics.editColumn)
    }
}
