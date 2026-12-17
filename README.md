<p align="center">
  <img src="packaging/AppIcon-1024.png" width="128" alt="Quench icon">
</p>

<h1 align="center">Quench</h1>

<p align="center">
  Friendly menu-bar reminders to take a small sip of water.<br>
  Native macOS · tiny · no accounts · no tracking · open source.
</p>

---

<p align="center">
  <img src="docs/screenshot.png" width="720" alt="Quench settings window showing the popup preview, snooze and display options">
</p>

Quench lives in your menu bar and, on the schedule you choose, slides a small frosted-glass card into the corner of your screen with a casual line like *"Camel mode: ON — top up the tank, champ."* Tap **Done** when you've had a sip, **Snooze** to be nudged again in a few minutes, or **✕** to dismiss it until the next one. No two reminders in a row say the same thing.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/prvn-22/quench/main/scripts/install.sh | bash
```

Or with Homebrew:

```bash
brew install --cask prvn-22/quench/quench
```

Requires **macOS 13 Ventura or later** (Apple Silicon and Intel).

<details>
<summary>Prefer to download manually?</summary>

Grab `Quench.zip` from [Releases](https://github.com/prvn-22/quench/releases/latest), unzip, and drag **Quench.app** to Applications. Quench is signed ad-hoc (not notarized), so macOS may block the first launch: right-click the app → **Open** → **Open**, or run
`xattr -dr com.apple.quarantine /Applications/Quench.app`. The one-line installer does this for you.
</details>

### Uninstall

```bash
curl -fsSL https://raw.githubusercontent.com/prvn-22/quench/main/scripts/install.sh | bash -s -- --uninstall
```

Removes the app, its login item, settings and stats.

## Features

- **Your schedule** — pick days, up to four time windows, and a frequency from 1 minute to 3 hours. Window end times are inclusive.
- **Snooze, dismiss & pause** — snooze from the popup (2–15 min or custom), or dismiss it and wait for the next scheduled reminder. Pause from the menu bar for 30 min, 1 h, 2 h or until tomorrow, or skip just the next reminder.
- **Never in the way** — the popup floats above every app (even fullscreen) without stealing keyboard focus, pauses its countdown while you hover over it, and is skipped while your screen is locked. Reminders missed while your Mac slept are never shown late.
- **Never boring** — 119 built-in messages in a shuffle bag (no repeats until you've seen them all), plus your own.
- **Gentle stats** — sips today vs. your goal and a streak, plus history for the past week, month, 6 months or year: total and average sips, goal-met days, best day, longest streak, reminders snoozed and dismissed, and the change against the previous period. Keeps two years of history.
- **Undo** — logged a sip by mistake? **Undo last sip** in the menu bar takes back sips logged today, newest first.
- **Native & light** — SwiftUI/AppKit, ~22 MB of memory, ~0 % CPU: one timer is armed for the next reminder and nothing runs in between. Respects light/dark mode, Reduce Motion and VoiceOver.
- **Private** — everything stays on your Mac. The only network call is an optional once-a-day check of GitHub Releases for updates (can be turned off).

## Using Quench

Click the 💧 in the menu bar for status, **Sip now**, **Log a sip**, **Undo last sip**, **Pause** and **Settings…** (⌘,). Settings has six sections: General, Schedule, Popup, Messages, Stats, About. Changes apply instantly.

Defaults: Mon–Fri · 10 AM–1 PM and 2–5 PM · every 10 minutes · snooze 5 minutes · popup stays 25 seconds, top-right.

## Troubleshooting

**I can't see the 💧 in the menu bar.** On Macs with a camera notch, macOS hides menu-bar icons that don't fit. Quit or Cmd-drag-remove a few other menu-bar icons, or open Quench again from Launchpad/Spotlight — that opens Settings (and shows a Dock icon while it's open), so you can always reach everything.

## Build from source

Requires Xcode 15+ (or the Swift 5.9+ toolchain) on macOS 13+.

```bash
git clone https://github.com/prvn-22/quench.git && cd quench
make test        # unit tests
make app         # universal, ad-hoc-signed build/Quench.app + build/Quench.zip
make run         # build and launch
make snapshot    # render every screen to build/snap/*.png (UI review, no screen access needed)
make icon        # regenerate the app icon from packaging/make_icon.swift
```

### Project layout

| Path | What it is |
| --- | --- |
| `Sources/Quench/Schedule.swift` | Pure scheduling maths (`nextFire`, windows, grace) |
| `Sources/Quench/Scheduler.swift` | The single wall-clock timer; pause / snooze / skip; wake & clock-change handling |
| `Sources/Quench/Settings.swift` | Settings model, validation, persistence |
| `Sources/Quench/MessageStore.swift` | Shuffle-bag message picker (`Resources/messages.json`) |
| `Sources/Quench/StatsStore.swift` | Per-day counters and streak |
| `Sources/Quench/Popup/` | The floating reminder panel |
| `Sources/Quench/Views/` | Menu-bar popover, settings panes, onboarding |
| `packaging/` | `Info.plist`, icon generator, Homebrew cask template |
| `scripts/` | `build_app.sh`, `install.sh` |

### Releasing

Tag and push — GitHub Actions builds, tests and publishes `Quench.zip` + `Quench.zip.sha256`:

```bash
git tag v0.1.0 && git push origin v0.1.0
```

Then update `version` and `sha256` in the Homebrew tap's `Casks/quench.rb` (template: `packaging/homebrew/quench.rb`).

## Contributing

Issues and pull requests are welcome. Please run `make test` first. New scheduling behaviour should come with a test in `Tests/QuenchTests/`.

## License

[MIT](LICENSE)
