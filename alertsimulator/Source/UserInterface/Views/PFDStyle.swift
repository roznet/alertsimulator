import SwiftUI

/// Colours and measures of the display. It looks the same in light and dark: it imitates a screen.
enum PFDStyle {
    static let warning = Color(red: 1, green: 0.23, blue: 0.19)
    static let caution = Color(red: 1, green: 0.88, blue: 0.1)
    static let cyan = Color(red: 0.21, green: 0.84, blue: 0.91)
    static let window = Color(white: 0.04)
    static let frame = Color(red: 0.73, green: 0.74, blue: 0.75)
    static let panel = Color(red: 0.07, green: 0.08, blue: 0.09)

    static func color(_ level: CASLevel) -> Color {
        switch level {
        case .warning: return warning
        case .caution: return caution
        case .advisory, .message: return .white
        }
    }

    /// Text on a field of the level's colour
    static func ink(_ level: CASLevel) -> Color {
        level == .warning ? .white : .black
    }
}

/// Where things go. By the size of the window, never by device: an iPad window can have any size.
enum PFDLayout {
    enum Panel { case beside, above, over }

    static func panel(in size: CGSize) -> Panel {
        if size.width < 700 || size.height < 500 { return .over }
        return size.width > size.height ? .beside : .above
    }

    /// Room for the tapes and the compass
    static func isFull(_ size: CGSize) -> Bool {
        size.width >= 540 && size.height > 380
    }
}
