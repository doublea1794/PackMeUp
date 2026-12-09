import SwiftUI

/// One checklist row. Tap anywhere to check it off; swipe or long-press to edit or delete.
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
        .accessibilityLabel(item.quantity > 1 ? "\(item.name), \(item.quantity)" : item.name)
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
