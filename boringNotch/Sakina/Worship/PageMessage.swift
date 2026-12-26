import SwiftUI

struct PageMessage: View {
    let icon: String
    let title: LocalizedStringKey
    let button: LocalizedStringKey
    let action: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(.look(.accent))
            Text(title)
                .font(.headline)
                .foregroundStyle(.look(.ink))
            Button(button, action: action)
        }
    }
}
