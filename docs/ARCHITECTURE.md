# Architecture

This page explains how the updater works inside: what runs where, what happens
when you import an installer and update a wheel, what goes over USB, where files
are kept, and how the app is built. For using the app, read the
[user guide](USER_GUIDE.md). For build commands and the target profile rules,
read [DEVELOPMENT.md](DEVELOPMENT.md).

## In one paragraph

The app is a SwiftUI program (`T150Updater`) with a small library (`T150Core`)
that reads the official Thrustmaster installer as plain data and decodes the
firmware from it. It never talks to USB itself. Everything that touches the
wheel happens in a separate C program, `t150-engine`, which the app starts once
per step (`status`, `prepare`, `apply`, `finish`) and which reports back through
a JSON result file. A second bundled tool, `unshield`, unpacks the installer's
cabinet. Both tools ship inside the app bundle, and all state lives in private
session folders on disk.

## System overview

What runs where, and how the parts talk to each other.

```mermaid
flowchart LR
  user((User))
  subgraph app [T150Updater process]
    ui[Screens]
    model[UpdateModel]
    importer[InstallerImporter]
    client[EngineClient]
  end
  subgraph tools [Bundled tools, one process per call]
    unshield[unshield]
    engine[t150-engine]
  end
  disk[("Sessions folder")]
  wheel[[T150 wheel]]
  user -->|clicks| ui
  ui -->|actions| model
  model -->|"inspect(installer)"| importer
  importer -->|"x data1.cab"| unshield
  model -->|"run(operation)"| client
  client -->|"argv + --result"| engine
  engine -->|"IOKit USB"| wheel
  engine -->|"result JSON, backups"| disk
  importer -->|"decoded TMF, receipt"| disk
  classDef focus fill:#fde68a,stroke:#b45309,color:#1f2937
  class engine focus
```

`UpdateModel` is the only place with app state. It walks the user through the
stages in `UpdateStage` and decides what to call next. `InstallerImporter` and
the decoder run inside the app process but never touch USB. `t150-engine` is
the only code that opens the wheel, and it checks everything again on its own:
the decoded firmware hash, the bootloader, the target profile and the backups.
The app does not trust its own checks to protect the wheel; the engine does
not trust the app.

`UpdateModel` reaches the importer, the engine, the power state and the support folder
only through `UpdateServices`. Tests replace those four and drive the complete flow
without a wheel, a process or an installer.

The two sides only share files. `EngineClient` passes paths on the command line,
the engine writes a fresh `*-result.json` into the session folder, and the app
decodes it into `EngineResult`. Tool output goes to a private log file, not a
pipe ([ChildProcess.swift](../Sources/T150Core/ChildProcess.swift)).

Where in the code:

- [Sources/T150Updater/App/T150UpdaterApp.swift](../Sources/T150Updater/App/T150UpdaterApp.swift): app entry, refuses to quit or close while busy
- [Sources/T150Updater/Services/UpdateModel.swift](../Sources/T150Updater/Services/UpdateModel.swift): the flow, every gate and every engine call
- [Sources/T150Core/WheelCheck.swift](../Sources/T150Core/WheelCheck.swift): what a `status` answer means for the next step
- [Sources/T150Updater/Services/EngineClient.swift](../Sources/T150Updater/Services/EngineClient.swift): finds bundled tools, runs the engine, checks the result
- [Native/t150_engine.c](../Native/t150_engine.c): command line, locks, the four operations

## How it runs

| Piece | Runs as | Started by | Talks over |
| --- | --- | --- | --- |
| `T150Updater` | the app, one instance (`gui.lock`) | the user | SwiftUI, files |
| `unshield` | short child process, 120 s timeout | `InstallerImporter` | argv, log file |
| `t150-engine` | short child process, never killed by the app | `EngineClient` | argv, result JSON, IOKit USB |

