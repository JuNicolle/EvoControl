<p align="center">
  <img src="docs/screenshots/app-icon.png" width="120" alt="EvoControl app icon" />
</p>

<h1 align="center">EvoControl</h1>

<p align="center">
  A native iOS app to control an Edilkamin pellet stove directly over <strong>Bluetooth Low Energy</strong> — no Wi-Fi, no cloud account, no official "The Mind" app required.
</p>

<p align="center">
  <img src="docs/screenshots/connection.png" width="220" alt="Connection screen" />
  <img src="docs/screenshots/home.png" width="220" alt="Dashboard, stove on" />
  <img src="docs/screenshots/home-light.png" width="220" alt="Home, light theme" />
  <img src="docs/screenshots/schedule.png" width="220" alt="Weekly schedule wheel" />
</p>

## Why this exists

Edilkamin's official app, **The Mind**, is built around a cloud account: the stove
connects to Wi-Fi, registers with Edilkamin's servers, and the app talks to that cloud
API. If your stove was never connected to Wi-Fi — mine wasn't, and isn't going to be —
you're stuck with whatever Bluetooth mode the app offers, which in my experience is
unreliable.

EvoControl skips the cloud entirely. It talks straight to the stove's own Bluetooth
radio, the same one the official app uses when it's not relying on Wi-Fi, using the
stove's native command protocol.

## Compatible stoves

Built and tested against an **Edilkamin Evo Cherie 11**. The Bluetooth protocol itself
isn't specific to that model — it's the same one Edilkamin uses across the "The Mind"
product line (confirmed by the open-source prior art this app builds on, see below) —
so it likely works, or is close to working, on other Edilkamin stoves controlled via
Bluetooth through "The Mind". It hasn't been verified on anything other than the Evo
Cherie 11, though. If you try it on a different model, I'd genuinely like to know
whether it worked — please open an issue either way.

Your stove needs to actually support local Bluetooth control (it advertises itself as
`EDILKAMIN_EP`) — this isn't related to whether it's also bound to Wi-Fi/cloud.

## Features

- Connects automatically when the app opens, and releases the stove when you leave it
- Turn the stove on/off, set the target temperature (5–35 °C) by dragging the dial
- Automatic/manual mode, power and fan levels, "Relax" (quiet) mode — applied as soon
  as you stop touching the control
- Weekly schedule painted on a 24 h wheel, copy a day to others; the stove's clock is
  set from the phone when wrong
- Siri and Shortcuts: switch on (always asks for confirmation) and off
- Pellet reserve indicator
- Alarms: code, cause and what to do (from the Cherie 9/11 Evo manual), acknowledgment,
  and the stove's own alarm history
- Haptics, light and dark themes, shareable Bluetooth log

Fan 2/3 controls only appear if your stove actually reports having them. Scheduling
formats are described in
[`specs/2026-11-programmation-horaire/correctif-2026-12.md`](specs/2026-11-programmation-horaire/correctif-2026-12.md).

## How it works

The app encrypts short Modbus-RTU commands (read/write a register) with AES-128/CBC
and writes them to the stove over BLE; the stove answers over a notify characteristic,
encrypted the same way.

None of that protocol — the service/characteristic UUIDs, the AES key, the frame
layout, or the register map — was invented here. It's documented publicly, for the
same interoperability purpose (controlling your own stove without the vendor's app or
Wi-Fi), by [**netmb/Edilkamin_BT**](https://github.com/netmb/Edilkamin_BT), who
extracted it from the official app and validated it against real hardware. EvoControl
is an independent Swift/CoreBluetooth implementation built from that public
documentation — not a port of their C++/Arduino code.

The cloud side of things (for context, not used by this app) is covered by
[AndreMiras/python-edilkamin](https://github.com/AndreMiras/python-edilkamin).

See the comments in [`Sources/BLE/EdilkaminFrame.swift`](Sources/BLE/EdilkaminFrame.swift)
and [`Sources/BLE/EdilkaminRegisters.swift`](Sources/BLE/EdilkaminRegisters.swift) for
the details, including which parts are confirmed against a real stove and which are
best-effort (clearly marked as such).

## Known limitations

- The stove appears to accept only one Bluetooth connection at a time — you can't use
  EvoControl and the official app (or a Home Assistant/Homebridge bridge) at the same
  moment.
- The schedule, the clock and the automatic-mode commands follow the official app's
  formats but have not been confirmed on a real stove yet. The diagnostic log makes it
  easy to check what actually happened.
- No pellet auger priming, no Easy Timer, no multi-user features.

## Getting started

Requires [XcodeGen](https://github.com/yonaskolb/XcodeGen) and Xcode 16+.

```sh
xcodegen generate
open EvoControl.xcodeproj
```

To install on a physical iPhone — Bluetooth doesn't work in the Simulator, so that's
required for anything beyond looking at the UI — copy
`Config/Local.xcconfig.example` to `Config/Local.xcconfig` (gitignored) and set your
own `DEVELOPMENT_TEAM`, then `xcodegen generate`. Picking a team from Xcode's Signing
& Capabilities panel instead works too, but it may write the team ID straight into
the committed `.xcodeproj` — run `git status` afterwards and avoid committing that if
so. On first launch, grant the Bluetooth permission and stay near the stove: the app
connects by itself.

## Disclaimer

Not affiliated with, endorsed by, or supported by Edilkamin. Built from publicly
documented, independently reverse-engineered protocol details for personal
interoperability with hardware the author owns. Provided as-is — see [LICENSE](LICENSE).
Double-check any command against your stove's own display before trusting it,
especially anything marked as unverified in the code comments.

## License

[MIT](LICENSE)
