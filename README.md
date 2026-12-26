# Little Missions

A calm, fun daily routine app for kids, by Boundary Line Apps. Built in SwiftUI as a Swift Playgrounds app for iPad (it also runs on iPhone). Everything stays on the device: no accounts, no internet.

## What it does

- **My jobs, one tap away:** the app opens straight onto a picture board of big tiles for the part of the day it is now (morning, after school, bedtime), and moves on by itself. Tap a tile when the job is done. Three buttons along the bottom: What's next, I need a rest, and I tried something brave. Tiles can use your own photos. A separate holiday board holds jobs for days at home, switched in parent mode.
- **Job timer:** a tile can show a ring that shrinks over a few minutes (5 by default), so a child can see how long is left without asking.
- **One step at a time:** a tile or plan item can open a mission that shows one step per screen, each with a picture and a big Done button.
- **What's next:** today's plan and tomorrow's open from one button, with Now and Then, so a child can check the plan instead of asking. Parents can mark changes ahead of time, and tomorrow's changes show the day before.
- **Rest button:** "I need a rest" opens a calm breathing space at any time. Rest is built into the plan, never earned.
- **Effort stars:** stars for having a go, each finished block and each job. Stars are never taken away.
- **Gentle streaks:** two rest days a week never break a run. A form guide shows the last seven mornings as dots.
- **Tick sounds:** a short sound made in code and a light buzz on every tick, on by default. Sounds follow the iPad's silent switch.
- **Reward shop:** the child swaps stars for rewards a parent sets, like extra screen time or a park trip. The reward then waits in parent mode until it is handed over.
- **Short blocks:** 5 to 8 minute timers with a movement break between them.
- **Footy, rugby league first:** each part of the day plays as a set of six tackles on a field, and finishing it scores a try. Commentator calls on every tick (read aloud if wanted), a conversion kick after each try, a golden point bonus for finishing early, player of the match when the whole day is done, Team Maroon or Team Blue colours, and a season ladder from Under 8s to Premiers with Grand Final week. AFL is a full option (a run at goal by quarters, goals and behinds, best on ground votes). Soccer is still there.
- **Fun:** The player reacts and cheers, confetti, bouncy ticks and flying stars, and new celebrations unlocked on the ladder (fireworks, trophy, rocket). A parent setting tones effects down or off, and commentator calls can be turned off.
- **Planner:** week and month views in parent mode. Pick the board for any day (school, holiday, weekend), mark school holidays, and add events like footy training that show as a tile that day and in tomorrow's preview.
- **Wake-up alarm and morning briefing:** a wake time for each kind of day, with crowd roar, siren or gentle sounds. It rings as a real alarm on iPadOS 26 and later (otherwise a notification). A short spoken game plan with pictures plays around wake-up time or from a button.
- **Make your player:** a cartoon player that looks like your child (skin, hair, eyes, freckles, glasses, jersey, number and name), with gear unlocked on the ladder. The player waves, runs in for tries, lines up kicks and dances.
- **Extras:** tomorrow's plan in pictures at bedtime, "Read it to me" buttons, brave try badges, a calm corner (feelings faces, breathing, "go jump"), a science fact or experiment unlocked after each part of the day, and cheers from home.
- **Family sharing (TestFlight build):** link parents' phones with a QR code, change jobs from a phone, get an alert when a job is ticked off, and send cheers. See [docs/TESTFLIGHT.md](docs/TESTFLIGHT.md).
- **Widget (TestFlight build):** a "Next job" widget for the Home Screen and Lock Screen shows the next job in this part of the day and how many are done. It needs the one-off Widget step in [docs/TESTFLIGHT.md](docs/TESTFLIGHT.md).
- **Parent mode:** hold the lock for 3 seconds (and an optional PIN) to edit the job board, plans, missions, rewards and settings.

## Open it in Swift Playgrounds on iPad

1. Download `LittleMissions.swiftpm` (as a zip) to the Files app and unzip it.
2. Tap `LittleMissions.swiftpm`. It opens in Swift Playgrounds.
3. Tap the Run button.

Family sharing needs iCloud, so it only works in the TestFlight build. In Swift Playgrounds it is switched off and everything else works.

## Project layout

- `LittleMissions.swiftpm/Package.swift`: the app settings Swift Playgrounds reads.
- `App/`: app entry point.
- `Models/`: data, saving to the device, and starter content.
- `Views/Child/`: the child's screens.
- `Views/Parent/`: parent mode.
- `Views/Shared/`: theme, celebrations and pickers.

- `project.yml` and `Xcode/`: the TestFlight build, made with XcodeGen from the same Swift files, with iCloud and push permissions.

A GitHub Actions check builds both versions for the iOS Simulator on each push and takes iPad screenshots. The TestFlight upload only runs when started by hand.
