import SakinaKit
import SwiftUI

struct TaskEntryView: View {
    static let width: CGFloat = 330

    @Bindable var entry: TaskEntry
    let palette: LookPalette

    @FocusState private var isNameFocused: Bool
    @State private var isChoosingDay = false

    private var services: PlannerServices { entry.services }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            nameField
            dayButton
            if isChoosingDay {
                calendar
            }
            HStack(spacing: 5) {
                TimeChip(title: "From", minute: $entry.draft.startMinute, locale: locale)
                TimeChip(title: "To", minute: endMinute, isChosen: !hasUsualLength, locale: locale)
            }
            HStack(spacing: 5) {
                lengthButton(30, title: Text("\(services.timeText.number(30)) min"))
                lengthButton(60, title: Text("1 hour"))
                lengthButton(90, title: Text("1½ hours"))
                Spacer(minLength: 0)
                saveButton
            }
            if let note {
                Text(note)
                    .font(.system(size: 11))
                    .foregroundStyle(.look(.secondary))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if entry.task != nil {
                deleteButton
            }
        }
        .font(.system(size: 11.5))
        .foregroundStyle(.look(.ink))
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(width: Self.width)
        .lookSurface(.card, in: RoundedRectangle(cornerRadius: 14))
        .background {
            IslandFill(palette: palette, isSolid: true)
                .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .look(palette)
        .environment(\.layoutDirection, CityCatalog.layoutDirection)
        .onAppear { isNameFocused = true }
    }

    private var locale: Locale { services.timeText.locale }

    private var hasUsualLength: Bool {
        [30, 60, 90].contains(entry.draft.minutes)
    }

    private var note: LocalizedStringKey? {
        if entry.isTaskGone {
            "This task was deleted. You can add it again."
        } else if entry.isRefused || !services.store.canWrite {
            .tasksNotSaving
        } else if entry.draft.minutes == 0 {
            "The end can't be the same as the start."
        } else {
            nil
        }
    }

    private var nameField: some View {
        TextField("Task name", text: $entry.draft.name)
            .textFieldStyle(.plain)
            .font(.system(size: 12.5))
            .multilineTextAlignment(CityCatalog.layoutDirection == .rightToLeft ? .trailing : .leading)
            .environment(\.layoutDirection, .leftToRight)
            .focused($isNameFocused)
            .onSubmit(entry.save)
            .padding(.horizontal, 10)
            .frame(height: 28)
            .lookSurface(.control, in: RoundedRectangle(cornerRadius: 8))
            .overlay {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(.look(isNameFocused ? .accent : .secondary).opacity(isNameFocused ? 1 : 0.4))
            }
    }

    private var dayButton: some View {
        Button {
            isChoosingDay.toggle()
        } label: {
            HStack(spacing: 4) {
                if entry.draft.day == services.today {
                    Text("Today")
                } else {
                    Text(services.timeText.day(entry.draft.day.start(in: services.calendar)))
                }
                Image(systemName: isChoosingDay ? "chevron.up" : "chevron.down")
                    .font(.system(size: 8, weight: .semibold))
            }
            .chip(isChosen: isChoosingDay)
        }
    }

    private var calendar: some View {
        DatePicker("Date", selection: date, displayedComponents: .date)
            .datePickerStyle(.graphical)
            .labelsHidden()
            .dates(in: services.calendar, locale)
            .frame(maxWidth: .infinity)
            .onChange(of: entry.draft.day) { isChoosingDay = false }
    }

    private var date: Binding<Date> {
        let calendar = services.calendar
        return Binding {
            entry.draft.day.start(in: calendar)
        } set: {
            entry.draft.day = CivilDay(of: $0, in: calendar)
        }
    }

    private var endMinute: Binding<Int> {
        let calendar = services.calendar
        return Binding {
            entry.draft.endMinute(in: calendar)
        } set: {
            entry.draft.setEndMinute($0, in: calendar)
        }
    }

    private func lengthButton(_ minutes: Int, title: Text) -> some View {
        let isChosen = entry.draft.minutes == minutes
        return Button {
            entry.draft.minutes = minutes
        } label: {
            title.chip(isChosen: isChosen)
        }
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private var saveButton: some View {
        Button(action: entry.save) {
            Text(entry.task == nil ? "Add" : "Save")
                .fontWeight(.semibold)
                .foregroundStyle(.look(.inkOver(.sakinaGreen)))
                .padding(.horizontal, 12)
                .frame(height: 22)
                .background(.look(.visible(.sakinaGreen)), in: Capsule())
                .contentShape(Capsule())
        }
        .disabled(!entry.draft.isValid)
        .opacity(entry.draft.isValid ? 1 : 0.4)
    }

    private var deleteButton: some View {
        Button(action: entry.delete) {
            Text(entry.isDeleteAsked ? "Click again to delete" : "Delete")
                .chip(isChosen: entry.isDeleteAsked)
        }
    }
}

private struct TimeChip: View {
    let title: LocalizedStringKey
    @Binding var minute: Int
    var isChosen = false
    let locale: Locale

    var body: some View {
        HStack(spacing: 4) {
            Text(title)
            DatePicker(title, selection: $minute.time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.stepperField)
                .labelsHidden()
                .dates(in: .civil, locale)
                .fixedSize()
        }
        .chip(isChosen: isChosen)
    }
}

extension View {
    func chip(isChosen: Bool) -> some View {
        lineLimit(1)
            .foregroundStyle(.look(isChosen ? .accent : .ink))
            .padding(.horizontal, 10)
            .frame(height: 22)
            .lookSurface(isChosen ? .selected : .control, in: Capsule())
            .contentShape(Capsule())
    }
}

private extension View {
    func dates(in calendar: Calendar, _ locale: Locale) -> some View {
        var calendar = calendar
        calendar.locale = locale
        return environment(\.locale, locale)
            .environment(\.calendar, calendar)
            .environment(\.timeZone, calendar.timeZone)
    }
}

private extension Calendar {
    static let civil: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()
}

private extension Int {
    var time: Date {
        get { Date(timeIntervalSinceReferenceDate: TimeInterval(self * 60)) }
        set {
            let time = Calendar.civil.dateComponents([.hour, .minute], from: newValue)
            self = (time.hour ?? 0) * 60 + (time.minute ?? 0)
        }
    }
}
