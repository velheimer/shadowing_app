import SwiftUI
import UIKit

enum Palette {
    static let background = adaptive(light: 0xF5F4EF, dark: 0x121D1C)
    static let card = adaptive(light: 0xFFFFFF, dark: 0x1C2A28)
    static let ink = adaptive(light: 0x183C36, dark: 0xEBF1EA)
    static let muted = adaptive(light: 0x68746D, dark: 0xA6B6AE)
    static let accent = adaptive(light: 0x216657, dark: 0xA0D7BD)
    static let accentFill = adaptive(light: 0x216657, dark: 0x356D59)
    static let softAccent = adaptive(light: 0xEAF1E9, dark: 0x2A4036)
    static let orange = adaptive(light: 0xAE4F2A, dark: 0xF1AA82)
    static let line = adaptive(light: 0xE3E7DE, dark: 0x35433D)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.card, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).stroke(Palette.line.opacity(0.7), lineWidth: 1))
    }
}

struct SectionLabel: View {
    let number: String
    let title: String

    var body: some View {
        HStack(spacing: 8) {
            Text(number).foregroundStyle(Palette.orange)
            Text(title).foregroundStyle(Palette.muted)
        }
        .font(.caption.weight(.semibold))
        .tracking(1.8)
        .accessibilityElement(children: .combine)
    }
}

struct FilledButtonStyle: ButtonStyle {
    var color: Color = Palette.accentFill

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 17))
            .contentShape(RoundedRectangle(cornerRadius: 17))
    }
}

struct RoundIconButton: View {
    let symbol: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 46, height: 46)
                .background(Palette.card, in: Circle())
                .overlay(Circle().stroke(Palette.line, lineWidth: 1))
        }
        .accessibilityLabel(label)
    }
}

