<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Resources/header-dark.svg">
  <img src="Resources/header-light.svg" alt="Firmware Updater" width="460">
</picture>

# T150 Firmware Updater for macOS

[![CI](https://github.com/sebastianspicker/t150-macos-updater/actions/workflows/ci.yml/badge.svg)](https://github.com/sebastianspicker/t150-macos-updater/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![macOS 14+ on Apple Silicon](https://img.shields.io/badge/macOS-14%2B%20%C2%B7%20Apple%20Silicon-lightgrey.svg)

> **Archived proof of concept.** This repository is no longer maintained and is provided "as is", without warranty or support. It shows that the Thrustmaster T150 firmware can be updated natively on macOS with open-source software, instead of needing the Windows-only vendor tool, and includes a build that removed the ACC stutter on PS5 on one tester's wheel. **Alternatives:** [Thrustmaster T150 support page](https://support.thrustmaster.com/en/product/t150ffb-en/), [Thrustmaster firmware update guide](https://support.thrustmaster.com/en/kb/1826-en/). See [Alternatives](#alternatives).

A native Mac app that updates the firmware of a Thrustmaster T150 racing wheel
over USB. You download the official Thrustmaster installer yourself. The app
reads the firmware out of it without running it, so the update needs no Windows,
Wine or virtual machine. Only if an update is interrupted while it writes does the
official way back need a Windows PC.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Resources/screenshot-review-dark.png">
  <img src="Resources/screenshot-review-light.png" alt="The review step: a panel on the left shows the wheel's memory as a ring of 16 blocks, the wheel, Mac power and the backups. On the right is what will be installed, how it was tested, and the Install button." width="760">
</picture>

> _Claude was used to polish and proof-read the code and documentation of this repository._

## Scope and legal basis

This is independent interoperability and repair work on the owner's own
Thrustmaster T150, not a vendor-supported product. The firmware is read from the
official installer you download; it is not redistributed here. Reverse
engineering for interoperability is lawful in the EU under Article 6 of Software
Directive 2009/24/EC and § 69e UrhG, and the project works on the owner's own
wheel with the stock image and recovery path kept. The V5 bootloader and the
console authentication exchange are never changed.

The full in-scope and out-of-scope list, the legal basis in more detail, and the
risk and recovery rules are in [docs/SCOPE.md](docs/SCOPE.md).

<details>
<summary>Status and limitations</summary>

**Project status: archived proof of concept.** This repository shows that the
Thrustmaster T150 firmware can be updated natively on macOS with open-source
software, instead of needing the Windows-only vendor tool, and includes a build that
removed the ACC stutter on PS5 on one tester's wheel. It is no longer maintained and is provided "as is",
without warranty or support. Support is restricted to the documented T150 bootloader,
installer and firmware; the reported PS5 stutter improvement comes from one tester,
rather than broad hardware qualification (the "sibling mimic + T300 features"
build). "V35 + fixes" is a separate build: it was tested in an emulator but never
installed on a wheel by itself, so it is not hardware-verified. The current source
has not been run on a wheel either. Review and test before reuse; responsibility for
any adaptation and use lies with you.

**Disclaimer.** This project is not endorsed or supported by Thrustmaster.
Firmware changes can leave a wheel unusable and may affect warranty
coverage. Read the existing disclaimer and recovery guide, validate your
exact device, preserve backups, and take responsibility for any update you
perform.

</details>

It can also install a modified V35 build reported to remove whole-game stutter
in Assetto Corsa Competizione on the PS5 on one tester's T150
(see [below](#the-acc-ps5-stutter)).

The app checks and prepares files before the separate, explicitly confirmed
update step. Building the app does not update a wheel.

```mermaid
flowchart LR
    A[Official installer you supply] --> B[Extract and check pinned firmware]
    B --> C[Save backups and review]
    C --> D[Confirm the wheel update]
    D --> E[Verify the result]
```

## What it supports

- **Wheel:** Thrustmaster T150 with the V5 bootloader
- **Installer:** `2026_TTRS_2.exe` from Thrustmaster's T150 support page, which
  contains firmware V35
- **Mac:** Apple Silicon, macOS 14 or later (tested on macOS 27)

Other installers, bootloaders and wheel models are refused, and so is a wheel with
newer firmware than V35. Older firmware is updated, but only V5 and V35 have been
tried as starting points. A future Thrustmaster release needs a new version of this
app. Renaming a newer installer won't get it accepted.

## How to use it

1. Get the app. There is no published download yet, so
   [build it from source](#build-from-source). The build is ad-hoc signed and not
   notarized. If you copy it to another Mac, Gatekeeper blocks it until you allow
   it in System Settings.
2. Download `2026_TTRS_2.exe` with the app's **Download…** button, or from the
   **Drivers** section of the
   [official T150 support page](https://support.thrustmaster.com/en/product/t150ffb-en/).
   Don't run it.
3. Follow the six steps in the app: choose the installer, choose the firmware, put
   the wheel into recovery mode, save two backups, review, install.
4. Keep the Mac on its charger, the wheel powered, and the USB cable connected until
   the app says it is done. Keep hands and objects clear of the wheel: it
   turns by itself after the restart.

Read the [user guide](docs/USER_GUIDE.md) before your first update. It also
covers recovery if something goes wrong.

## Firmware builds

Besides the official V35, the app offers six modified builds, made on your Mac
from the official image:

| Build in the app | Purpose |
| --- | --- |
| Official V35 | Thrustmaster's firmware, unchanged |
| **PS5 stutter fix** | Reported to fix ACC PS5 stutter on one tester's T150. Experimental. |
| V35 + fixes | Fixes six firmware defects, such as a settings log overflow that eventually locks up the wheel and missing bounds checks on USB commands. Tested in an emulator only. |
| Four more test builds | Earlier and alternative attempts at the stutter, kept for completeness. Collapsed in the app. |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="Resources/screenshot-choose-dark.png">
  <img src="Resources/screenshot-choose-light.png" alt="The step for choosing the firmware: every build has one line on what it is for and one on how it was tested." width="760">
</picture>

Each build is checked against a pinned SHA-256 before anything is written.
The updater excludes the bootloader region from writes. Reverting to official
firmware still requires a supported wheel that can enter programming mode;
this is not a guarantee of recovery from every failure. [FIRMWARE_BUILDS.md](docs/FIRMWARE_BUILDS.md) lists what each build
changes and why.

## The ACC PS5 stutter

With a T150, the native PS5 version of Assetto Corsa Competizione stutters. It
gets worse with stronger force feedback and with wheel movement. The PS4 version
of the game on the same console is fine, and the official firmware doesn't help.

**The "PS5 stutter fix" build fixed it on a tester's T150.** Its full name is
"V35 + sibling mimic + T300 features + recorder".
They drove several ACC races on the PS5 without stutter, with the wheel fully
working. That is one owner's result, not a controlled measurement, and other games
and hardware revisions are untested.

Why it probably works, in short:

- The T300 RS and T248 are Thrustmaster's other PlayStation wheels. All three
  look the same to the console and send the same input stream, so the stream is
  not the problem. An earlier build that changed it didn't help.
- The T150 differs when the console asks it something. It sends 15-byte vendor
  replies where the others send 64 bytes, reports different capability bytes,
  and rejects feature report 0x49, which a T300 answers.
- The working build gives the T300's answers, in PlayStation mode only. The
  input stream stays the official one, and the force-feedback fixes are the same
  as in the build that didn't help. So the PS5 version of ACC most likely asks
  one of these questions while it runs and trips over the T150's original
  answer. ACC's console patch 1.9.1 (2023) had already fixed a "T150 causes the
  title to freeze intermittently" bug, so the game had T150-specific code
  that could block.

Whether the 64-byte replies or the feature reports are the decisive part is
still open. The full reasoning is in
[FIRMWARE_BUILDS.md](docs/FIRMWARE_BUILDS.md#the-acc-ps5-stutter).

## Safety measures

- The installer is identified by the SHA-256 of the whole file before it is
  parsed. It is unpacked into a private folder, and only the firmware is kept. The
  firmware must match the app's catalog.
- The native engine checks the firmware and the bootloader again on its own.
- Before writing, it reads the complete flash twice and saves both backups in a
  private session folder. It reads once more just before writing to make sure
  nothing changed.
- It never writes the first 8 KiB (the bootloader) and writes only the 4 KiB
  application sectors that differ.
- It verifies the complete flash before it restarts the wheel, then checks that
  the wheel reports the new version.
- Locks stop two operations from running at once. A failed write is never
  retried on its own. After a write or a backup that broke off, the engine goes on
  only when the wheel was reconnected.
- After a problem the app says what is known about the wheel's memory: unchanged,
  not proven, or completely checked. The engine reports this, the app does not guess.

Writing flash is not atomic. If USB or power drops during the write, the wheel
can be left with partly written firmware. The bootloader survives in that case,
so Thrustmaster's own recovery procedure should still work. It needs a Windows PC,
and it has not been tested after a real interruption.

## What has been tested

- **Official V35:** one T150 updated from V5 to V35 with the native engine. The
  full readback matched, the bootloader was unchanged, and the wheel calibrated
  normally.
- **PS5 stutter fix:** a second T150 updated with the packaged app to the
  "sibling mimic + T300 features" build. The app verified the image and the
  restart, and the stutter was gone in ACC on the PS5.
- **Offline:** the engine's built-in self-test and the maintainer's offline test
  suite (97 simulated update workflows and the complete flow of the app) pass for
  the current source. All six modified builds were rebuilt from the real stock
  firmware and matched their pinned hashes.

Not tested: the current source on a real wheel (the runs above used earlier
versions), other starting versions, downgrades, power loss during an update,
Intel Macs, and games or force feedback on macOS. Details are in the
[validation record](docs/VALIDATION.md).

## Build from source

You need Apple's command line developer tools with Swift 6 or newer
(`xcode-select --install`), CMake 3.21 or newer (`brew install cmake`, or the
installer from [cmake.org](https://cmake.org/download/)), and an internet connection
for the first build, which downloads a pinned copy of Unshield.

```sh
git clone https://github.com/sebastianspicker/t150-macos-updater.git
cd t150-macos-updater
./script/build_and_run.sh
```

This builds and checks the app and opens it. It ends up in
`dist/T150 Firmware Updater.app`, with a zip next to it. Use
`./script/package_app.sh` to build without opening. Neither touches the wheel.

More in [DEVELOPMENT.md](docs/DEVELOPMENT.md). How the app, the USB engine
and the session files fit together, with diagrams, is in
[ARCHITECTURE.md](docs/ARCHITECTURE.md). Changes per version are in the
[changelog](CHANGELOG.md).

## Contributing

This repository is archived and no longer accepts issues or pull requests; see
[ARCHIVE.md](ARCHIVE.md). The [project scope](docs/SCOPE.md) and
[CONTRIBUTING.md](CONTRIBUTING.md) describe how it was maintained. Security
problems are covered in [SECURITY.md](SECURITY.md).

General build CI runs automatically only for Dependabot-authored pull requests
and can be dispatched manually. The separate CodeQL workflow scans Swift and
native C on its own security triggers. These workflows do not publish releases
or update a wheel.

## Alternatives

These are the official routes for the T150. They need Windows.

| Project | What it is | Type | Link |
|---------|------------|------|------|
| Thrustmaster T150 support page | Official drivers and firmware for the T150 (Windows) | official | [Thrustmaster](https://support.thrustmaster.com/en/product/t150ffb-en/) |
| Thrustmaster firmware update guide | Official Windows firmware updater procedure | official | [Thrustmaster](https://support.thrustmaster.com/en/kb/1826-en/) |

## Thanks

Many thanks to [Philipp](https://www.knick-in-der-optik.de/) for testing the
firmware builds on a real T150 and PS5. Philipp's races in ACC are what showed
that the PS5 stutter fix works.

## Disclaimer

This software is provided "as is", without warranty of any kind, as stated in
the [license](LICENSE). The authors are not liable for any damage, data loss,
bricked hardware, voided warranty, or other harm that results from using it,
including from installing official or modified firmware.

Updating firmware is risky. Modified firmware is not tested or approved by
Thrustmaster. Only use this app if you accept that your wheel may stop working
and that you may have to recover it yourself.

This project is not affiliated with Thrustmaster, Guillemot Corporation, Sony
Interactive Entertainment, Kunos Simulazioni or 505 Games. Thrustmaster, T150,
T300 RS, T248, PlayStation, PS4, PS5, DualShock and Assetto Corsa Competizione
are trademarks of their respective owners. They are used only to name the
products this software works with.

## License

The source code of this project is licensed under the [MIT License](LICENSE).

The MIT License covers only this project's own work. It does not cover
Thrustmaster's firmware, installer or driver, none of which are included here.
The patch tables in `Native/policy.inc` contain short fragments of the original
V35 firmware bytes, which the engine compares before it changes anything. Those
fragments remain Thrustmaster's property and are included only so the app can
check that it is patching the right firmware.

The bundled Unshield and its MD5 code have their own licenses; see
[THIRD_PARTY.md](docs/THIRD_PARTY.md).