The engine takes a per user lock at `/private/tmp/t150-native-engine-<uid>.lock`,
so only one engine operation can run at a time. During a write and
during every complete read, the file also names the USB session of the wheel. If that step breaks
off, the note stays, and the engine refuses to go on (`reconnect_required`) until the wheel
was reconnected: leftovers in the bootloader could disturb the next write. During `prepare`, `apply` and
`finish` it also holds a macOS sleep assertion, and `apply` refuses to start
without AC power. The app launches tools only from
`T150 Firmware Updater.app/Contents/Resources/Tools` by absolute path, with a
fixed `PATH`.

The wheel shows up under one of three USB product ids. `0xb676` is the
bootloader (recovery mode). `0xb677` is normal mode and answers a version read.
`0xb65d` is also the normal firmware, before a host has set it up; it reports
no version. `status` works with all three; `prepare`, `apply` and `finish` only
work in recovery mode. More than one Thrustmaster device at once is refused.

The engine is one C file: [t150_engine.c](../Native/t150_engine.c) includes
`transport.inc`, `storage.inc`, `policy.inc` and `device.inc`, in that order, and
is compiled by [Native/build.sh](../Native/build.sh). The USB functions it calls
sit in one table (`EngineIO`), which offline tests swap at compile time. No
command line option, file or environment variable changes that table.

Where in the code:

- [Native/transport.inc](../Native/transport.inc): USB pipes, full flash reads, page planning (`make_runs`), writes (`program_runs`)
- [Native/device.inc](../Native/device.inc): finding the wheel, `probe_status`, `bind_bootloader`, `restart_and_confirm`
- [Native/storage.inc](../Native/storage.inc): private session files, the engine lock, result JSON (`emit_result`)
- [Sources/T150Core/PrivateFiles.swift](../Sources/T150Core/PrivateFiles.swift): `0700` folders, write once files, `InstanceLock`

## Importing the installer

What happens when you click **Choose Installer…**. No USB request is sent until the
build was chosen as well.

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant model as UpdateModel
  participant imp as InstallerImporter
  participant un as unshield
  participant eng as t150-engine
  participant disk as Session folder
  U->>model: Choose installer (.exe)
  model->>imp: inspect(installer, session)
  imp->>imp: SHA-256 must match FirmwareProfile
  imp->>un: x data1.cab
  un-->>imp: payload files
  imp->>imp: FirmwareDecoder.decode
  imp->>disk: imported-decoded.tmf, import-receipt.json
  imp-->>model: ImportedFirmware
  U->>model: Choose the build
  model->>eng: status
  eng-->>model: device pid, version
  model-->>U: recovery mode or backups
```

Step 3 is the gate: `FirmwareProfile.identify` accepts only the installer whose
whole file hash is pinned, before any parsing. `InstallerContainer` in
[BinaryReader.swift](../Sources/T150Core/BinaryReader.swift) then pulls the
cabinets out of the installer's PE overlay. After `unshield` (step 4), the
decoder (step 6) checks the wrapped TMF and the driver against their pinned
hashes, decodes the TMF into the plain image, and requires the pinned decoded
hash. The temporary
`Import` folder with the cabinets and vendor files is deleted; only the decoded
image and a receipt stay (step 7). After the build was chosen (step 9), step 10 reads the
wheel's mode and version, and `WheelCheck` decides what the user is asked to do next. A file
that is refused in step 3 leaves no session folder behind.

Where in the code:

- [Sources/T150Core/InstallerImporter.swift](../Sources/T150Core/InstallerImporter.swift): `inspect`
- [Sources/T150Core/FirmwareProfile.swift](../Sources/T150Core/FirmwareProfile.swift): pinned hashes, `FirmwareTarget` catalog, `identify`
- [Sources/T150Core/FirmwareDecoder.swift](../Sources/T150Core/FirmwareDecoder.swift): `decode`
- `UpdateModel.importInstaller`, `UpdateModel.confirmBuild` and `UpdateModel.checkWheel`

## Updating the wheel

What happens from **Save Backups** to the result. Each engine call is a new
process working in the same `Update-<uuid>` folder.

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant model as UpdateModel
  participant eng as t150-engine
  participant disk as Update folder
  participant wheel as T150 bootloader
  U->>model: Save Backups
  model->>eng: prepare --firmware --profile
  eng->>wheel: read full flash twice
  eng->>disk: backup-a, backup-b, target, manifest
  eng-->>model: plan (pages to write)
  U->>model: Install, then confirm
  model->>eng: apply --confirm-program
  eng->>wheel: fresh read, must equal backups
  eng->>disk: apply-started
  eng->>wheel: write changed pages
  eng->>wheel: read back all 64 KiB
  eng->>disk: readback.bin, applied
  eng-->>model: applied
  model->>eng: finish --confirm-restart
  eng->>wheel: verify again, then restart once
  wheel-->>eng: normal mode, target version
  eng-->>model: finished
```

