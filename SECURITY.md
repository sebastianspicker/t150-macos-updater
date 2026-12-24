# Security

> **This repository is archived.** It no longer accepts issues, pull requests or security reports, and no fixes will be released. You are welcome to fork it; see [ARCHIVE.md](ARCHIVE.md).

This app writes firmware to a USB device, so a bug in its checks can damage hardware.

## Scope

This repository covers interoperability and repair work on the owner's own
Thrustmaster T150. It does not target other people's wheels, redistribute
Thrustmaster's installer or firmware, bypass console authentication, or modify
games. See [docs/SCOPE.md](docs/SCOPE.md).

## Risk classes

| Class | Meaning |
|---|---|
| `read-only` | extraction, strings, disassembly, emulator runs; no device contact |
| `flash` | replaces firmware on the owner's wheel; stock image, backups and recovery path recorded |

Every write procedure must name its class and its revert or recovery path.

## What counts as a safety problem

Anything that could make the app:

- write an image that is not one of its pinned builds
- write to the bootloader area (the first 8 KiB)
- run code from the selected installer, or a tool from outside the app bundle
- read or write files outside its own support folder and session folders, except to read
  the installer you chose and to use the engine's lock file in `/private/tmp`

Since the archive no report is handled here. In a maintained fork, report such a problem
privately and not in a public issue. Include the app version, macOS version and the steps
to reproduce.

A firmware update can also fail for reasons that are not security issues, for example a
USB cable or power loss.
