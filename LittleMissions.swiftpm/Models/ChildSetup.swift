import Foundation

/// How old the child is, roughly. It picks which starter jobs are ticked.
enum AgeBand: String, CaseIterable, Identifiable, Codable {
    case little, middle, big, teen
    var id: String { rawValue }

    /// Teens start from the big kids' picks; teen mode then makes the board grown-up.
    var catalogAge: AgeBand { self == .teen ? .big : self }

    var label: String {
        switch self {
        case .little: return "3 to 5"
        case .middle: return "6 to 8"
        case .big: return "9 to 12"
        case .teen: return "13+"
        }
    }

    var emoji: String {
        switch self {
        case .little: return "🧸"
        case .middle: return "🎒"
        case .big: return "🛹"
        case .teen: return "🎧"
        }
    }
}

/// A job parents can pick in the guided setup.
struct SetupJob: Identifiable, Hashable {
    let title: String
    let icon: String
    let part: DayPart
    var schoolDaysOnly = false
    var timerMinutes: Int? = nil
    /// Ticked to start with for these ages.
    var suggested: Set<AgeBand> = [.little, .middle, .big]
    var id: String { "\(part.rawValue)-\(title.lowercased())" }
}

/// A reward parents can pick in the guided setup.
struct SetupReward: Identifiable, Hashable {
    let title: String
    let icon: String
    let cost: Int
    var suggested: Set<AgeBand> = [.little, .middle, .big]
    var id: String { title.lowercased() }
}

enum SetupCatalog {
    static let jobs: [SetupJob] = [
        // Morning
        SetupJob(title: "Get dressed", icon: "👕", part: .morning, timerMinutes: 5),
        SetupJob(title: "Eat breakfast", icon: "🥣", part: .morning),
        SetupJob(title: "Brush teeth", icon: "🪥", part: .morning),
        SetupJob(title: "Brush hair", icon: "🪮", part: .morning, suggested: [.little, .middle]),
        SetupJob(title: "Make bed", icon: "🛏️", part: .morning, suggested: [.middle, .big]),
        SetupJob(title: "Pack bag", icon: "🎒", part: .morning, schoolDaysOnly: true, suggested: [.middle, .big]),
        SetupJob(title: "Sunscreen and hat", icon: "🧴", part: .morning, schoolDaysOnly: true),
        SetupJob(title: "Shoes on", icon: "👟", part: .morning),
        SetupJob(title: "Feed the pet", icon: "🐶", part: .morning, suggested: []),
        SetupJob(title: "Take medicine", icon: "💊", part: .morning, suggested: []),
        // After school
        SetupJob(title: "Unpack bag", icon: "🎒", part: .afterSchool, schoolDaysOnly: true),
        SetupJob(title: "Lunch box to the sink", icon: "🥪", part: .afterSchool, schoolDaysOnly: true, suggested: [.middle, .big]),
        SetupJob(title: "Have a snack", icon: "🍎", part: .afterSchool),
        SetupJob(title: "Homework", icon: "✏️", part: .afterSchool, schoolDaysOnly: true, suggested: [.middle, .big]),
        SetupJob(title: "Reading", icon: "📖", part: .afterSchool, timerMinutes: 15, suggested: [.middle, .big]),
        SetupJob(title: "Practise an instrument", icon: "🎹", part: .afterSchool, timerMinutes: 15, suggested: []),
        SetupJob(title: "Outside play", icon: "⚽️", part: .afterSchool, suggested: [.little, .middle]),
        SetupJob(title: "Help set the table", icon: "🍽️", part: .afterSchool, suggested: [.middle, .big]),
        SetupJob(title: "Tidy toys", icon: "🧸", part: .afterSchool, suggested: [.little]),
        SetupJob(title: "Rest or play", icon: "🧩", part: .afterSchool, suggested: [.little, .middle]),
        // Bedtime
        SetupJob(title: "Bath or shower", icon: "🚿", part: .bedtime),
        SetupJob(title: "Pyjamas on", icon: "🩳", part: .bedtime),
        SetupJob(title: "Brush teeth", icon: "🪥", part: .bedtime),
        SetupJob(title: "Clothes for tomorrow", icon: "🧦", part: .bedtime, suggested: [.middle, .big]),
        SetupJob(title: "Dirty clothes in the basket", icon: "🧺", part: .bedtime, suggested: [.little, .middle]),
        SetupJob(title: "Read a book", icon: "📚", part: .bedtime),
        SetupJob(title: "Screens off", icon: "📵", part: .bedtime, suggested: [.big]),
        SetupJob(title: "Toilet", icon: "🚽", part: .bedtime, suggested: [.little])
    ]

