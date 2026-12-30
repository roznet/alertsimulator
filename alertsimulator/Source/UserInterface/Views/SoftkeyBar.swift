import SwiftUI

struct Softkey: Identifiable {
    enum Look { case normal, white, warning, caution }

    let title: String
    var look: Look = .normal
    var enabled = true
    let action: () -> Void

    var id: String { title }
}

/// The row of keys along the bottom, the alerts key last. The controls of the app are keys too, so nothing breaks the likeness.
struct SoftkeyBar: View {
    let keys: [Softkey]
    let alertsKey: Softkey
    /// Unused keys between the two, as on the aircraft, where there is room
    let blanks: Int

    var body: some View {
        HStack(spacing: 3) {
            ForEach(keys) { key($0) }
            ForEach(0..<blanks, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(white: 0.09))
                    .stroke(Color(white: 0.22))
                    .accessibilityHidden(true)
            }
            key(alertsKey)
                .accessibilityIdentifier("alertsKey")
        }
        .frame(height: 60)
        .padding(3)
        .background(.black)
    }

    private func key(_ key: Softkey) -> some View {
        Button(action: key.action) {
            Text(key.title)
                .font(.headline)
                .fontWidth(.condensed)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(ink(key.look))
                .background(LinearGradient(colors: colors(key.look), startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 4))
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(white: 0.45)))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!key.enabled)
        .opacity(key.enabled ? 1 : 0.4)
    }

    private func ink(_ look: Softkey.Look) -> Color {
        look == .normal || look == .warning ? .white : .black
    }

    private func colors(_ look: Softkey.Look) -> [Color] {
        switch look {
        case .normal: return [Color(white: 0.25), Color(white: 0.09)]
        case .white: return [.white, Color(red: 0.84, green: 0.87, blue: 0.89)]
        case .warning: return [Color(red: 0.94, green: 0.33, blue: 0.23), Color(red: 0.79, green: 0.15, blue: 0.06)]
        case .caution: return [Color(red: 1, green: 0.91, blue: 0.37), Color(red: 0.93, green: 0.77, blue: 0.1)]
        }
    }
}
