// Apple
import SwiftUI

enum Style {
    // Constants
    static let fill = Color(red: 0x48 / 255, green: 0x48 / 255, blue: 0x4A / 255)
    static let ink = Color(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF7 / 255)
    static let alert = Color(red: 1, green: 0x45 / 255, blue: 0x3A / 255)
    static let hairline = Color.white.opacity(0.12)

    static let height: CGFloat = 42
    static let radius: CGFloat = 12
    static let leading: CGFloat = 15
    static let trailing: CGFloat = 17

    static let font = Font.system(size: 13, weight: .regular)
    static let iconFont = Font.system(size: 12, weight: .medium)
    static let iconBox: CGFloat = 14
    static let gap: CGFloat = 8
}
