import SakinaKit
import SwiftUI

struct HabitEditor: View {
    let title: LocalizedStringKey
    @State var name: String
    @State var color: HabitColor
    let save: (String, HabitColor) -> Void

    var body: some View {
        EditorSheet(title: title, canSave: name.trimmedOrNil != nil) {
            save(name, color)
        } fields: {
            TextField("Name", text: $name)
                .textFieldStyle(.roundedBorder)
            LabeledContent("Color") {
                HStack(spacing: 8) {
                    ForEach(HabitColor.allCases, id: \.self) { choice in
                        HabitColorButton(color: choice, isChosen: choice == color) { color = choice }
                    }
                }
            }
        }
    }
}

private struct HabitColorButton: View {
    let color: HabitColor
    let isChosen: Bool
    let choose: () -> Void

    var body: some View {
        Button(action: choose) {
            Circle()
                .fill(color.color)
                .frame(width: 18, height: 18)
                .padding(4)
                .overlay {
                    if isChosen {
                        Circle()
                            .strokeBorder(.primary, lineWidth: 2)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .tooltip(color.name)
        .accessibilityLabel(color.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}

private extension HabitColor {
    var name: String {
        switch self {
        case .blue: String(localized: "habitColor.blue", defaultValue: "Blue")
        case .orange: String(localized: "habitColor.orange", defaultValue: "Orange")
        case .green: String(localized: "habitColor.green", defaultValue: "Green")
        case .purple: String(localized: "habitColor.purple", defaultValue: "Purple")
        case .teal: String(localized: "habitColor.teal", defaultValue: "Teal")
        case .yellow: String(localized: "habitColor.yellow", defaultValue: "Yellow")
        case .pink: String(localized: "habitColor.pink", defaultValue: "Pink")
        case .indigo: String(localized: "habitColor.indigo", defaultValue: "Indigo")
        }
    }
}
