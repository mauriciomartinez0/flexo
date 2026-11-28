import Foundation
import Testing
@testable import FlexoKit

@Suite struct LibraryTests {
    let library = try! StretchLibrary.bundled()

    @Test func loadsAllStretches() {
        #expect(library.stretches.count == 123)
        #expect(library.stretches.allSatisfy { !$0.instructions.isEmpty && $0.images.count == 2 })
        #expect(library.stretches.allSatisfy { $0.nameEs != nil })
    }

    @Test func everyStretchHasABodyArea() {
        #expect(library.stretches.filter { $0.primaryArea == nil }.isEmpty)
    }

    @Test func filters() {
        #expect(library.filter(search: "nino").contains { $0.id == "Childs_Pose" })
        #expect(library.filter(areas: [.neck]).allSatisfy { $0.areas.contains(.neck) })
        #expect(library.filter(includeSelfMassage: false).allSatisfy { !$0.isSelfMassage })
        #expect(library.filter(levels: [.expert]).count == 12)
    }

    @Test func presetsUseOnlyKnownStretches() {
        let ids = RoutineCatalog.templates.flatMap(\.stretches)
        #expect(ids.filter { library[$0] == nil } == [])
        #expect(RoutineCatalog.presets(in: library).allSatisfy { $0.steps.count >= 6 })
    }

    @Test func recommendsForAreas() {
        let presets = RoutineCatalog.presets(in: library)
        let rec = RoutineCatalog.recommended(from: presets, areas: [.lowerBack], level: .beginner, library: library)
        #expect(rec.first?.id == "espalda-baja")
        #expect(rec.allSatisfy { $0.level == .beginner })
        let neck = RoutineCatalog.recommended(from: presets, areas: [.neck], level: .beginner, library: library)
        #expect(neck.first?.id == "hombros-cuello")
        let none = RoutineCatalog.recommended(from: presets, areas: [], level: .expert, library: library)
        #expect(none.allSatisfy { $0.category == .daily })
    }

    @Test func presetsAreDoableAlone() {
        let presets = RoutineCatalog.presets(in: library)
        let partner = presets.flatMap(\.steps).compactMap { library[$0.stretchID] }.filter(\.needsPartner)
        #expect(partner.map(\.id) == [])
    }

    @Test func oneSidedStretchesSwitchSides() {
        for id in ["Side_Neck_Stretch", "Shoulder_Stretch", "Standing_Gastrocnemius_Calf_Stretch",
                   "Standing_Hamstring_and_Calf_Stretch", "Kneeling_Hip_Flexor", "Triceps_Stretch"] {
            #expect(library[id]?.isUnilateral == true, "\(id)")
        }
        for id in ["Childs_Pose", "Cat_Stretch", "Windmills", "Hug_Knees_To_Chest"] {
            #expect(library[id]?.isUnilateral == false, "\(id)")
        }
    }
}

@Suite struct SessionTests {
    let library = StretchLibrary(stretches: [
        Stretch(id: "a", name: "A", level: .beginner, primaryMuscles: ["neck"], instructions: ["Hold."]),
        Stretch(id: "b", name: "B", level: .beginner, primaryMuscles: ["calves"], instructions: ["Then switch to the other leg."]),
    ])
    var routine: Routine { Routine(title: "T", steps: [.init(stretchID: "a", seconds: 10), .init(stretchID: "b", seconds: 10)]) }

    @Test func planSplitsUnilateralStretches() {
        let plan = SessionPlan(routine: routine, library: library, settings: .init(prepareSeconds: 5, switchSideSeconds: 3))
        #expect(plan.segments.map(\.kind) == [.prepare, .hold, .prepare, .hold, .switchSide, .hold])
        #expect(plan.segments.compactMap(\.side) == [.left, .left, .right, .right])
        #expect(plan.totalSeconds == 5 + 10 + 5 + 10 + 3 + 10)
        #expect(plan.holdSeconds == 30)
    }

    @Test func holdMultiplierScales() {
        let plan = SessionPlan(routine: routine, library: library, settings: .init(prepareSeconds: 0, switchSideSeconds: 0, holdMultiplier: 2))
        #expect(plan.totalSeconds == 60)
    }

    @Test func engineRunsToTheEnd() {
        var engine = SessionEngine(plan: SessionPlan(routine: routine, library: library))
        var events: [SessionEngine.Event] = []
        for _ in 0..<engine.plan.totalSeconds { events += engine.tick() }
        #expect(engine.isFinished)
        #expect(events.last == .finished)
        #expect(events.filter { if case .segmentStarted = $0 { true } else { false } }.count == engine.plan.segments.count - 1)
        #expect(events.contains(.countdown(3)))
        #expect(engine.overallProgress == 1)
    }