In `prepare` (steps 2 to 5) the engine checks the decoded firmware hash and the
selected profile, reads the whole flash twice and requires both reads to match.
`construct_target` in [policy.inc](../Native/policy.inc) builds the target image
from the decoded firmware plus the profile's byte patches and checks it against
the profile's pinned SHA-256. `make_runs` compares backup and target and lists
the 4 KiB pages from `0x2000` up that differ, merged into runs, so the
bootloader below `0x2000` is never in the plan. If the wheel already
holds the exact target, `prepare` stops with `already_current`.

`apply` (steps 7 to 13) reloads and rechecks every session file, reads the flash
a third time to make sure nothing changed, and writes the `apply-started` marker
before the first programming command. After writing it reads all 64 KiB back and
compares them to the target. `finish` (steps 14 to 17) verifies the flash once
more, records `restart-started`, sends one reset, and waits up to 20 seconds for
the wheel to come back in normal mode with the target version.

The app checks every result: the result must name the same operation and the
selected profile, and `finish` must report product `0xb677` and the target
version. "Verified" for any other profile counts as unproven.

While `apply` runs, the app reads its log to show the phase: comparing, writing area
n of m, checking. It never shows a percentage, because the engine reports none.

Going back from the review to choose another build discards the prepared attempt.
The folder stays on disk, but the update needs new acknowledgements, a new checklist
and new backups, and it refuses backups that were prepared for another build.

### When an update stops

Every engine result has a field `flash` that says what is known about the wheel's
memory:

| `flash` | Meaning |
| --- | --- |
| `unchanged` | this call sent no programming command |
| `uncertain` | a write was attempted, or the last read did not match the target |
| `verified` | the last complete read matched the target |
| `unknown` | the call stopped before it could tell, for example `finish` without a valid session |

If any step fails, `UpdateOutcome.after` decides from this field. Only without a
readable result do the marker files in the update folder decide:

| Evidence | `UpdateOutcome` | What the app tells the user |
| --- | --- | --- |
| `unchanged`, the tool never started, or no result and no `apply-started` | `notWritten` | nothing was written; save new backups to try again |
| `uncertain`, or no result and `apply-started` without `applied`, or the folder is gone | `writeMayHaveStarted` | the update did not finish; the way back needs a Windows PC |
| `verified`; `finish` reports no reset, or gave no result and there is no `restart-started` | `verifiedNotRestarted` | the new image is in flash, only the restart is missing |
| `verified`; `finish` reports the reset, or gave no result but `restart-started` exists | `verifiedRestartSent` | the reset was sent, but not confirmed |

In both "verified" cases the screen offers **Check the Wheel**. It runs `status` and
accepts product `0xb677` with the target version. It also accepts `0xb65d`, which is
how a wheel starts when it was plugged into a Mac again: that is the normal firmware,
it just does not report its version, and the complete flash was compared before.
A wheel in recovery mode whose version is gone leads to the screen for an update that did
not finish. Anything else keeps the user on this screen. The app never offers to write
again from these states.

