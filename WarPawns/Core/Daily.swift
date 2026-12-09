import Foundation

/// One rival build, one level and one arena per calendar day, the same on every device.
struct DailyChallenge: Equatable, Identifiable {
    let day: Int
    let rival: PawnBuild
    let difficulty: Difficulty
    let arena: Arena

    var id: Int { day }

    /// Days since 1 January 1970 for the local calendar date, so the challenge turns over at local midnight.
    static func day(for date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let midnight = utc.date(from: parts) else { return 0 }
        return Int((midnight.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    static func today(_ date: Date = Date(), calendar: Calendar = .current) -> DailyChallenge {
        forDay(day(for: date, calendar: calendar))
    }

    /// Built from the day alone: a mixed build, never a plain preset, and a champion every third day.
    static func forDay(_ day: Int) -> DailyChallenge {
        var rng = SeededRandom(seed: UInt64(bitPattern: Int64(day)) &* 0x9E37_79B9_7F4A_7C15 &+ 0xDA11)
        func pick<T>(_ items: [T]) -> T { items[Int(rng.next() % UInt64(items.count))] }
        let core = pick(Beast.allCases)
        var build = PawnBuild(ring: pick(EnergyRing.allCases), core: core, disc: pick(ForgeDisc.allCases), tip: pick(Tip.allCases))
        if build == PawnBuild.preset(core) {
            let tips = Tip.allCases
            build.tip = tips[(tips.firstIndex(of: build.tip)! + 1) % tips.count]
        }
        let difficulty: Difficulty = day % 3 == 0 ? .champion : .rival
        return DailyChallenge(day: day, rival: build, difficulty: difficulty, arena: pick(Arena.battleArenas))
    }
}
