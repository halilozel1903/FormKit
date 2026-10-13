import SwiftUI

enum Theme {
    static let accent = Color(red: 0.33, green: 0.31, blue: 0.86)
}

/// A rounded card holding a group of fields, on the grouped background.
struct FormCard<Content: View>: View {
    var title: String? = nil
    var systemImage: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                HStack(spacing: 8) {
                    if let systemImage {
                        Image(systemName: systemImage)
                            .foregroundStyle(Theme.accent)
                    }
                    Text(title)
                }
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// The navigation bar every screen uses: an inline title on an always-visible bar background,
/// so the title never fades away while scrolling.
extension View {
    func formNavigationBar(_ title: String) -> some View {
        self
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
    }
}

extension Double {
    var dollars: String {
        formatted(.currency(code: "USD"))
    }
}
