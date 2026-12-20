import Foundation

/// Science facts and simple, safe experiments, unlocked by finishing a part of the day.
/// All stored in the app, so they work offline.
struct ScienceFact: Identifiable, Hashable {
    let id: Int
    let icon: String
    let text: String
    /// Experiments have steps and need a grown-up.
    var steps: [String] = []

    var isExperiment: Bool { !steps.isEmpty }
}

enum ScienceFacts {
    static let all: [ScienceFact] = {
        let facts: [(String, String)] = [
            ("🐙", "An octopus has three hearts."),
            ("🍯", "Honey can last for thousands of years without going bad."),
            ("🪐", "A day on Venus is longer than a whole year on Venus. Venus spins very slowly."),
            ("🍌", "Bananas are berries, but strawberries are not, the way scientists sort fruit."),
            ("🦈", "Sharks were swimming in the sea before there were any trees on land."),
            ("🦴", "Babies are born with about 300 bones. Grown-ups have 206, because some bones join together."),
            ("☀️", "Light from the Sun takes about 8 minutes to reach Earth."),
            ("🌊", "Sound travels about 4 times faster through water than through air."),
            ("⚡️", "A bolt of lightning is about 5 times hotter than the surface of the Sun."),
            ("🐨", "Koalas can sleep for up to about 20 hours a day."),
            ("🥚", "Platypuses are mammals, but they lay eggs."),
            ("🐠", "The Great Barrier Reef is the biggest thing on Earth made by living things. Astronauts can see it from space."),
            ("🟫", "Wombats do cube-shaped poo."),
            ("🦋", "Butterflies taste with their feet."),
            ("🦘", "A group of kangaroos is called a mob."),
            ("❤️", "Your heart beats about 100,000 times every day."),
            ("🧊", "Water gets bigger when it freezes. That is why ice floats."),
            ("✨", "Scientists think there are more stars in space than grains of sand on all of Earth's beaches."),
            ("🌕", "The Moon has moonquakes, a bit like earthquakes."),
            ("🛁", "Saturn is lighter than water for its size. In a big enough bath, it would float."),
            ("🦉", "Owls cannot move their eyes, so they turn their whole head instead."),
            ("🐦", "Hummingbirds can fly backwards."),
            ("🌍", "The centre of the Earth is about as hot as the surface of the Sun."),
            ("⚡️", "An electric eel can make a zap of more than 600 volts."),
            ("💫", "A teaspoon of a neutron star would weigh about a billion tonnes."),
            ("🌱", "Plants make their own food from sunlight, water and air."),
            ("⚽️", "A spinning ball curves through the air. That is how soccer players bend a free kick around a wall."),
            ("🏉", "A footy is a stretched ball shape. Its science name is a prolate spheroid. That shape is why it bounces in funny directions."),
            ("🔥", "Venus is the hottest planet, even though Mercury is closer to the Sun. Its thick clouds trap the heat."),
            ("🌪️", "Jupiter has a storm called the Great Red Spot that is bigger than the whole Earth."),
            ("🐸", "Some frogs freeze solid in winter and come back to life when they thaw in spring."),
            ("🏔️", "Mount Everest grows a few millimetres taller every year."),
            ("🐋", "A blue whale's heart is about as big as a bumper car."),
            ("🐝", "Bees do a wiggle dance to tell other bees where to find flowers."),
            ("💎", "Diamonds and pencil lead are both made of carbon, just packed together in different ways."),
            ("👩‍🚀", "Astronauts get a few centimetres taller in space, because their spine is not squashed by gravity."),
            ("🐆", "A cheetah can run at up to about 100 kilometres an hour, for a short burst.")
        ]

        let experiments: [(String, String, [String])] = [
            ("🌋", "Experiment: make a fizzy volcano.", [
                "Put 2 spoons of baking soda in a cup.",
                "Add a squirt of dish soap.",
                "Pour in some vinegar and watch it fizz up.",
                "Science: the baking soda and vinegar make a gas called carbon dioxide."
            ]),
            ("🌈", "Experiment: walking water.", [
                "Put 3 cups in a row. Fill the two outside cups with water and add food colouring.",
                "Fold paper towels into strips and hang them between the cups.",
                "Wait an hour and see the colours walk into the middle cup."
            ]),
            ("🥚", "Experiment: make an egg float.", [
                "Put an egg in a glass of plain water. It sinks.",
                "Take it out and stir in lots of salt, about 6 big spoons.",
                "Put the egg back in. Salty water is heavier, so the egg floats."
            ]),
            ("🎈", "Experiment: balloon magic.", [
                "Blow up a balloon and rub it on your hair.",
                "Hold it near tiny pieces of paper.",
                "Watch the paper jump up. That is static electricity."
            ]),
            ("🚰", "Experiment: bend water without touching it.", [
                "Rub a balloon or plastic comb on your hair.",
                "Turn a tap on to a very thin stream.",
                "Hold the balloon close to the water and watch the stream bend."
            ]),
            ("🌤️", "Experiment: make a rainbow.", [
                "On a sunny day, put a glass of water on a window sill.",
                "Put a sheet of white paper on the floor below.",
                "Move the paper until you see a rainbow."
            ]),
            ("🫧", "Experiment: a lava lamp in a bottle.", [
                "Fill a clear bottle a quarter full with water. Add food colouring.",
                "Fill most of the rest with cooking oil.",
                "A grown-up drops in a piece of a fizzy vitamin tablet. Watch the bubbles rise and fall."
            ]),
            ("✈️", "Experiment: paper plane test.", [
                "Fold two different paper planes.",
                "Throw each one 3 times from the same spot.",
                "Which one flies further? Can you change it to fly even further?"
            ]),
            ("🏀", "Experiment: the bounce test.", [
                "Drop different balls from the same height, like a soccer ball and a tennis ball.",
                "Have someone check how high each one bounces.",
                "Which ball bounces highest? Why do you think so?"
            ]),
            ("🍋", "Experiment: secret lemon ink.", [
                "Dip a cotton bud in lemon juice and write a secret message on paper.",
                "Let it dry. The message disappears.",
                "A grown-up warms the paper with a hair dryer, and the message comes back."
            ]),
            ("🧂", "Experiment: the ice melt race.", [
                "Put two ice cubes on two plates.",
                "Sprinkle salt on one of them.",
                "Watch which one melts faster. Salt helps ice melt."
            ]),
            ("🫘", "Experiment: grow a bean in a jar.", [
                "Line a clear jar with wet paper towel.",
                "Push a dry bean between the paper and the glass.",
                "Keep the paper damp and watch the roots and shoot grow over a week."
            ])
        ]

        var list: [ScienceFact] = []
        for (i, fact) in facts.enumerated() {
            list.append(ScienceFact(id: i, icon: fact.0, text: fact.1))
        }
        for (i, experiment) in experiments.enumerated() {
            list.append(ScienceFact(id: 1000 + i, icon: experiment.0, text: experiment.1, steps: experiment.2))
        }
        return list
    }()

    /// Mixes facts and experiments: an experiment every fourth unlock.
    private static let order: [Int] = {
        let facts = all.filter { !$0.isExperiment }.map(\.id)
        let experiments = all.filter(\.isExperiment).map(\.id)
        var result: [Int] = []
        var e = 0
        for (i, id) in facts.enumerated() {
            result.append(id)
            if i % 3 == 2, e < experiments.count {
                result.append(experiments[e])
                e += 1
            }
        }
        result += experiments.dropFirst(e)
        return result
    }()

    static func fact(_ id: Int) -> ScienceFact? {
        all.first { $0.id == id }
    }

    /// The fact for a part of a given day. Three new ones each day, in turn.
    static func number(for part: DayPart, dateKey: String) -> Int {
        let reference = DateKey.date(for: "2026-01-01") ?? Date(timeIntervalSince1970: 0)
        let day = DateKey.date(for: dateKey) ?? Date()
        let days = Calendar.current.dateComponents([.day], from: reference, to: day).day ?? 0
        let partIndex = DayPart.allCases.firstIndex(of: part) ?? 0
        let index = ((days * 3 + partIndex) % order.count + order.count) % order.count
        return order[index]
    }
}
