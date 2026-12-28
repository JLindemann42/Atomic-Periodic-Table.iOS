import SwiftUI

#if os(macOS)
import AppKit

typealias PlatformColor = NSColor
typealias PlatformFont = NSFont

// What SwiftUI only has on iOS, by the same names, so that a screen is written once. Each does what comes closest on a
// Mac, or nothing where a Mac has no such thing.

enum TitleDisplay { case inline, large }
enum KeyboardKind { case asciiCapable, numbersAndPunctuation }
enum Capitals { case never }

extension View {
    func navigationBarTitleDisplayMode(_: TitleDisplay) -> some View { self }
    func keyboardType(_: KeyboardKind) -> some View { self }
    func textInputAutocapitalization(_: Capitals) -> some View { self }
    func listSectionSpacing(_: CGFloat) -> some View { self }

    /// A Mac has no screen to cover, only a window: a large sheet over it.
    func fullScreenCover<Content: View>(
        isPresented: Binding<Bool>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        sheet(isPresented: isPresented, onDismiss: onDismiss) { content().frame(width: 860, height: 620) }
    }

    func fullScreenCover<Item: Identifiable, Content: View>(
        item: Binding<Item?>, onDismiss: (() -> Void)? = nil, @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        sheet(item: item, onDismiss: onDismiss) { content($0).frame(width: 860, height: 620) }
    }
}

extension ToolbarItemPlacement {
    static var topBarLeading: ToolbarItemPlacement { .navigation }
    static var topBarTrailing: ToolbarItemPlacement { .primaryAction }
}

extension NSColor {
    private static func inLightAndDark(_ light: UInt32, _ dark: UInt32) -> NSColor {
        NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? NSColor(rgb: dark) : NSColor(rgb: light) }
    }

    // The page and the cards on it. A Mac's own window colours are closer to each other than iOS's.
    static let systemGroupedBackground = inLightAndDark(0xF3F3F6, 0x1B1B1D)
    static let secondarySystemGroupedBackground = inLightAndDark(0xFFFFFF, 0x2A2A2D)
    static let systemBackground = inLightAndDark(0xFFFFFF, 0x1B1B1D)
    static let secondarySystemBackground = inLightAndDark(0xEDEDF1, 0x2A2A2D)
    static let systemGray4 = inLightAndDark(0xD1D1D6, 0x3A3A3C)

    /// `make` with the colour of a card, and whether that is a dark one.
    static func onCard(_ make: @escaping (_ card: NSColor, _ isDark: Bool) -> NSColor) -> NSColor {
        NSColor(name: nil) { look in
            let isDark = look.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return make(NSColor(rgb: isDark ? 0x2A2A2D : 0xFFFFFF), isDark)
        }
    }
}

extension Color {
    init(platform colour: NSColor) { self.init(nsColor: colour) }
}
#else
import UIKit

typealias PlatformColor = UIColor
typealias PlatformFont = UIFont

extension UIColor {
    /// By AppKit's name for the same colour space.
    convenience init(srgbRed red: CGFloat, green: CGFloat, blue: CGFloat, alpha: CGFloat) {
        self.init(red: red, green: green, blue: blue, alpha: alpha)
    }

    /// `make` with the colour of a card, and whether that is a dark one.
    static func onCard(_ make: @escaping (_ card: UIColor, _ isDark: Bool) -> UIColor) -> UIColor {
        UIColor { traits in
            make(UIColor.secondarySystemGroupedBackground.resolvedColor(with: traits), traits.userInterfaceStyle == .dark)
        }
    }
}

extension Color {
    init(platform colour: UIColor) { self.init(uiColor: colour) }
}
#endif

extension SearchFieldPlacement {
    /// Below the title and always there, on a phone.
    static var belowTitle: SearchFieldPlacement {
        #if os(macOS)
        .automatic
        #else
        .navigationBarDrawer(displayMode: .always)
        #endif
    }
}

/// Cards of rows: a list on iOS, and on a Mac the form its System Settings are made of.
struct GroupedList<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(macOS)
        Form(content: content)
            .formStyle(.grouped)
            // A row that can be pressed is not a push button.
            .buttonStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Color(platform: .systemGroupedBackground))
        #else
        List(content: content)
        #endif
    }
}

/// What a sheet that fills its window has at its top: two ends and a title between them.
struct SheetPage<Leading: View, Title: View, Trailing: View, Content: View>: View {
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let title: () -> Title
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content

    var body: some View {
        #if os(macOS)
        // A Mac's sheets have no bar at the top.
        VStack(spacing: 0) {
            ZStack {
                title().frame(maxWidth: .infinity)
                HStack {
                    leading()
                    Spacer()
                    trailing()
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            content().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(platform: .systemGroupedBackground))
        #else
        NavigationStack {
            content()
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading, content: leading)
                    ToolbarItem(placement: .principal, content: title)
                    ToolbarItem(placement: .topBarTrailing, content: trailing)
                }
        }
        #endif
    }
}
