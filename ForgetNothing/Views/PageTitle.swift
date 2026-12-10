import SwiftUI

/// A page's big title, drawn as the first row of its list so it starts on the same vertical line
/// as the category icons and the cards' content below it. Pair it with `.inlinePageTitle(_:)` on the list.
struct PageTitle: View {
    let text: String
    /// Inset from the row's edge. The default suits an inset-grouped list, whose rows already start
    /// at the cards' edge; a plain list adds the cards' margin.
    var leading: CGFloat = CardRowMetrics.contentInset

    var body: some View {
        Text(text)
            .font(.appDisplay)
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
            .pageTitleRow(leading: leading)
    }
}

extension View {
    /// Places a page title in its list: no card or separator, inset like the cards' content.
    func pageTitleRow(leading: CGFloat = CardRowMetrics.contentInset) -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: leading, bottom: 0, trailing: Space.m))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    /// Places a line of text under a page title, such as a screen's intro, on the same left edge.
    func pageIntroRow() -> some View {
        listRowInsets(EdgeInsets(top: 0, leading: CardRowMetrics.contentInset,
                                 bottom: Space.s, trailing: CardRowMetrics.contentInset))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }

    /// Names the page, and shows the name small in the bar once the big title in the list has
    /// scrolled away. Apply it to the list whose first row is the page title.
    func inlinePageTitle(_ title: String) -> some View {
        modifier(InlinePageTitle(title: title))
    }
}

private struct InlinePageTitle: ViewModifier {
    let title: String
    @State private var isScrolled = false

    func body(content: Content) -> some View {
        content
            // Drop the list's default gap above its first row, so the title sits where the bar's
            // own large title would.
            .contentMargins(.top, 0, for: .scrollContent)
            .modifier(ScrolledPastTitle(isScrolled: $isScrolled))
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(.appHeadline)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .opacity(isScrolled ? 1 : 0)
                        .animation(.easeInOut(duration: 0.2), value: isScrolled)
                        .accessibilityHidden(!isScrolled)
                }
            }
    }
}

/// Reports when the list has scrolled its title row (44pt or more) up under the bar.
/// Before iOS 18 there is no scroll geometry to read, so the bar stays empty there.
private struct ScrolledPastTitle: ViewModifier {
    @Binding var isScrolled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 18, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > 44
            } action: { _, scrolled in
                isScrolled = scrolled
            }
        } else {
            content
        }
    }
}
