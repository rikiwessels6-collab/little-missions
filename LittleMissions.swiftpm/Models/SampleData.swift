import Foundation

/// Starter missions and plans, so the app is useful on first open.
/// A parent can change all of it in parent mode.
enum SampleData {
    static let movementIdeas: [String] = [
        "Do 10 star jumps",
        "Stretch up tall, then touch your toes",
        "Walk to the kitchen and back",
        "Get a drink of water",
        "Do 5 wall push-ups",
        "Shake your arms and legs for 10 seconds",
        "March on the spot and count to 30",
        "Take 3 slow, big breaths"
    ]

    static func makeAppData() -> AppData {
        var data = AppData()

        let bag = Mission(
            title: "Pack school bag",
            icon: "backpack.fill",
            steps: [
                MissionStep(text: "Put your lunch box in your bag", icon: "🥪"),
                MissionStep(text: "Put your drink bottle in your bag", icon: "💧"),
                MissionStep(text: "Put your hat in your bag", icon: "🧢"),
                MissionStep(text: "Put your reader in your bag", icon: "📘")
            ],
            spoonCost: 0
        )

        let homework = Mission(
            title: "Homework",
            icon: "pencil.and.ruler.fill",
            style: .blocks,
            steps: [],
            blockCount: 3,
            blockMinutes: nil,
            spoonCost: 2
        )

        let tidy = Mission(
            title: "Tidy my room",
            icon: "🧸",
            steps: [
                MissionStep(text: "Put dirty clothes in the basket", icon: "🧺"),
                MissionStep(text: "Put toys in the toy box", icon: "🧸"),
                MissionStep(text: "Put books on the shelf", icon: "📚"),
                MissionStep(text: "Make your bed", icon: "🛏️")
            ],
            spoonCost: 1
        )

        data.missions = [bag, homework, tidy]

        // The picture job board.
        data.tiles = [
            RoutineTile(title: "Get dressed", icon: "👕", part: .morning),
            RoutineTile(title: "Eat breakfast", icon: "🥣", part: .morning),
            RoutineTile(title: "Brush teeth", icon: "🪥", part: .morning),
            RoutineTile(title: "Make bed", icon: "🛏️", part: .morning),
            RoutineTile(title: "Pack bag", icon: "🎒", part: .morning, missionID: bag.id, schoolDaysOnly: true),
            RoutineTile(title: "Shoes on", icon: "👟", part: .morning),

            RoutineTile(title: "Unpack bag", icon: "🎒", part: .afterSchool, schoolDaysOnly: true),
            RoutineTile(title: "Have a snack", icon: "🍎", part: .afterSchool),
            RoutineTile(title: "Homework", icon: "✏️", part: .afterSchool, missionID: homework.id, schoolDaysOnly: true),
            RoutineTile(title: "Rest or play", icon: "🧩", part: .afterSchool),

            RoutineTile(title: "Shower", icon: "🚿", part: .bedtime),
            RoutineTile(title: "Pyjamas on", icon: "🩳", part: .bedtime),
            RoutineTile(title: "Brush teeth", icon: "🪥", part: .bedtime),
            RoutineTile(title: "Clothes for tomorrow", icon: "🧦", part: .bedtime),
            RoutineTile(title: "Read a book", icon: "📚", part: .bedtime)
        ]

        func t(_ h: Int, _ m: Int) -> Int { h * 60 + m }

        let schoolDay: [PlanItem] = [
            PlanItem(kind: .jobs, title: "Morning jobs", icon: "sunrise.fill", minuteOfDay: t(7, 0), spoonCost: 1, jobPart: .morning),
            PlanItem(kind: .spoonCheck, title: "Spoon check", icon: "🥄", minuteOfDay: t(7, 50), spoonMoment: .beforeSchool),
            PlanItem(kind: .activity, title: "School", icon: "🏫", minuteOfDay: t(8, 30), spoonCost: 2),
            PlanItem(kind: .spoonCheck, title: "Spoon check", icon: "🥄", minuteOfDay: t(11, 0), spoonMoment: .recess),
            PlanItem(kind: .activity, title: "Home time", icon: "🏠", minuteOfDay: t(15, 0), spoonCost: 1),
            PlanItem(kind: .spoonCheck, title: "Spoon check", icon: "🥄", minuteOfDay: t(15, 20), spoonMoment: .afterSchool),
            PlanItem(kind: .rest, title: "Quiet rest", icon: "leaf.fill", minuteOfDay: t(15, 30), restMinutes: 20),
            PlanItem(kind: .jobs, title: "After school jobs", icon: "house.fill", minuteOfDay: t(16, 0), spoonCost: 2, jobPart: .afterSchool),
            PlanItem(kind: .activity, title: "Dinner", icon: "🍝", minuteOfDay: t(17, 45), spoonCost: 0),
            PlanItem(kind: .jobs, title: "Bedtime jobs", icon: "moon.stars.fill", minuteOfDay: t(19, 0), spoonCost: 1, jobPart: .bedtime)
        ]

        let weekend: [PlanItem] = [
            PlanItem(kind: .jobs, title: "Morning jobs", icon: "sunrise.fill", minuteOfDay: t(7, 30), spoonCost: 1, jobPart: .morning),
            PlanItem(kind: .spoonCheck, title: "Spoon check", icon: "🥄", minuteOfDay: t(8, 30), spoonMoment: .other),
            PlanItem(kind: .mission, title: tidy.title, icon: tidy.icon, minuteOfDay: t(9, 0), missionID: tidy.id, spoonCost: 1),
            PlanItem(kind: .activity, title: "Outside play", icon: "⚽️", minuteOfDay: t(10, 0), spoonCost: 2),
            PlanItem(kind: .rest, title: "Quiet rest", icon: "leaf.fill", minuteOfDay: t(13, 0), restMinutes: 20),
            PlanItem(kind: .activity, title: "Free play", icon: "🧩", minuteOfDay: t(14, 0), spoonCost: 0),
            PlanItem(kind: .activity, title: "Dinner", icon: "🍝", minuteOfDay: t(17, 45), spoonCost: 0),
            PlanItem(kind: .jobs, title: "Bedtime jobs", icon: "moon.stars.fill", minuteOfDay: t(19, 15), spoonCost: 1, jobPart: .bedtime)
        ]

        // Calendar weekdays: 1 = Sunday ... 7 = Saturday.
        for key in ["2", "3", "4", "5", "6"] {
            data.templates[key] = schoolDay.map { $0.freshCopy() }
        }
        for key in ["7", "1"] {
            data.templates[key] = weekend.map { $0.freshCopy() }
        }

        data.rewards = [
            Reward(title: "Pick the movie", icon: "🎬", cost: 10),
            Reward(title: "Extra game time", icon: "🎮", cost: 15),
            Reward(title: "Science kit", icon: "🔬", cost: 40)
        ]

        return data
    }
}