    static let rewards: [SetupReward] = [
        SetupReward(title: "Pick the movie", icon: "🎬", cost: 10),
        SetupReward(title: "Extra screen time", icon: "🎮", cost: 15, suggested: [.middle, .big]),
        SetupReward(title: "Stay up 15 minutes later", icon: "🌙", cost: 15, suggested: [.middle, .big]),
        SetupReward(title: "Pick what's for dinner", icon: "🍕", cost: 20),
        SetupReward(title: "Sticker", icon: "⭐️", cost: 5, suggested: [.little]),
        SetupReward(title: "Extra story", icon: "📖", cost: 8, suggested: [.little]),
        SetupReward(title: "Trip to the park", icon: "🛝", cost: 25, suggested: [.little, .middle]),
        SetupReward(title: "Kick the footy with Dad", icon: "🏉", cost: 12, suggested: []),
        SetupReward(title: "Baking together", icon: "🧁", cost: 25, suggested: []),
        SetupReward(title: "Friend over to play", icon: "🧑‍🤝‍🧑", cost: 40, suggested: [.middle, .big]),
        SetupReward(title: "Small toy or book", icon: "🎁", cost: 50, suggested: [])
    ]
}

/// Everything the guided setup collects, applied in one go at the end.
struct ChildSetupPlan {
    var name: String = ""
    var icon: String = "🙂"
    var age: AgeBand = .middle
    var sport: Sport = .league
    var colors: ColorTheme = .teamMaroon
    /// Jobs on the school board, by catalogue id or a kept tile's id.
    var jobs: [DayPart: [SetupPick]] = [:]
    var rewards: [SetupRewardPick] = []
    var autoWeekends = true
    var rewardApproval = false
    var centsPerStar = 0
    /// True when the board was only the starter board: the setup replaces it rather than editing it.
    var replacesBoard = false

    struct SetupPick: Identifiable, Hashable {
        var id: String
        var title: String
        var icon: String
        var on: Bool
        var schoolDaysOnly = false
        var timerMinutes: Int? = nil
        /// Set when the job is already on the board.
        var tileID: UUID? = nil
    }

    struct SetupRewardPick: Identifiable, Hashable {
        var id: String
        var title: String
        var icon: String
        var cost: Int
        var on: Bool
        var rewardID: UUID? = nil
    }

    var jobCount: Int { jobs.values.flatMap { $0 }.filter(\.on).count }
    var rewardCount: Int { rewards.filter(\.on).count }
    /// Jobs and rewards already on the board that the parent has unticked (they'll be removed).
    var removedJobCount: Int { jobs.values.flatMap { $0 }.filter { $0.tileID != nil && !$0.on }.count }
    var removedRewardCount: Int { rewards.filter { $0.rewardID != nil && !$0.on }.count }

    /// A fresh plan for a new child, ticked for their age.
    static func fresh(age: AgeBand) -> ChildSetupPlan {
        var plan = ChildSetupPlan()
        plan.age = age
        plan.resetJobs(keeping: [])
        plan.resetRewards(keeping: [])
        plan.replacesBoard = true
        return plan
    }

    /// A plan that starts from what a child already has, so nothing is lost by accident.
    static func from(_ data: AppData, icon: String) -> ChildSetupPlan {
        // A board nobody has set up yet starts from the catalogue for their age, not the sample jobs.
        var plan = data.isStarterBoard ? ChildSetupPlan.fresh(age: .middle) : ChildSetupPlan()
        plan.name = (data.settings.trimmedName.isEmpty || data.settings.childName == "Alex") && data.isStarterBoard ? "" : data.settings.childName
        plan.icon = icon
        plan.sport = data.settings.sport
        plan.colors = data.settings.colorTheme
        plan.autoWeekends = data.settings.autoBoards
        plan.rewardApproval = data.settings.rewardApproval
        plan.centsPerStar = data.settings.extras.pocketMoney ? data.settings.centsPerStar : 0
        if !plan.replacesBoard {
            plan.resetJobs(keeping: data.tiles.filter { $0.board == .school })
            plan.resetRewards(keeping: data.rewards)
        }
        return plan
    }

    /// Ticks the catalogue for the chosen age. Jobs already on the board stay ticked.
    mutating func resetJobs(keeping tiles: [RoutineTile]) {
        var result: [DayPart: [SetupPick]] = [:]
        for part in DayPart.allCases {
            var picks: [SetupPick] = []
            let existing = tiles.filter { $0.part == part }
            for tile in existing {
                picks.append(SetupPick(id: "tile-\(tile.id)", title: tile.title, icon: tile.icon, on: true,
                                       schoolDaysOnly: tile.schoolDaysOnly, timerMinutes: tile.timerMinutes, tileID: tile.id))
            }
            let haveTitles = Set(existing.map { $0.title.lowercased() })
            for job in SetupCatalog.jobs where job.part == part && !haveTitles.contains(job.title.lowercased()) {
                picks.append(SetupPick(id: job.id, title: job.title, icon: job.icon,
                                       on: existing.isEmpty && job.suggested.contains(age.catalogAge),
                                       schoolDaysOnly: job.schoolDaysOnly, timerMinutes: job.timerMinutes))
            }
            result[part] = picks
        }
        jobs = result
    }

    /// Changes which catalogue jobs are ticked when the age changes. Jobs already on the board stay.
    mutating func retickForAge() {
        for part in DayPart.allCases {
            guard var picks = jobs[part] else { continue }
            for index in picks.indices where picks[index].tileID == nil {
                let job = SetupCatalog.jobs.first { $0.id == picks[index].id }
                picks[index].on = job?.suggested.contains(age.catalogAge) ?? picks[index].on
            }
            jobs[part] = picks
        }
        for index in rewards.indices where rewards[index].rewardID == nil {
            let reward = SetupCatalog.rewards.first { $0.id == rewards[index].id }
            rewards[index].on = reward?.suggested.contains(age.catalogAge) ?? rewards[index].on
        }
    }

