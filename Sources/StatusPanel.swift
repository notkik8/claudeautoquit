import AppKit
import SwiftUI

final class StatusModel: ObservableObject {
    @Published var lastEvent: (reason: ShutdownReason, date: Date)?
}

struct StatusPanel: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var model: StatusModel
    let icon: NSImage
    let quit: () -> Void

    private var dark: Bool { colorScheme == .dark }
    private var paper: Color { color(light: 0xF7F0E5, dark: 0x29231F) }
    private var ink: Color { color(light: 0x30251E, dark: 0xF3E7D8) }
    private var subdued: Color { color(light: 0x695449, dark: 0xC6B0A0) }
    private var accent: Color { color(light: 0x984532, dark: 0xF0A484) }
    private var card: Color { color(light: 0xFBF7EF, dark: 0x322A24) }
    private var line: Color { color(light: 0xE6D5C6, dark: 0x504036) }
    private var active: Color { color(light: 0x41664D, dark: 0xA7CB9F) }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            VStack(spacing: 0) {
                rule("Экран гаснет", symbol: "display")
                divider.padding(.leading, 41)
                rule("Крышка закрывается", symbol: "laptopcomputer")
                divider.padding(.leading, 41)
                rule("Интернет пропадает", symbol: "wifi.slash")
            }
            .padding(.vertical, 3)
            .background(card, in: RoundedRectangle(cornerRadius: 12))
            .overlay { RoundedRectangle(cornerRadius: 12).strokeBorder(line) }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Условия завершения Claude Desktop")

            if let event = model.lastEvent {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Последнее срабатывание")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(subdued)
                    let date = event.date.formatted(.dateTime.day().month(.abbreviated).hour().minute()
                        .locale(Locale(identifier: "ru_RU")))
                    Text("\(event.reason.rawValue) · \(date)")
                        .font(.system(size: 12))
                        .foregroundStyle(ink)
                }
                .accessibilityElement(children: .combine)
            }

            Button(action: quit) {
                Label("Выйти до следующего входа", systemImage: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
            }
            .buttonStyle(QuitButtonStyle(foreground: accent, fill: card, border: line))
            .help("Остановить наблюдение до следующего входа в macOS")
        }
        .padding(19)
        .frame(width: 316)
        .background(paper)
        .fixedSize(horizontal: true, vertical: true)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 52, height: 52)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                Text("Claude Auto Quit")
                    .font(.system(size: 25, weight: .medium, design: .serif))
                    .foregroundStyle(ink)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: 5) {
                    Circle().fill(active).frame(width: 6, height: 6).accessibilityHidden(true)
                    Text("Наблюдение включено")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(active)
                }
            }
        }
    }

    private var divider: some View {
        Rectangle().fill(line).frame(height: 1)
    }

    private func rule(_ text: String, symbol: String) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 18)
                .accessibilityHidden(true)
            Text(text)
                .font(.system(size: 13))
                .foregroundStyle(ink)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
    }

    private func color(light: UInt32, dark: UInt32) -> Color {
        let rgb = self.dark ? dark : light
        return Color(.sRGB, red: Double((rgb >> 16) & 255) / 255, green: Double((rgb >> 8) & 255) / 255,
                     blue: Double(rgb & 255) / 255, opacity: 1)
    }
}

private struct QuitButtonStyle: ButtonStyle {
    let foreground: Color
    let fill: Color
    let border: Color
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(foreground)
            .background(
                configuration.isPressed ? foreground.opacity(0.15) : (hovered ? foreground.opacity(0.07) : fill),
                in: RoundedRectangle(cornerRadius: 9)
            )
            .overlay { RoundedRectangle(cornerRadius: 9).strokeBorder(hovered ? foreground.opacity(0.5) : border) }
            .contentShape(RoundedRectangle(cornerRadius: 9))
            .onHover { hovered = $0 }
    }
}
