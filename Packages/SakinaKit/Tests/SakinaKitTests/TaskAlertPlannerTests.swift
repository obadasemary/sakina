import Foundation
import Testing
@testable import SakinaKit

struct TaskAlertPlannerTests {
    private let cairo: Calendar
    private let today = CivilDay(id: "2027-01-15")

    init() throws {
        cairo = try calendar(in: "Africa/Cairo")
    }

    @Test func announcesATaskAtItsStart() {
        let report = task("Report", at: 11 * 60)
        var planner = planner([report], at: time(10))
        #expect(planner.current == nil)
        #expect(planner.nextWake(after: time(10), in: cairo) == time(11))
        planner.update([report], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == report)
        #expect(planner.current?.start == time(11))
        #expect(planner.current?.end == time(12))
        planner.finishCurrent(at: time(11, 0, 30))
        #expect(planner.current == nil)
        planner.update([report], isOn: true, at: time(11, 1), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aTaskAddedAfterItsStartIsNotAnnounced() {
        var planner = planner([], at: time(10))
        planner.update([task("Report", at: 11 * 60)], isOn: true, at: time(11, 0, 30), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func movingATaskIntoThePastIsNotAnnounced() {
        var report = task("Report", at: 12 * 60)
        var planner = planner([report], at: time(10))
        report.startMinute = 10 * 60 + 30
        planner.update([report], isOn: true, at: time(11), in: cairo)
        #expect(planner.current == nil)
        planner.update([report], isOn: true, at: time(11, 1), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func movingAnAnnouncedTaskDropsItUntilItsNewStart() {
        var report = task("Report", at: 11 * 60)
        var planner = planner([report], at: time(10))
        planner.update([report], isOn: true, at: time(11), in: cairo)
        report.startMinute = 12 * 60
        planner.update([report], isOn: true, at: time(11, 0, 10), in: cairo)
        #expect(planner.current == nil)
        #expect(planner.nextWake(after: time(11, 0, 10), in: cairo) == time(12))
        planner.update([report], isOn: true, at: time(12), in: cairo)
        #expect(planner.current?.start == time(12))
        report.startMinute = 11 * 60 + 30
        planner.update([report], isOn: true, at: time(12, 0, 10), in: cairo)
        #expect(planner.current == nil)
    }

    @Test(arguments: [true, false])
    func aDoneOrDeletedTaskIsNotAnnounced(isDeleted: Bool) {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60), third = task("C", at: 11 * 60)
        let all = [first, second, third]
        func removing(_ removed: PlannedTask...) -> [PlannedTask] {
            all.compactMap { task in
                guard removed.contains(task) else { return task }
                var task = task
                task.isDone = true
                return isDeleted ? nil : task
            }
        }

        var before = planner(all, at: time(10))
        before.update(removing(first), isOn: true, at: time(10, 30), in: cairo)
        before.update(removing(first), isOn: true, at: time(11), in: cairo)
        #expect(before.current?.task == second)

        var queued = planner(all, at: time(10))
        queued.update(all, isOn: true, at: time(11), in: cairo)
        queued.update(removing(second), isOn: true, at: time(11, 0, 5), in: cairo)
        #expect(queued.current?.task == first)
        queued.finishCurrent(at: time(11, 0, 30))
        #expect(queued.current?.task == third)

        var current = planner(all, at: time(10))
        current.update(all, isOn: true, at: time(11), in: cairo)
        current.update(removing(first), isOn: true, at: time(11, 0, 5), in: cairo)
        #expect(current.current?.task == second)
    }

    @Test func undoingAMarkDoesNotAnnounceAgain() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        var done = [first, second]
        done[0].isDone = true
        done[1].isDone = true
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        planner.update(done, isOn: true, at: time(11, 0, 5), in: cairo)
        planner.update([first, second], isOn: true, at: time(11, 0, 10), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aMarkUndoneBeforeTheStartStillAnnounces() {
        let report = task("Report", at: 11 * 60)
        var done = report
        done.isDone = true
        var planner = planner([done], at: time(10))
        planner.update([report], isOn: true, at: time(10, 30), in: cairo)
        planner.update([report], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == report)
    }

    @Test(arguments: [true, false])
    func aTaskThatIsDoneWhenItsStartPassesStaysQuiet(isCheckedAtItsStart: Bool) {
        let report = task("Report", at: 11 * 60)
        var done = report
        done.isDone = true
        var planner = planner([report], at: time(10))
        planner.update([done], isOn: true, at: time(10, 50), in: cairo)
        if isCheckedAtItsStart {
            planner.update([done], isOn: true, at: time(11), in: cairo)
        }
        planner.update([report], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aNewNameOrLengthUpdatesTheAlert() {
        var first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        first.name = "Z"
        first.minutes = 90
        second.name = "Call"
        second.minutes = 30
        planner.update([first, second], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current?.task == first)
        #expect(planner.current?.end == time(12, 30))
        first.minutes = 5
        planner.update([first, second], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current?.task == second)
        #expect(planner.current?.end == time(11, 30))
        first.minutes = 60
        planner.finishCurrent(at: time(11, 6))
        planner.update([first, second], isOn: true, at: time(11, 6), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func afterSleepOnlyARunningTaskIsAnnounced() {
        let over = task("Over", at: 10 * 60 + 30), running = task("Running", at: 11 * 60, for: 90)
        var planner = planner([over, running], at: time(10))
        planner.update([over, running], isOn: true, at: time(12), in: cairo)
        #expect(planner.current?.task == running)
        #expect(planner.current?.start == time(11))
        planner.finishCurrent(at: time(12, 0, 30))
        #expect(planner.current == nil)
    }

    @Test func sleepingPastMidnightKeepsBothDays() {
        let late = task("Late", at: 23 * 60 + 30, for: 600)
        let morning = task("Morning", on: today.adding(1), at: 9 * 60)
        var planner = planner([late], at: time(23))
        planner.update([late, morning], isOn: true, at: time(24 + 9, 10), in: cairo)
        #expect(planner.current?.task == late)
        planner.finishCurrent(at: time(24 + 9, 11))
        #expect(planner.current?.task == morning)
        #expect(planner.current?.start == time(24 + 9))
        planner.finishCurrent(at: time(24 + 9, 12))
        planner.update(
            [late, morning, task("Added", on: today.adding(1), at: 9 * 60)],
            isOn: true, at: time(24 + 9, 12), in: cairo
        )
        #expect(planner.current == nil)
    }

    @Test func aTaskAtMidnightIsAnnounced() {
        let first = task("First", on: today.adding(1), at: 0)
        var planner = planner([], at: time(23))
        let midnight = planner.nextWake(after: time(23), in: cairo)
        #expect(midnight == time(24))
        planner.update([first], isOn: true, at: midnight, in: cairo)
        #expect(planner.current?.task == first)
    }

    @Test func tasksThatStartTogetherComeOneByOne() {
        let tasks = [task("B", at: 11 * 60), task("C", at: 10 * 60 + 59), task("A", at: 11 * 60)]
        var planner = planner(tasks, at: time(10))
        planner.update(tasks, isOn: true, at: time(11), in: cairo)
        var names: [String] = []
        while let alert = planner.current, names.count < 4 {
            names.append(alert.task.name)
            planner.finishCurrent(at: time(11, names.count))
        }
        #expect(names == ["C", "A", "B"])
    }

    @Test func aQueuedTaskThatEndsIsDropped() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60, for: 5)
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == first)
        planner.finishCurrent(at: time(11, 5))
        #expect(planner.current == nil)
    }

    @Test func aQueuedTaskThatEndsBeforeAnUpdateIsDropped() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60, for: 5)
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        planner.update([first, second], isOn: true, at: time(11, 6), in: cairo)
        #expect(planner.current?.task == first)
        planner.finishCurrent(at: time(11, 7))
        #expect(planner.current == nil)
    }

    @Test func aNewTimeZoneCanStartATask() throws {
        let baghdad = try calendar(in: "Asia/Baghdad")
        let report = task("Report", at: 11 * 60)
        var planner = planner([report], at: time(10, 20))
        planner.update([report], isOn: true, at: time(10, 20), in: baghdad)
        #expect(planner.current?.task == report)
        #expect(planner.current?.start == time(10))
        planner.finishCurrent(at: time(10, 21))
        planner.update([report], isOn: true, at: time(10, 22), in: cairo)
        #expect(planner.nextWake(after: time(10, 22), in: cairo) == time(24))
        planner.update([report], isOn: true, at: time(11), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aTaskSeenAsOverInAnotherTimeZoneIsStillAnnounced() throws {
        let dubai = try calendar(in: "Asia/Dubai")
        let report = task("Report", at: 11 * 60, for: 30)
        var planner = planner([report], at: time(10, 50))
        planner.update([report], isOn: true, at: time(10, 51), in: dubai)
        #expect(planner.current == nil)
        planner.update([report], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current?.task == report)
        #expect(planner.current?.start == time(11))
    }

    @Test func aClockTwoDaysAheadForAMomentLosesNoTask() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        var early = planner([first], at: time(10, 50))
        early.update([], isOn: true, at: time(48 + 10, 51), in: cairo)
        #expect(early.current == nil)
        early.update([first], isOn: true, at: time(11, 5), in: cairo)
        #expect(early.current?.task == first)

        var queued = planner([first, second], at: time(10))
        queued.update([first, second], isOn: true, at: time(11), in: cairo)
        queued.update([], isOn: true, at: time(48 + 11), in: cairo)
        queued.update([first, second], isOn: true, at: time(11, 5), in: cairo)
        #expect(queued.current?.task == second)
        queued.finishCurrent(at: time(11, 6))
        #expect(queued.current == nil)
    }

    @Test func aTaskChangedWhileTheClockWasWrongFollowsTheChange() {
        let deleted = task("Deleted", at: 11 * 60)
        var moved = task("Moved", at: 11 * 60)
        var planner = planner([deleted, moved], at: time(10, 30))
        planner.update([], isOn: true, at: time(48 + 10, 31), in: cairo)
        moved.startMinute = 10 * 60 + 45
        planner.update([moved], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current == nil)
        planner.finishCurrent(at: time(11, 6))
        #expect(planner.current == nil)
        #expect(planner.nextWake(after: time(11, 6), in: cairo) == time(24))
    }

    @Test func startsFarInThePastAreForgotten() {
        let report = task("Report", at: 11 * 60)
        var planner = planner([report], at: time(10, 50))
        planner.update([], isOn: true, at: time(60 * 24), in: cairo)
        planner.update([report], isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func anAlertWhoseStartIsAheadAgainWaitsForIt() throws {
        let rome = try calendar(in: "Europe/Rome")
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == first)
        planner.update([first, second], isOn: true, at: time(11, 5), in: rome)
        #expect(planner.current == nil)
        #expect(planner.nextWake(after: time(11, 5), in: rome) == time(12))
        planner.update([first, second], isOn: true, at: time(12), in: rome)
        #expect(planner.current?.task == first)
        #expect(planner.current?.start == time(12))
        planner.finishCurrent(at: time(12, 1))
        #expect(planner.current?.task == second)
        planner.finishCurrent(at: time(12, 2))
        planner.update([first, second], isOn: true, at: time(12, 3), in: rome)
        #expect(planner.current == nil)
    }

    @Test func aClockThatGoesBackAndForthKeepsTheAlert() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        let tasks = [first, second]
        var planner = planner(tasks, at: time(10))
        for _ in 0..<2 {
            planner.update(tasks, isOn: true, at: time(11), in: cairo)
            #expect(planner.current?.task == first)
            planner.update(tasks, isOn: true, at: time(10, 30), in: cairo)
            #expect(planner.current == nil)
        }
        planner.update(tasks, isOn: true, at: time(11, 5), in: cairo)
        #expect(planner.current?.task == first)
        #expect(planner.current?.start == time(11))
    }

    @Test func movingTheClockBackDoesNotAnnounceAFinishedAlertAgain() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60)
        var planner = planner([first, second], at: time(10))
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        planner.finishCurrent(at: time(11, 0, 30))
        #expect(planner.current?.task == second)
        planner.update([first, second], isOn: true, at: time(10, 30), in: cairo)
        #expect(planner.current == nil)
        planner.update([first, second], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == second)
        planner.finishCurrent(at: time(11, 1))
        #expect(planner.current == nil)
    }

    @Test func anAlertMarkedDoneWhileItsStartIsAheadAgainCanStillCome() {
        let report = task("Report", at: 11 * 60)
        var done = report
        done.isDone = true
        var planner = planner([report], at: time(10))
        planner.update([report], isOn: true, at: time(11), in: cairo)
        planner.update([done], isOn: true, at: time(10, 30), in: cairo)
        #expect(planner.current == nil)
        planner.update([report], isOn: true, at: time(10, 40), in: cairo)
        planner.update([report], isOn: true, at: time(11), in: cairo)
        #expect(planner.current?.task == report)
    }

    @Test func movingTheClockBackADayDoesNotAnnounceAgain() {
        let first = task("First", on: today.adding(1), at: 0)
        var planner = planner([], at: time(23))
        planner.update([first], isOn: true, at: time(24), in: cairo)
        #expect(planner.current?.task == first)
        planner.update([], isOn: true, at: time(23, 50), in: cairo)
        #expect(planner.current == nil)
        planner.update([first], isOn: true, at: time(24), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aTaskMovedAwayAndBackAfterItsStartIsQuiet() {
        let report = task("Report", at: 11 * 60)
        var tomorrow = report
        tomorrow.day = today.adding(1)
        var planner = planner([report], at: time(10))
        planner.noteEdit(of: report.id, to: tomorrow)
        planner.update([], isOn: true, at: time(10, 30), in: cairo)
        planner.noteEdit(of: report.id, to: report)
        planner.update([report], isOn: true, at: time(11, 10), in: cairo)
        #expect(planner.current == nil)
        #expect(planner.nextWake(after: time(11, 10), in: cairo) == time(24))
    }

    @Test func aMovedTaskIsAnnouncedAtItsNewStart() {
        let report = task("Report", at: 11 * 60)
        var later = report, tomorrow = report
        later.startMinute = 12 * 60
        tomorrow.day = today.adding(1)

        var today = planner([report], at: time(10))
        today.noteEdit(of: report.id, to: later)
        today.update([later], isOn: true, at: time(10, 30), in: cairo)
        today.update([later], isOn: true, at: time(12), in: cairo)
        #expect(today.current?.task == later)

        var next = planner([report], at: time(10))
        next.noteEdit(of: report.id, to: tomorrow)
        next.update([], isOn: true, at: time(10, 30), in: cairo)
        next.update([tomorrow], isOn: true, at: time(24), in: cairo)
        next.update([tomorrow], isOn: true, at: time(24 + 11), in: cairo)
        #expect(next.current?.task == tomorrow)

        var back = planner([report], at: time(10))
        back.noteEdit(of: report.id, to: tomorrow)
        back.update([], isOn: true, at: time(10, 30), in: cairo)
        back.noteEdit(of: report.id, to: report)
        back.update([report], isOn: true, at: time(10, 40), in: cairo)
        back.update([report], isOn: true, at: time(11), in: cairo)
        #expect(back.current?.task == report)
    }

    @Test func aDeletedTaskIsForgotten() {
        let report = task("Report", at: 11 * 60)
        var planner = planner([report], at: time(10))
        planner.noteEdit(of: report.id, to: nil)
        planner.update([report], isOn: true, at: time(11, 10), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func anEditThatKeepsTheStartKeepsTheAlert() {
        var report = task("Report", at: 11 * 60)
        let other = task("Other", at: 11 * 60)
        var planner = planner([report, other], at: time(10))
        report.name = "Review"
        report.minutes = 90
        planner.noteEdit(of: report.id, to: report)
        planner.update([report, other], isOn: true, at: time(11, 10), in: cairo)
        #expect(planner.current?.task == other)
        planner.finishCurrent(at: time(11, 11))
        #expect(planner.current?.task == report)
    }

    @Test func launchingDuringATaskIsQuiet() {
        let report = task("Report", at: 11 * 60, for: 90)
        var planner = planner([report], at: time(11, 10))
        #expect(planner.current == nil)
        planner.update([report], isOn: true, at: time(11, 11), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func turningAlertsOffClearsThem() {
        let tasks = [
            task("A", at: 11 * 60), task("B", at: 11 * 60), task("C", at: 11 * 60 + 5), task("D", at: 12 * 60),
        ]
        var planner = planner(tasks, at: time(10))
        planner.update(tasks, isOn: true, at: time(11), in: cairo)
        planner.update(tasks, isOn: false, at: time(11, 1), in: cairo)
        #expect(planner.current == nil)
        planner.finishCurrent(at: time(11, 2))
        #expect(planner.current == nil)
        planner.update(tasks, isOn: true, at: time(11, 10), in: cairo)
        #expect(planner.current == nil)
        planner.update(tasks, isOn: true, at: time(12), in: cairo)
        #expect(planner.current?.task.name == "D")
    }

    @Test func alertsTurnedOnTheNextDayStayQuietAboutWhatStarted() {
        let morning = task("Morning", on: today.adding(1), at: 9 * 60)
        var planner = planner([], at: time(20))
        planner.update([], isOn: false, at: time(21), in: cairo)
        planner.update([morning], isOn: true, at: time(24 + 9, 10), in: cairo)
        #expect(planner.current == nil)
    }

    @Test func aStartThatPassedSinceTheLastUpdateIsDueNow() {
        let first = task("A", at: 11 * 60), second = task("B", at: 11 * 60), third = task("C", at: 12 * 60)
        let tasks = [first, second, third]
        var planner = planner(tasks, at: time(10, 59, 59))
        #expect(planner.nextWake(after: time(11, 0, 1), in: cairo) == time(11, 0, 1))
        #expect(planner.nextWake(after: time(13), in: cairo) == time(24))
        planner.update(tasks, isOn: true, at: time(11, 0, 1), in: cairo)
        #expect(planner.current?.task == first)
        #expect(planner.nextWake(after: time(11, 0, 1), in: cairo) == time(12))
    }

    @Test func withNothingLeftTodayOnlyMidnightRemains() {
        var done = task("Done", at: 13 * 60)
        done.isDone = true
        let past = task("Past", at: 9 * 60), ahead = task("Ahead", at: 13 * 60)
        let tomorrow = task("Tomorrow", on: today.adding(1), at: 9 * 60)
        for tasks in [[], [past, done], [tomorrow]] {
            #expect(planner(tasks, at: time(12)).nextWake(after: time(12), in: cairo) == time(24))
        }
        var planner = planner([ahead], at: time(12))
        #expect(planner.nextWake(after: time(12), in: cairo) == time(13))
        planner.update([ahead], isOn: false, at: time(12), in: cairo)
        #expect(planner.nextWake(after: time(12), in: cairo) == time(24))
        #expect(TaskAlertPlanner().nextWake(after: time(24), in: cairo) == time(48))
    }

    @Test func aSoundPlaysOnceForAnAlert() {
        var rule = AlertSoundRule<String>()
        let calls = [
            ("A", true, false), ("A", true, false),
            ("B", false, false), ("B", true, false),
            ("C", true, true), ("C", true, false),
            ("D", true, false), ("A", true, false),
        ]
        let played = calls.map { rule.shouldPlay(for: $0.0, isOn: $0.1, isAdhanSounding: $0.2) }
        #expect(played == [true, false, false, false, false, false, true, false])
    }

    @Test func onlyMovingATaskMakesANewAlert() throws {
        let report = task("Report", at: 11 * 60)
        let alert = TaskAlert(report, in: cairo)
        var renamed = report
        renamed.name = "Review"
        renamed.minutes = 30
        let elsewhere = try TaskAlert(renamed, in: calendar(in: "Asia/Dubai"))
        #expect(elsewhere.start != alert.start)
        #expect(elsewhere.id == alert.id)
        var later = report, nextDay = report
        later.startMinute += 1
        nextDay.day = today.adding(1)
        #expect(TaskAlert(later, in: cairo).id != alert.id)
        #expect(TaskAlert(nextDay, in: cairo).id != alert.id)

        var rule = AlertSoundRule<TaskAlert.ID>()
        let played = [alert, elsewhere, TaskAlert(later, in: cairo)].map {
            rule.shouldPlay(for: $0.id, isOn: true, isAdhanSounding: false)
        }
        #expect(played == [true, false, true])
    }

    private func planner(_ tasks: [PlannedTask], at now: Date) -> TaskAlertPlanner {
        var planner = TaskAlertPlanner()
        planner.update(tasks, isOn: true, at: now, in: cairo)
        return planner
    }

    private func time(_ hour: Int, _ minute: Int = 0, _ second: Int = 0) -> Date {
        today.start(in: cairo).addingTimeInterval(TimeInterval((hour * 60 + minute) * 60 + second))
    }

    private func task(
        _ name: String, on day: CivilDay = CivilDay(id: "2027-01-15"), at startMinute: Int, for minutes: Int = 60
    ) -> PlannedTask {
        PlannedTask(id: UUID(), name: name, day: day, startMinute: startMinute, minutes: minutes, isDone: false)
    }
}
