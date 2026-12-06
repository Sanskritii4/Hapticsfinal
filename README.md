<div align="center">

# HapticLab

### Directions you can feel

**A SwiftUI iOS app for learning, practicing, and navigating with haptic patterns.**

[![Platform](https://img.shields.io/badge/Platform-iOS_18+-7B61FF?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/ios/)
[![Language](https://img.shields.io/badge/Language-Swift-F05138?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/swift/)
[![Framework](https://img.shields.io/badge/UI-SwiftUI-0A84FF?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![Status](https://img.shields.io/badge/Status-Beta-FF9500?style=for-the-badge)](#-current-status)
[![License](https://img.shields.io/badge/License-MIT-34C759?style=for-the-badge)](LICENSE)

<br>

<img src="docs/screenshots/welcome.png" alt="HapticLab welcome screen" width="220">
&nbsp;&nbsp;&nbsp;
<img src="docs/screenshots/learn-dark.png" alt="HapticLab learn screen" width="220">

</div>

---

HapticLab turns walking directions into a small, memorable vibration language. It combines **Core Haptics**, **MapKit**, **Core Location**, spoken directions, and guided quizzes in a single SwiftUI app.

## 💡 Why

Navigation apps ask for your eyes on a screen or a voice in your ear. That is hard if you are blind or have low vision, if the street is loud, or if you simply want to keep your eyes up. A phone can already vibrate, but a plain buzz only says "something happened", not which way to go. HapticLab gives each direction its own pattern, teaches it, tests it, and then uses it on a real walking route.

## At a glance

| Left | Right | Straight |
|:---:|:---:|:---:|
| ⬅️ | ➡️ | ⬆️ |
| One short buzz | One long buzz | Three quick taps |

## Table of contents

- [Why](#-why)
- [Features](#-features)
- [Screenshots](#-screenshots)
- [Haptic language](#-haptic-language)
- [Requirements](#-requirements)
- [Getting started](#-getting-started)
- [Navigation modes](#-navigation-modes)
- [Architecture](#-architecture)
- [Specification checks](#-specification-checks)
- [Current status](#-current-status)
- [Reliability and validation](#-reliability-and-validation)
- [Testing notes](#-testing-notes)
- [Privacy](#-privacy)
- [What's next](#-whats-next)
- [Project structure](#-project-structure)
- [License](#-license)

---

## ✨ Features

- **Learn** individual haptic patterns and add modifiers.
- **Practice** with directions, distance, and urgency quizzes.
- **Navigate** with Live GPS or clearly marked simulated demo turns.
- **Off-route detection** warns you and finds a new route if you walk the wrong way.
- **Pocket mode** uses counted system buzzes when custom background haptics are unavailable.
- **Personalise** strength, pace and surroundings (quiet, busy street, in a bag) on the You tab.
- **Learning profile** remembers which patterns you get wrong and gives you those more often in quizzes.
- **Share results (optional)** anonymously to Firebase so tests from several people can be compared.
- **Hear turns** through optional spoken announcements.
- **Say a destination** with speech recognition.
- **Review results** with per-pattern accuracy and mix-up summaries.

## 📱 Screenshots

<div align="center">

| Welcome | Learn |
|:---:|:---:|
| <img src="docs/screenshots/welcome.png" alt="Welcome" width="220"> | <img src="docs/screenshots/learn-dark.png" alt="Learn" width="220"> |

| Practice | Results |
|:---:|:---:|
| <img src="docs/screenshots/practice.png" alt="Practice" width="220"> | <img src="docs/screenshots/results.png" alt="Quiz results" width="220"> |

| You: device and feel | You: learning profile |
|:---:|:---:|
| <img src="docs/screenshots/you.png" alt="You tab: device and feel settings" width="220"> | <img src="docs/screenshots/you-learning.png" alt="You tab: learning profile and sharing" width="220"> |

| Navigate demo |
|:---:|
| <img src="docs/screenshots/navigate-demo.png" alt="Navigate demo" width="520"> |

</div>

---

## 🎛 Haptic language

HapticLab haptic language version **1.1** separates semantic messages from platform-specific haptic output.

| Direction | Calm | Urgent | Calm + Far | Urgent + Far |
|:---|---:|---:|---:|---:|
| Left | 0.15 s | 0.60 s | 1.25 s | 1.70 s |
| Right | 1.00 s | 2.30 s | 2.10 s | 3.40 s |
| Straight | 0.38 s | 1.06 s | 1.48 s | 2.16 s |

### Modifiers

| Modifier | Meaning |
|:---|:---|
| **Urgent** | Repeats the rhythm and adds a sharper haptic tone |
| **Far** | Adds a soft 0.5-second buzz after the direction |
| **Confirm** | Adds two sharp taps for arrival |
| **Off route** | Six quick sharp taps: you have gone the wrong way |

### Pocket mode

When the app is backgrounded or the screen is locked, iOS cannot use custom Core Haptics patterns. HapticLab falls back to counted system vibrations:

| Meaning | Buzzes |
|:---|---:|
| Left | 1 |
| Right | 2 |
| Straight | 3 |
| Arrived | 4 |
| Off route | 5 |

The far warning plays the count once; turn now plays it twice.

---

## 📋 Requirements

- A physical iPhone with haptic hardware
- iOS 18.0 or later
- Xcode 26 or later
- Location permission for route navigation
- Microphone and speech-recognition permission for destination dictation
- Internet access for nearby-place search and walking-route calculation

> The iOS Simulator cannot reproduce haptic feedback. Test on a real iPhone.

## 🚀 Getting started

```bash
# Open the Xcode project
open HapticLab.xcodeproj
```

1. Open `HapticLab.xcodeproj` in Xcode.
2. Select the `HapticLab` scheme.
3. Choose a physical iPhone as the run destination.
4. Configure the signing team in **Signing & Capabilities** if needed.
5. Build and run.

When prompted, allow location access and, for dictation, microphone and speech-recognition access.

### Optional: result sharing with Firebase

The app runs without this. To turn on anonymous result sharing:

1. Create a Firebase project and add an iOS app with your bundle identifier.
2. Enable **Anonymous** sign-in under Authentication, and create a **Cloud Firestore** database.
3. Download `GoogleService-Info.plist` and put it in the `HapticLab/` folder. It is git-ignored, so it is never committed.
4. Publish the rules in [`firestore.rules`](firestore.rules): the app can only add results, never read, change or delete them.

---

## 🗺 Navigation modes

### Live GPS

Calculates an Apple Maps walking route from the user's current position.

- Sends a **Far** signal around **80 metres** before a turn
- Sends the turn-now signal (the **Urgent** version) around **25 metres** before a turn. The circle grows with GPS error (by at most 15 m), and if you walk past the turn without entering it, the signal still fires
- Uses the **Confirm** pattern at arrival
- Continues location updates while the app is backgrounded
- If you are more than about 30 metres off the route for three GPS readings in a row (after allowing for GPS error, at most 15 m), sends the **Off route** signal and asks Apple Maps for a new route

### Demo

Loads a real Apple Maps walking route but advances each simulated turn manually with **Next turn**.

The interface clearly identifies demo signals as `SIMULATED`, making this mode suitable for indoor demonstrations.

---

## 🏗 Architecture

```text
SwiftUI views
    ├── LearnView
    ├── PracticeView ── CloudSync ── Firebase (optional)
    ├── NavigateView
    └── ProfileView ── Personalization ── HapticProfile
          │
          ├── HapticNavigator ── MapKit / Core Location
          │
          └── HapticPlayer ── HapticEncoder ── Core Haptics
                                 │
                                 └── HapticLanguage
```

| Component | Responsibility |
|:---|:---|
| `HapticLanguage.swift` | Directions, modifiers, messages, and pocket counts |
| `HapticEncoder.swift` | Converts semantic messages into timed pulses |
| `HapticPlayer.swift` | Produces Core Haptics events or pocket-mode buzzes |
| `Navigator.swift` | Follows MapKit steps and triggers signals at distance thresholds |
| `TurnRule.swift` | Decides when to play turn-now, allowing for GPS drift |
| `OffRouteRule.swift` | Decides when you are off route, allowing for weak GPS and drift |
| `PlaybackRule.swift` | Picks full pattern or counted buzzes, so a failed engine never drops a signal |
| `WelcomeView.swift` | First-launch screen |
| `LearnView.swift` | Plays and draws each pattern |
| `PracticeView.swift` | Runs recognition quizzes |
| `QuizResultsView.swift` | Reports accuracy and mix-ups for a quiz |
| `HapticProfile.swift` | Feel settings, surroundings adaptation and the learning profile |
| `Personalization.swift` | Saves your settings and learning profile on the phone |
| `ProfileView.swift` | The You tab: device, feel, learning profile and sharing |
| `CloudSync.swift` | Optional anonymous upload of quiz results to Firestore |
| `Announcer.swift` | Speaks optional turn announcements |
| `SpeechInput.swift` | Handles destination dictation |
| `NavigateView.swift` | The Navigate tab: Live GPS and demo routes |
| `DesignKit.swift` | Shared colours, waveform, cards, icon badges and notice banners |

The app uses one third-party package, the Firebase iOS SDK (anonymous sign-in and Cloud Firestore), to share quiz results if the user turns sharing on. Without a `GoogleService-Info.plist` file, the app runs fully offline.

---

## 🧪 Specification checks

The standalone Swift specification test verifies the haptic rule table without Xcode or haptic hardware.

From the project folder:

```bash
./Tests/run_spec_checks.sh
```

Expected output:

```text
All checks passed.
```

The script checks direction rhythms, modifiers, pocket counts, confirmation and off-route taps, surroundings adaptation, the learning profile, MapKit instruction parsing, when the turn-now signal fires on simulated walks, and how the app behaves under weak GPS, GPS drift, a wrong turn and a haptic engine failure.

---

## 🚧 Current status

- ✅ Learn, practice, demo navigation, speech, and quiz results
- ✅ Live GPS and background location updates
- ✅ Live GPS, pocket mode, turn-now and rerouting tested on outdoor walks (see Testing notes)
- ✅ Tested by 3 testers on 3 iPhones (13, 14 and 17 Pro), including urgency and distance quizzes and the surroundings settings (quiet, busy street, in a bag): everything worked
- ✅ Quiz answers are saved to a learning profile on the phone, which the quiz uses to give weaker patterns more often
- ✅ Opt-in, anonymous upload of quiz results to Firebase (off by default; tested from a real iPhone)

## 🛡 Reliability and validation

HapticLab is checked in three ways:

| Evidence | What it covers |
|:---|:---|
| **64/64 automated spec checks pass** | Every pattern's timing and strength, pocket counts, surroundings settings, the adaptive quiz, reading MapKit turn words, 5 simulated walks for the turn-now signal, and 14 bad-condition tests (below) |
| **3 testers on 3 iPhones (13, 14 and 17 Pro)** | Everything worked. The outdoor walk found 2 misses, which were fixed and retested (see Testing notes) |
| **Safeguards for noisy city GPS** | Off route only after 3 bad readings in a row; readings worse than 50 m are ignored; the turn circle grows with GPS error (by at most 15 m); walking past a turn still triggers it; a 15 s pause between reroutes |
| **Haptic engine recovery** | If Core Haptics fails, the signal still plays as counted buzzes, and the engine is rebuilt before the next signal |

### Bad-condition tests

Simulated GPS readings and engine states, run by `./Tests/run_spec_checks.sh`:

| Condition | What is checked | Result |
|:---|:---|:---|
| Weak GPS | 60 m error: turn circle stops at 40 m and turn now still plays | ✅ Pass |
| Weak GPS | 80 m error: readings skipped, no false reroute | ✅ Pass |
| Weak GPS | Blurry reading in the middle of a wrong turn is skipped, count kept | ✅ Pass |
| No GPS fix | Invalid reading is ignored | ✅ Pass |
| GPS drift | Single jumps off the route never reroute | ✅ Pass |
| GPS drift | Drifting away before reaching a turn doesn't fake a walked-past | ✅ Pass |
| GPS drift | A jump near the turn plays turn now a little early, never misses it | ✅ Pass |
| Wrong turn | Reroutes after 3 readings in a row off the route | ✅ Pass |
| Wrong turn | Still caught in blurry city GPS (40 m error) | ✅ Pass |
| On route | Walking on the route with fair GPS never reroutes | ✅ Pass |
| Haptic engine failure | Engine failed: counted buzzes instead (on screen or locked) | ✅ Pass |
| Normal | Engine working: full pattern; screen locked: counted buzzes | ✅ Pass |

These tests use simulated readings. A real haptic engine failure can't be forced on an iPhone, so that recovery path is tested through the rule, not on a device.

**Not yet validated:** blind and low-vision users, and quiz scores from more than one tester.

## 📊 Testing notes

The app was tested by 3 testers on 3 iPhones (13, 14 and 17 Pro), and everything worked.

The recognition quiz scores below are from one tester:

| Test | Result |
|:---|---:|
| Six-pattern test | 13/27 — 48% |
| Simplified three-direction test | 14/14 — 100% |

Outdoor walks with Live GPS (one tester, iPhone 13):

| Test | First 3 walks | Fix | 2 retest walks |
|:---|:---|:---|:---|
| Far warning before a turn | ✅ Worked | – | ✅ Worked |
| Pocket mode (screen locked) | ✅ Worked | Turn now plays the count twice | ✅ Worked |
| Turn-now buzz at the corner | ❌ Missed 2 turns | Circle grows with GPS error; walked-past check | ✅ All ~6 turns |
| Rerouting when off route | ❌ Didn't trigger | GPS allowance capped at 15 m | ✅ 4 of 4 rerouted |
| Firebase sharing | ✅ Reached Firestore | – | – |

City GPS drift caused the misses. There were no false alarms on any walk. The fixes are also covered by the simulated-walk and bad-condition spec checks.

These are limited design signals, not statistically significant evidence or an accessibility certification.

---

## 🔒 Privacy

- Your settings and learning profile stay on the phone.
- Result sharing is **off by default**. When you turn it on, each quiz uploads only the answers, score, feel settings and device type, under a random anonymous ID. No name, email or location is sent.
- Location is used only to follow the route and is never uploaded.

## 🔭 What's next

- Test urgency and distance patterns with more people
- Test with blind and low-vision users
- Compare results across testers using the shared Firestore data

---

## 📁 Project structure

```text
HapticLab/
├── HapticLab/
│   ├── HapticLabApp.swift
│   ├── ContentView.swift
│   ├── HapticLanguage.swift
│   ├── HapticEncoder.swift
│   ├── HapticPlayer.swift
│   ├── Navigator.swift
│   ├── TurnRule.swift
│   ├── OffRouteRule.swift
│   ├── PlaybackRule.swift
│   ├── LearnView.swift
│   ├── PracticeView.swift
│   ├── QuizResultsView.swift
│   ├── NavigateView.swift
│   ├── ProfileView.swift
│   ├── CloudSync.swift
│   └── ...
├── Tests/
│   ├── run_spec_checks.sh
│   └── SpecChecks/main.swift
├── docs/
│   └── screenshots/
├── firestore.rules
├── LICENSE
├── Info.plist
└── HapticLab.xcodeproj/
```

## 📄 License

Released under the [MIT License](LICENSE).

<div align="center">

### Walk with your eyes up.

**HapticLab — directions you can feel**

</div>