    mutating func resetRewards(keeping existing: [Reward]) {
        var picks = existing.map {
            SetupRewardPick(id: "reward-\($0.id)", title: $0.title, icon: $0.icon, cost: $0.cost, on: true, rewardID: $0.id)
        }
        let haveTitles = Set(existing.map { $0.title.lowercased() })
        for reward in SetupCatalog.rewards where !haveTitles.contains(reward.title.lowercased()) {
            picks.append(SetupRewardPick(id: reward.id, title: reward.title, icon: reward.icon, cost: reward.cost,
                                         on: existing.isEmpty && reward.suggested.contains(age.catalogAge)))
        }
        rewards = picks
    }

    mutating func addJob(_ title: String, icon: String, part: DayPart) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        jobs[part, default: []].append(SetupPick(id: "own-\(UUID().uuidString)", title: clean, icon: icon, on: true))
    }

    mutating func addReward(_ title: String, icon: String, cost: Int) {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        rewards.append(SetupRewardPick(id: "own-\(UUID().uuidString)", title: clean, icon: icon, cost: cost, on: true))
    }
}

extension MissionStore {
    /// Applies a finished guided setup to the child whose board is open.
    /// Only the school board changes; holiday and weekend boards stay as they are.
    func applySetup(_ plan: ChildSetupPlan) {
        change { d in
            let name = plan.name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !name.isEmpty { d.settings.childName = name }
            if d.settings.sport != plan.sport || d.settings.colorTheme != plan.colors {
                d.settings.themeSetAt = Date()
            }
            d.settings.sport = plan.sport
            d.settings.colorTheme = plan.colors
            d.settings.childIcon = plan.icon
            d.settings.autoBoards = plan.autoWeekends
            d.settings.rewardApproval = plan.rewardApproval
            if plan.centsPerStar > 0 {
                d.settings.extras.pocketMoney = true
                d.settings.centsPerStar = plan.centsPerStar
                if d.moneyStart == nil { d.moneyStart = Date() }
            } else {
                // Keep the rate, so switching it back on later starts where it was.
                d.settings.extras.pocketMoney = false
            }

            // Jobs: ticked ones in the order shown. A job is only removed if the parent unticked it,
            // so a job added on another device while the setup was open stays.
            let allPicks = DayPart.allCases.flatMap { plan.jobs[$0] ?? [] }
            let shownIDs = Set(allPicks.compactMap(\.tileID))
            let untickedIDs = Set(allPicks.filter { !$0.on }.compactMap(\.tileID))
            var school: [RoutineTile] = []
            for part in DayPart.allCases {
                for pick in plan.jobs[part] ?? [] where pick.on {
                    if let id = pick.tileID, let tile = d.tiles.first(where: { $0.id == id }) {
                        school.append(tile)
                    } else if pick.tileID == nil {
                        school.append(RoutineTile(title: pick.title, icon: pick.icon, part: part,
                                                  schoolDaysOnly: pick.schoolDaysOnly, board: .school,
                                                  timerMinutes: pick.timerMinutes))
                    }
                }
            }
            let oldSchool = d.tiles.filter { $0.board == .school }
            let removed = oldSchool.filter { plan.replacesBoard || untickedIDs.contains($0.id) }
            let addedElsewhere = plan.replacesBoard ? [] : oldSchool.filter { !shownIDs.contains($0.id) }
            for tile in removed { PhotoStore.delete(tile.photoID) }
            d.tiles = school + addedElsewhere + d.tiles.filter { $0.board != .school }

            // Rewards: the same rule.
            let shownRewards = Set(plan.rewards.compactMap(\.rewardID))
            let kept: [Reward] = plan.rewards.filter(\.on).compactMap { pick in
                guard let id = pick.rewardID else { return Reward(title: pick.title, icon: pick.icon, cost: pick.cost) }
                guard var reward = d.rewards.first(where: { $0.id == id }) else { return nil }
                reward.cost = pick.cost
                return reward
            }
            let rewardsAddedElsewhere = plan.replacesBoard ? [] : d.rewards.filter { !shownRewards.contains($0.id) }
            d.rewards = kept + rewardsAddedElsewhere
        }
        setProfileIcon(plan.icon, for: profileID)
        syncProfileName()
        if plan.age == .teen && !data.settings.teenMode { setTeenMode(true) }
        UserDefaults.standard.set(true, forKey: "setup.done.\(profileID)")
    }

    /// True once the guided setup has been finished or put aside for a child, on this device.
    func isSetupDone(for childID: String) -> Bool {
        UserDefaults.standard.bool(forKey: "setup.done.\(childID)")
    }

    func hideSetupCard(for childID: String) {
        UserDefaults.standard.set(true, forKey: "setup.done.\(childID)")
        objectWillChange.send()
    }
}
