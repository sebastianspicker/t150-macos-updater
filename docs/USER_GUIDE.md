# User guide

Use this app only on a T150 you own, or on a wheel whose owner has asked you to
update it. The app reads the firmware from the official installer; it does not
redistribute it. Scope and legal basis: [SCOPE.md](SCOPE.md).

## Before you start

You need the wheel with its power supply, its USB cable, and a Mac with Apple
Silicon on its charger. Keep the lid open.

**Know where you could borrow a Windows PC.** If power or USB fails while the app
is writing, the wheel can be left with incomplete firmware. This app cannot repair
that. The official way back is Thrustmaster's updater, and it needs Windows. Nobody
has tested that way after a real power cut yet.

- Connect the wheel directly to the Mac if you can. If you need a hub, use one with
  its own power supply.
- Disconnect other racing wheels and other Thrustmaster devices with their own USB
  plug. Quit games, controller tools, Windows VMs and other updaters.
- Mount the wheel firmly and keep its full rotation clear. It turns by itself after
  the restart.

## Step by step

The panel on the left always shows what the app knows about the wheel, the Mac's
power and your backups. The ring is the wheel's memory in 16 blocks. The two solid
blocks at the top start the wheel and are never written.

### 1. Choose the installer

Download `2026_TTRS_2.exe` with **Download…**, or from the **Drivers** section of the
[official support page](https://support.thrustmaster.com/en/product/t150ffb-en/).
It is a Windows program, but you never run it. Then press **Choose Installer…**.

The app checks the whole file, not its name. A changed file, an incomplete download
or a different release is refused. Don't use firmware from other download sites.

### 2. Choose the firmware

| In the app | For whom | Tested |
| --- | --- | --- |
| Official V35 | Everyone who wants Thrustmaster's own firmware | Installed on a real wheel |
| PS5 stutter fix | Stutter in Assetto Corsa Competizione on the PS5 | One tester's wheel, several races |
| V35 + fixes | Official V35 with six defects repaired | In an emulator only |
| Four more test builds | Not needed for the PS5 fix | See [FIRMWARE_BUILDS.md](FIRMWARE_BUILDS.md) |

Everything except Official V35 is modified firmware. The app asks you to confirm
that you know this, and asks a second time for the experimental builds, which
change how the wheel talks to a console.

You can go back and choose another build until the installation starts. If backups
were already saved, the app keeps them on disk but asks for new ones.

### 3. Put the wheel into recovery mode

The app reads and writes the wheel through its recovery mode. Thrustmaster shows it
with photos in the
[official guide (PDF)](https://ts.thrustmaster.com/download/accessories/Manuals/T150/T150_Bootloader_Method.pdf).

1. Leave the wheel's power supply connected. Set the slide switch on the base to
   **PS3**.
2. Unplug the wheel's USB cable from the Mac.
3. Hold **L3** and **R3** on the base, and plug the USB cable in again while you
   hold them.
4. Let go, then press **Check the Wheel**.

In recovery mode the wheel does not turn and its MODE light is off. That is normal.

To leave recovery mode without installing anything, unplug USB and connect it again
without holding L3 or R3. Do that only if no installation was started.

### 4. Save two backups

Tick the four safety points and press **Save Backups**. The app reads the wheel's
whole memory twice and goes on only if both copies are the same. Nothing is written.

If the wheel already holds the build you chose, the app says so and stops here.

### 5. Review

The app shows what is on the wheel, what will be installed and how much of the
memory changes. **Show Backups in Finder** opens the folder with the backups.
**Install…** asks one last time.

### 6. Install

The app reads the memory once more to be sure that nothing changed, writes only
what differs, reads everything back and compares every byte. Only then does it
restart the wheel.

Leave USB, wheel power and the Mac's charger connected, and keep the lid open. You
cannot cancel, quit or close the window while it works. If something fails, the app
stops. It never tries a second time on its own.

### Back to playing

1. Check that the wheel turned once and its MODE light is on.
2. Unplug it from the Mac and set the slide switch back: **PS4** for a PS4 or PS5.
3. Connect it to your console and drive a few laps before a race that matters.

## If something goes wrong

The app always says what it knows about the wheel's memory. There are four cases.

**Nothing was written.** For example, the wheel was unplugged or the Mac lost its
charger before writing began. Follow the message and try again. The app asks for new
backups.

**The update did not finish.** The wheel may hold only part of the new firmware.

1. Leave USB and power connected while you read on. Do not start another update and
   do not restart the wheel to see if it works.
2. Keep the folder with the backups and logs. Do not rename or change anything in it.
3. On a Windows PC, install Thrustmaster's driver package for the T150, put the wheel
   into recovery mode there, and run Thrustmaster's Firmware Update. The
   [official guide (PDF)](https://ts.thrustmaster.com/download/accessories/Manuals/T150/T150_Bootloader_Method.pdf)
   shows each step.
4. If that does not help, contact
   [Thrustmaster support](https://support.thrustmaster.com/en/product/t150ffb-en/).
   Tell them the model, the step where it stopped and what the wheel does now.

The app never writes the first 8 KiB, the part that starts the wheel and offers
recovery mode. That cannot protect against unrelated hardware or power faults. The
app cannot put a backup back on the wheel, and reinstalling it does not repair a
wheel.

**Installed, but the restart is missing or was not confirmed.** The new firmware is
on the wheel and every byte was compared. Wait until the wheel stands still. Unplug
USB and the wheel's power supply, connect both again without holding L3 or R3, let
the wheel turn once, and press **Check the Wheel**. A wheel that was just plugged into
a Mac does not always tell its version. The app then says that it starts normally,
which is enough, because the firmware was checked before. Do not start another update.

**The wheel's firmware is incomplete.** An earlier installation was probably
interrupted. The app cannot repair that. Use Thrustmaster's updater on a Windows PC.

If the app or the Mac stopped during an update, the app shows that update again at the
next start. It may still be running in the background: leave everything connected for two
minutes before you do anything with the wheel.

## Going back to the official firmware

Run the update again and choose **Official V35**. You can switch between all builds in
any direction, as long as the last installation was completed: the wheel must hold
exactly one of the seven builds. The app never installs an older version than the wheel
has, and it cannot repair an interrupted installation.

## PlayStation 5

If Assetto Corsa Competizione (ACC) stutters on your PS5 with a T150, choose **PS5
stutter fix**. On one tester's T150 it removed the stutter: several races on the PS5
ran without it, and the wheel worked fully in the game. That is one owner's result on
one wheel. Nothing was measured, and other games and hardware revisions have not been
tried. Why it probably works is explained in
[FIRMWARE_BUILDS.md](FIRMWARE_BUILDS.md#the-acc-ps5-stutter).

This build also contains a recorder that counts what the console sends. It stays on the
wheel, and nothing reads it out unless someone asks the wheel for it over USB. You don't
need to do anything with it.

## Backups and logs

Every session is saved privately on your Mac. **Show All Backups** in the Help menu
opens the folder `Sessions`. Each attempt has its own folder in there:

```text
~/Library/Application Support/T150 Firmware Updater/Sessions/<session>/Update-<attempt>/
```

- `backup-a.bin` and `backup-b.bin`: the two copies of the wheel's memory
- `readback.bin`: the read after writing, if the update got that far
- `manifest.json`: the update plan and the USB identity of your wheel
- `.log` and `-result.json` files: what each step did

An attempt that failed may not have every file. Don't edit, rename or move files while
the app uses them, and don't put the folder into a cloud-synced place.

**Don't publish this folder.** The `.bin` and `.tmf` files contain Thrustmaster's
firmware. The logs can contain firmware bytes too (lines with `frame_hex`), and the
result files contain your user name. If someone needs a log, copy only the lines around
the problem.

## Going back to an earlier app version

`script/package_app.sh` keeps the build before the last one as
`dist/T150 Firmware Updater.previous.app`. Each new packaging run replaces it, so copy
it somewhere else if you want to keep it. Quit the updater and swap the two apps. This
only changes the Mac app, not the wheel's firmware.