At the next start the app looks for the update folder whose `apply-started` is newest.
If that update never finished, it says so and links to the matching help page.

Where in the code:

- [Native/t150_engine.c](../Native/t150_engine.c): `prepare_operation`, `apply_operation`, `finish_operation`
- [Native/policy.inc](../Native/policy.inc): profile table, `construct_target`, `load_session`, manifest
- [Sources/T150Core/UpdateOutcome.swift](../Sources/T150Core/UpdateOutcome.swift): the four outcomes, the markers, unfinished updates
- [Sources/T150Core/UpdateProgress.swift](../Sources/T150Core/UpdateProgress.swift): the phase, read from the engine's log
- `UpdateModel.saveBackups`, `UpdateModel.update` and `UpdateModel.checkWheel`

## What goes over USB

The messages behind steps 3, 8, 10, 11 and 15 above, as the engine sends them.
`40/47` means request type `0x40`, request `0x47`.

```mermaid
sequenceDiagram
  autonumber
  participant eng as t150-engine
  participant boot as Bootloader b676
  participant fw as Wheel firmware
  eng->>boot: c0/02 and c0/03 version reads
  eng->>boot: read configuration descriptor
  eng->>boot: 40/47 start flash read
  loop 2048 blocks
    boot--)eng: tag 3 frame, address and 32 bytes
  end
  loop each run of changed pages
    eng->>boot: 40/0d run start address
    eng->>boot: bulk OUT, the run's bytes
    boot--)eng: tag 4 frames, checked against target
    eng->>boot: 40/01 write-disable
  end
  eng->>boot: 40/24 restart, sent once
  fw--)eng: re-enumerates as b65d or b677
  opt comes back as b65d
    eng->>fw: 41/53 normal-mode setup, sent once
  end
  eng->>fw: c1/56 version read
```

Every open of the bootloader (steps 1 and 2) requires bootloader version 5,
the expected application version and a byte-exact configuration descriptor with
one interrupt IN and one bulk OUT endpoint. Only then does any other request go
out. A flash read (steps 3 and 4) is complete only when each of the 2048 blocks of
32 bytes has arrived exactly once, or repeated with the same bytes, within 10
seconds. The engine reads the flash this way twice in `prepare`, twice in `apply`
(before writing and for the readback) and once in `finish`. The readback and the read
in `finish` are repeated once if the transfer itself failed. A complete read with
other bytes is a contradiction and is never repeated.

An application version of `0xffff` or `0` means that the last page is erased, so an
earlier write broke off. The engine refuses such a wheel (`application_incomplete`).

Programming (steps 5 to 8) runs once per run of changed pages from `make_runs`.
The write-disable in step 8 is sent after every run, even when the setup or the
transfer failed, and the first failure stops everything without a retry. During
the transfer the bootloader sends progress frames, and the engine compares each
one with the target bytes it covers.

For the restart (steps 9 to 12) the engine sends one reset. If the wheel comes
back as `0xb65d`, it checks the model and sends one setup request so the firmware
switches to `0xb677`. The update is confirmed only by a successful version read
that returns the target version.

Where in the code:

- [Native/transport.inc](../Native/transport.inc): `open_bootloader`, `versions_match`, `descriptor_matches`, `capture_image`, `accept_packet`, `program_runs`
- [Native/device.inc](../Native/device.inc): `probe_status`, `model_matches`, `normal_version`, `restart_and_confirm`

## Session states

What a single update folder can go through. The engine creates every file with
exclusive create and never overwrites one, so the files on disk are the state.

