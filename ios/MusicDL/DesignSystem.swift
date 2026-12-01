import SwiftUI

enum MusicDesign {
    static let onAccent = Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .black : .white })
    static let gutter: CGFloat = 20
    static let spacing: CGFloat = 16
    static let coverRadius: CGFloat = 10
    static let surface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.086, green: 0.125, blue: 0.114, alpha: 1)
            : .white
    })
    static func canvas(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(red: 0.051, green: 0.078, blue: 0.071) : Color(red: 0.969, green: 0.973, blue: 0.953)
    }
    static func panel(_ scheme: ColorScheme) -> Color { surface }
}

extension Song: Identifiable { var idForUI: String { key }; var identity: String { key } }
// Song's platform id is already an Identifiable witness. Composite keys are
// supplied explicitly to lists so cross-platform results never collide.

struct CoverArt: View {
    let url: String
    let title: String
    var radius: CGFloat = MusicDesign.coverRadius
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                let colors = Self.palette(title)
                Canvas { context, size in
                    let bounds = CGRect(origin: .zero, size: size)
                    context.fill(Path(bounds), with: .color(colors[0]))
                    let side = max(size.width, size.height)
                    for factor: CGFloat in [0.42, 0.72, 1.02, 1.32] {
                        let diameter = side * factor
                        let disc = CGRect(x: size.width * 0.78 - diameter / 2,
                                          y: size.height * 0.19 - diameter / 2,
                                          width: diameter, height: diameter)
                        context.stroke(Path(ellipseIn: disc), with: .color(colors[1]), lineWidth: side * 0.066)
                    }
                }
                if let link = Self.imageURL(url) {
                    AsyncImage(url: link) { image in image.resizable().scaledToFill() } placeholder: { Color.clear }
                }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }.clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .accessibilityHidden(true)
    }
    static func palette(_ seed: String) -> [Color] {
        let index = seed.unicodeScalars.reduce(0) { ($0 + Int($1.value)) % 4 }
        return [
            [Color(red: 0.79, green: 0.42, blue: 0.32), Color(red: 0.30, green: 0.16, blue: 0.23)],
            [Color(red: 0.38, green: 0.53, blue: 0.50), Color(red: 0.10, green: 0.24, blue: 0.29)],
            [Color(red: 0.48, green: 0.49, blue: 0.68), Color(red: 0.21, green: 0.22, blue: 0.40)],
            [Color(red: 0.74, green: 0.61, blue: 0.37), Color(red: 0.32, green: 0.27, blue: 0.24)]
        ][index]
    }
    static func imageURL(_ raw: String) -> URL? {
        guard !raw.isEmpty, let value = URL(string: raw, relativeTo: URL(string: "http://127.0.0.1:37777"))?.absoluteURL,
              ["http", "https"].contains(value.scheme ?? "") else { return nil }
        return value
    }
}

struct SectionHeading: View {
    let title: String
    var subtitle: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(.title2, design: .rounded, weight: .bold)).accessibilityAddTraits(.isHeader)
            if let subtitle { Text(subtitle).font(.subheadline).foregroundStyle(.secondary) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct NativeEmptyState: View {
    @Environment(\.musicAccent) private var accent
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).font(.title3.weight(.medium)).foregroundStyle(accent)
                .frame(width: 40, height: 40).background(accent.opacity(0.09), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.padding(.vertical, 16).accessibilityElement(children: .combine)
    }
}

private struct CollectionSurface: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.scrollContentBackground(.hidden).background(MusicDesign.canvas(scheme))
    }
}

extension View {
    func musicListSurface() -> some View { modifier(CollectionSurface()) }
}

struct SourcePill: View {
    @Environment(\.musicAccent) private var accent
    let title: String
    var selected = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.subheadline.weight(selected ? .semibold : .regular))
                .padding(.horizontal, 15).padding(.vertical, 10)
                .foregroundStyle(selected ? MusicDesign.onAccent : Color.primary)
                .background(selected ? accent : Color.secondary.opacity(0.09), in: Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
    }
}