    @Test func shortSegmentStartsCountdown() {
        var engine = SessionEngine(plan: SessionPlan(routine: routine, library: library,
                                                     settings: .init(prepareSeconds: 5, switchSideSeconds: 3)))
        var events: [SessionEngine.Event] = []
        for _ in 0..<engine.plan.totalSeconds { events += engine.tick() }
        // El cambio de lado (3 s) también suena 3-2-1.
        let switchIndex = engine.plan.segments.firstIndex { $0.kind == .switchSide }!
        let i = events.firstIndex(of: .segmentStarted(switchIndex))!
        #expect(events[i + 1] == .countdown(3))
    }

    @Test func settingsFromOlderVersionKeepTheirValues() throws {
        let old = #"{"prepareSeconds": 8}"#.data(using: .utf8)!
        let s = try JSONDecoder().decode(SessionSettings.self, from: old)
        #expect(s.prepareSeconds == 8)
        #expect(s.switchSideSeconds == SessionSettings().switchSideSeconds)
    }

    @Test func pauseStopsTime() {
        var engine = SessionEngine(plan: SessionPlan(routine: routine, library: library))
        engine.setPaused(true)
        engine.tick()
        #expect(engine.elapsed == 0)
    }

    @Test func skipJumpsWholeStretchAndBackRestarts() {
        var engine = SessionEngine(plan: SessionPlan(routine: routine, library: library))
        engine.skip()
        #expect(engine.current?.stretchID == "b")
        #expect(engine.current?.kind == .prepare)
        engine.tick()
        engine.back()
        #expect(engine.current?.stretchID == "b")
        #expect(engine.remaining == engine.current?.seconds)
        engine.back()
        #expect(engine.current?.stretchID == "a")
        engine.skip(); engine.skip()
        #expect(engine.isFinished)
    }
}

@Suite struct ProgressTests {
    var calendar: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    let today = ISO8601DateFormatter().date(from: "2026-11-27T12:00:00Z")!

    func record(daysAgo: Int, seconds: Int = 300) -> SessionRecord {
        SessionRecord(date: calendar.date(byAdding: .day, value: -daysAgo, to: today)!, routineID: "x", routineTitle: "X",
                      seconds: seconds, areas: [.hips])
    }

    @Test func streaks() {
        let stats = ProgressStats(records: [record(daysAgo: 1), record(daysAgo: 2), record(daysAgo: 3), record(daysAgo: 6),
                                            record(daysAgo: 7)], calendar: calendar)
        #expect(stats.currentStreak(today: today) == 3)
        #expect(stats.longestStreak() == 3)
        #expect(ProgressStats(records: [record(daysAgo: 2)], calendar: calendar).currentStreak(today: today) == 0)
    }

    @Test func flexometerAndMinutes() {
        let all = ProgressStats(records: (0..<21).map { record(daysAgo: $0) }, calendar: calendar)
        #expect(all.flexometer(today: today) == 100)
        #expect(ProgressStats(records: [], calendar: calendar).flexometer(today: today) == 0)
        #expect(all.minutes(inLast: 7, today: today) == 35)
        #expect(all.topAreas() == [.hips])
        #expect(all.activity(weeks: 2, today: today).count == 14)
    }

    @Test func streakSurvivesDaylightSavingAtMidnight() {
        // En Chile el horario de verano empezó el 2026-09-06 a las 00:00: ese día no tiene medianoche.
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Santiago")!
        let noon = { (day: Int) in cal.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 12))! }
        let records = (4...8).map { SessionRecord(date: noon($0), routineID: "x", routineTitle: "X", seconds: 60) }
        let stats = ProgressStats(records: records, calendar: cal)
        #expect(stats.currentStreak(today: noon(8)) == 5)
        #expect(stats.longestStreak() == 5)
        #expect(stats.activity(weeks: 1, today: noon(8)).filter { $0.seconds > 0 }.count == 5)
    }

    @Test func flexometerDoesNotPunishToday() {
        let stats = ProgressStats(records: (1...21).map { record(daysAgo: $0) }, calendar: calendar)
        #expect(stats.flexometer(today: today) == 100)
    }

    @Test func unreadableFileIsSetAsideNotOverwritten() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = JSONStore<[SessionRecord]>(filename: "h.json", directory: dir)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("no es json".utf8).write(to: store.url)
        guard case .unreadable(let backup?, _) = store.load() else { Issue.record("debía ser ilegible"); return }
        #expect(FileManager.default.fileExists(atPath: backup.path))
        #expect(!FileManager.default.fileExists(atPath: store.url.path))
        if case .missing = JSONStore<[SessionRecord]>(filename: "nada.json", directory: dir).load() {} else { Issue.record("debía faltar") }
    }

    @Test func storeRoundTrips() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let store = JSONStore<[SessionRecord]>(filename: "h.json", directory: dir)
        let r = [record(daysAgo: 0)]
        try store.save(r)
        #expect(store.value == r)
    }
}
