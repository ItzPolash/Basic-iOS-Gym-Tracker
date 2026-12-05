# Gym Track

A simple iPhone app for planning gym routines, logging workouts, and tracking
progress. It works offline and saves your data on your device, with no account
or cloud service required.

## Features

- **Custom routines:** add exercises and set weight and rep targets for each set.
- **Workout logging:** record weights in kilograms, reps, completed sets, and notes.
- **Resume workouts:** close an unfinished workout and pick up where you left off.
- **Remember previous sets:** start with the values from your last completed workout.
- **Workout history:** review past sessions, including exercises, duration, and total weight lifted.
- **Gym calendar:** see your training days and the workouts you did on each date.
- **Progress dashboard:** track workout totals, attendance, streaks, and personal best sets.
- **Light and dark modes:** follow your phone's appearance or choose your own.

## How to use

1. Create a routine with your exercises and planned sets.
2. Start a workout, enter your weights and reps, and check off completed sets.
3. Finish the workout to save it in History and update your progress and calendar.

## Run the project

Built with **SwiftUI** and **SwiftData**. The current app requires **iOS 27.2 or later**.

1. Open `Gym track.xcodeproj` in Xcode 27.2 or later.
2. Choose the **Gym track** scheme and an iPhone simulator or connected iPhone.
3. Click **Run**.

For a physical iPhone, select your signing team in Xcode and enable Developer Mode
on the phone. Free Personal Team installations need renewal through Xcode every
7 days.

## Tests

The `Tests/` folder contains automated checks for routines, saved workouts,
history, and statistics. Run them on a Mac with `swift test`.
