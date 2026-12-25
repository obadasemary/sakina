import SwiftUI

struct NotSavingText: View {
    var text: LocalizedStringKey = "Marks aren't being saved right now."

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(Color.prayerSecondary)
            .lineLimit(1)
    }
}