```mermaid
stateDiagram-v2
  [*] --> Prepared: prepare writes backups, target, manifest
  Prepared --> WriteStarted: apply writes apply-started
  WriteStarted --> Applied: readback matches, applied
  WriteStarted --> Stopped: write or readback failed
  Applied --> RestartStarted: finish writes restart-started
  Applied --> CheckWheel: finish stopped before the reset
  RestartStarted --> Finished: normal mode confirmed, finished
  RestartStarted --> CheckWheel: no confirmation in time
  Finished --> [*]
```

`CheckWheel` is not a file. It is the app screen from
[When an update stops](#when-an-update-stops), where **Check the Wheel** reads the
wheel's status instead of touching the folder again.

There is no way back to an earlier state in the same folder. `apply` refuses a
folder that already has `apply-started`, and `finish` refuses one with
`restart-started`, so a failed or uncertain write is never retried
automatically. A new attempt needs new backups in a new folder, which the app
creates on every **Save Backups**. Stopping before `apply-started` is safe: no
programming command was sent.

## Where data lives

Everything is under `~/Library/Application Support/T150 Firmware Updater`, in
folders with mode `0700` and files with mode `0600`.

| Path | Written by | Holds |
| --- | --- | --- |
| `gui.lock` | app | single instance lock |
| `dismissed-Update-<uuid>` | app | empty; this update is not shown as unfinished any more |
| `Sessions/<uuid>/` | app | one folder per chosen installer |
| `Sessions/<uuid>/imported-decoded.tmf` | `InstallerImporter` | decoded official firmware |
| `Sessions/<uuid>/import-receipt.json` | `InstallerImporter` | profile, hashes, time |
| `Sessions/<uuid>/import.log`, `status-*` | app, engine | extraction log, status results |
| `Sessions/<uuid>/Update-<uuid>/` | app, engine | one folder per backup attempt |
| `Update-<uuid>/firmware.tmf` | engine | copy of the decoded firmware the plan was built from |
| `Update-<uuid>/backup-a.bin`, `backup-b.bin` | engine | two full 64 KiB flash reads |
| `Update-<uuid>/target.bin`, `manifest.*` | engine | target image and the prepared plan |
| `Update-<uuid>/before-apply.bin`, `before-restart.bin` | engine | the fresh reads just before writing and before the reset |
| `Update-<uuid>/readback.bin`, markers | engine | post write read and the state files above |
| `Update-<uuid>/*.log`, `*-result.json` | engine, app | per operation logs and results |

**Show All Backups** in the Help menu opens the `Sessions` folder. Nothing
is deleted automatically after an update, so the backups stay available for
recovery. The only thing the app ever removes from a session is the temporary `Import`
folder: after the import, or at the next start if the app was killed during it
([LeftoverImports.swift](../Sources/T150Core/LeftoverImports.swift)).

## Build and release

How the app bundle is made. CI runs the same script.

```mermaid
flowchart LR
  icon["make_icon.sh"] -.->|"AppIcon.icns (committed)"| pkg
  pkg["package_app.sh"] --> un["build_unshield.sh"]
  pkg --> nat["Native/build.sh"]
  pkg --> swift["swift build -c release"]
  un -->|unshield| stage[Staged .app]
  nat -->|t150-engine| stage
  swift -->|T150Updater| stage
  stage -->|"strip, ad-hoc codesign"| audit["audit_bundle.sh"]
  audit -->|"passes"| dist["dist/ .app and .zip"]
  classDef focus fill:#fde68a,stroke:#b45309,color:#1f2937
  class audit focus
```

`package_app.sh` first makes sure no updater is running and holds the same
locks the app and engine use, so a build can't replace an app that is updating
a wheel. `build_unshield.sh` downloads a hash pinned Unshield source and builds
it without OpenSSL. The bundle is assembled in a staging folder, signed inside
out, and checked by `audit_bundle.sh`, which also runs the engine's offline
`self-test`. Only then does it replace `dist/T150 Firmware Updater.app` and
write the zip. `T150SourceRevision` in the Info.plist names the commit the bundle was
built from, with `-modified` if the checkout had changes. The icon is generated separately and committed.

On GitHub, `ci.yml` runs `package_app.sh` on a macOS runner for Dependabot pull
requests or by manual start, and `security.yml` runs CodeQL on Swift and C.
Neither publishes a release; there is no notarized download.

Where in the code:

- [script/package_app.sh](../script/package_app.sh), [script/audit_bundle.sh](../script/audit_bundle.sh), [script/build_unshield.sh](../script/build_unshield.sh), [Native/build.sh](../Native/build.sh)
- [.github/workflows/ci.yml](../.github/workflows/ci.yml), [.github/workflows/security.yml](../.github/workflows/security.yml)

## Code map

In the order a newcomer would read it.

| Path | Responsibility |
| --- | --- |
| [Sources/T150Updater/App/T150UpdaterApp.swift](../Sources/T150Updater/App/T150UpdaterApp.swift) | app entry, menu, quit and close guards |
| [Sources/T150Updater/Models/UpdateState.swift](../Sources/T150Updater/Models/UpdateState.swift) | steps, endings, and the words for every refusal |
| [Sources/T150Updater/Models/EngineResult.swift](../Sources/T150Updater/Models/EngineResult.swift) | engine result JSON |
| [Sources/T150Updater/Services/UpdateModel.swift](../Sources/T150Updater/Services/UpdateModel.swift) | the whole update flow and its gates |
| [Sources/T150Updater/Services/UpdateServices.swift](../Sources/T150Updater/Services/UpdateServices.swift) | what the flow needs from outside, replaceable in tests |
| [Sources/T150Updater/Services/EngineClient.swift](../Sources/T150Updater/Services/EngineClient.swift) | running bundled tools |
| [Sources/T150Updater/Services/PowerState.swift](../Sources/T150Updater/Services/PowerState.swift) | AC power check |
| [Sources/T150Updater/Views/](../Sources/T150Updater/Views/) | `ContentView` (window, footer, titles), one file per group of screens, `StatusPanel` and `SectorRing` (left panel), `Theme` (colours and type) |
| [Sources/T150Core/FirmwareProfile.swift](../Sources/T150Core/FirmwareProfile.swift) | pinned installer and firmware, build catalog, errors |
| [Sources/T150Core/InstallerImporter.swift](../Sources/T150Core/InstallerImporter.swift) | installer to decoded firmware |
| [Sources/T150Core/LeftoverImports.swift](../Sources/T150Core/LeftoverImports.swift) | what an interrupted import left behind, and the rule for removing it |
| [Sources/T150Core/BinaryReader.swift](../Sources/T150Core/BinaryReader.swift) | PE overlay and cabinet reader |
| [Sources/T150Core/FirmwareDecoder.swift](../Sources/T150Core/FirmwareDecoder.swift) | TMF decoding |
| [Sources/T150Core/ChildProcess.swift](../Sources/T150Core/ChildProcess.swift), [PrivateFiles.swift](../Sources/T150Core/PrivateFiles.swift) | child processes, private files, locks |
| [Sources/T150Core/UpdateOutcome.swift](../Sources/T150Core/UpdateOutcome.swift) | which message the app shows after a stopped update |
| [Sources/T150Core/WheelCheck.swift](../Sources/T150Core/WheelCheck.swift), [UpdateProgress.swift](../Sources/T150Core/UpdateProgress.swift) | meaning of a wheel check, phase of a running update |
| [Native/t150_engine.c](../Native/t150_engine.c) | engine entry and the four operations |
| [Native/policy.inc](../Native/policy.inc) | target profiles, patch tables, image checks |
| [Native/transport.inc](../Native/transport.inc), [Native/device.inc](../Native/device.inc) | USB reads, writes and restart |
| [Native/storage.inc](../Native/storage.inc) | session files and result JSON |
| [script/](../script/) | build, package, audit, icon and profile tools |
