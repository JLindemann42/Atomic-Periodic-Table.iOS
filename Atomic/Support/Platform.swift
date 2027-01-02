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

    // The app's own surfaces, by the names iOS has for them. A Mac keeps its colours.
    static let pageBackground = systemGroupedBackground
    static let cardBackground = secondarySystemGroupedBackground
    static let insetBackground = secondarySystemBackground
    static let sideBackground = systemGroupedBackground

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

extension UIColor {
    // The app's own surfaces: as on the other platforms, tinted cards on a white page. In the dark they are iOS's.
    private static let cardTint: UInt32 = 0xEEF0F8

    private static func inLight(_ light: UIColor, dark: UIColor) -> UIColor {
        UIColor { traits in traits.userInterfaceStyle == .dark ? dark.resolvedColor(with: traits) : light }
    }

    static let pageBackground = inLight(.white, dark: .systemGroupedBackground)
    static let cardBackground = inLight(UIColor(rgb: cardTint), dark: .secondarySystemGroupedBackground)
    /// A box inside a page of text.
    static let insetBackground = inLight(UIColor(rgb: cardTint), dark: .secondarySystemBackground)
    /// A column beside a page of text.
    static let sideBackground = inLight(UIColor(rgb: cardTint), dark: .systemGroupedBackground)

    /// Behind a list. A sheet in the dark keeps the background that iOS gives it.
    static let listBackground = UIColor { traits in
        traits.userInterfaceStyle == .dark && traits.userInterfaceLevel == .elevated
            ? .clear : pageBackground.resolvedColor(with: traits)
    }
}

extension Color {
    init(platform colour: UIColor) { self.init(uiColor: colour) }
}
#endif

extension View {
    /// The page behind a list or a form of cards. A Mac's is set where the page is.
    func pageSurface() -> some View {
        #if os(macOS)
        self
        #else
        scrollContentBackground(.hidden).background(Color(platform: .listBackground))
        #endif
    }

    /// The cards that rows of a list or a form are on.
    func cardRows() -> some View {
        #if os(macOS)
        self
        #else
        listRowBackground(Color(platform: .cardBackground))
        #endif
    }
}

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
        List { Group(content: content).cardRows() }.pageSurface()
        #endif
    }
}

/// A form of cards, for a screen with things to fill in.
struct CardForm<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        Form { Group(content: content).cardRows() }.pageSurface()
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
