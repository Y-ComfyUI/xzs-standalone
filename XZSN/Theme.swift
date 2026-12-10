import SwiftUI

enum Theme {
    static let bg = Color(red: 0.043, green: 0.055, blue: 0.071)
    static let bg2 = Color(red: 0.078, green: 0.098, blue: 0.118)
    static let card = Color.white.opacity(0.06)
    static let line = Color.white.opacity(0.10)
    static let text = Color(red: 0.93, green: 0.96, blue: 0.95)
    static let dim = Color(red: 0.62, green: 0.68, blue: 0.72)
    static let green = Color(red: 0.24, green: 0.90, blue: 0.60)
    static let red = Color(red: 0.95, green: 0.36, blue: 0.33)
    static let gold = Color(red: 0.98, green: 0.78, blue: 0.35)
}

extension View {
    func cardStyle(radius: CGFloat = 16) -> some View {
        self.padding(14)
            .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Theme.card))
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(Theme.line, lineWidth: 1))
    }
}
