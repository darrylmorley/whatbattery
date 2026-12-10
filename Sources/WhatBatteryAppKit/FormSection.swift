import SwiftUI

/// A settings `Form` section whose header is the `heading` token. A grouped
/// form draws its headers in the form's own font, so once the form takes
/// `body` (to follow the text scale) a plain `Section("Title")` header would
/// lose its weight.
public struct FormSection<Content: View>: View {
    private let title: String
    private let content: Content

    public init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    public var body: some View {
        Section {
            content
        } header: {
            Text(title).scaledFont(token: .heading)
        }
    }
}
