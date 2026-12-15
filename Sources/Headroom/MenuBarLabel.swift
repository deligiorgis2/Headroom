import AppKit
import SwiftUI

/// The menu bar item: a small caption over a value for each figure, drawn to a template image
/// so macOS colors it for light and dark menu bars.
enum MenuBarLabel {
    private struct Content: View {
        let items: [(caption: String, value: String)]
        var body: some View {
            HStack(spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(spacing: -1) {
                        Text(item.caption).font(.system(size: 8, weight: .semibold)).tracking(0.4)
                        Text(item.value).font(.system(size: 12, weight: .semibold).monospacedDigit())
                    }
                }
            }
            .foregroundStyle(.black)
            .fixedSize()
        }
    }

    /// The icon shown when no figure is on: the tank from the app icon, as a template shape.
    private struct Glyph: View {
        var body: some View {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 5).stroke(.black, lineWidth: 1.6).frame(width: 10, height: 16)
                RoundedRectangle(cornerRadius: 2.5).fill(.black).frame(width: 6.4, height: 6).padding(.bottom, 2)
            }
            .frame(width: 14, height: 18)
        }
    }

    @MainActor static func image(_ items: [(caption: String, value: String)]) -> NSImage {
        let r = items.isEmpty ? ImageRenderer(content: AnyView(Glyph())) : ImageRenderer(content: AnyView(Content(items: items)))
        r.scale = NSScreen.main?.backingScaleFactor ?? 2
        let img = r.nsImage ?? NSImage(size: NSSize(width: 1, height: 1))
        img.isTemplate = true
        return img
    }
}
