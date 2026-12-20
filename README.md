# Little Missions

A calm, fun daily routine app for kids, by Boundary Line Apps. Built in SwiftUI as a Swift Playgrounds app for iPad (it also runs on iPhone). Everything stays on the device: no accounts, no internet.

## What it does

- **My jobs:** a picture board of big tiles for each part of the day (morning, after school, bedtime). Tap a tile when the job is done. Tiles can use your own photos.
- **One step at a time:** a tile or plan item can open a mission that shows one step per screen, each with a picture and a big Done button.
- **Today's plan:** a "what's next" board with Now and Then, so a child can check the plan instead of asking. Parents can mark changes ahead of time, and tomorrow's changes show the day before.
- **Spoon check:** a simple energy check with spoons at set times. Rest is built into the plan, and "I need a rest" opens a calm breathing space.
- **Effort stars:** stars for having a go, each finished block and each job. Stars are never taken away. Parents set rewards to swap them for.
- **Short blocks:** 5 to 8 minute timers with a movement break between them.
- **Fun:** confetti, bouncy ticks, flying stars and a footy goal celebration, with colour themes. A parent setting tones effects down or off.
- **Parent mode:** hold the lock for 3 seconds (and an optional PIN) to edit the job board, plans, missions, rewards and settings.

## Open it in Swift Playgrounds on iPad

1. Download `LittleMissions.swiftpm` (as a zip) to the Files app and unzip it.
2. Tap `LittleMissions.swiftpm`. It opens in Swift Playgrounds.
3. Tap the Run button.

## Project layout

- `LittleMissions.swiftpm/Package.swift`: the app settings Swift Playgrounds reads.
- `App/`: app entry point.
- `Models/`: data, saving to the device, and starter content.
- `Views/Child/`: the child's screens.
- `Views/Parent/`: parent mode.
- `Views/Shared/`: theme, celebrations and pickers.

A GitHub Actions check type-checks and builds the package for the iOS Simulator on each push.
