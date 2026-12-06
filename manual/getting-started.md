# Getting started

## Install

You need an Apple Silicon Mac with macOS 15 or newer and about 15 GB free.

1. Download the latest `.dmg` from [Releases](https://github.com/AaryanSinghChauhan09/SigmaOS-mac-vm/releases).
2. Drag **Try SigmaOS** to **Applications** and open it.
3. Choose **Launch SigmaOS**.

The first launch downloads the SigmaOS image (about 3 GB). An interrupted download resumes where it stopped. The launcher then verifies and unpacks the image, and shows each step and its progress.

On first boot, SigmaOS's setup asks for your account, keyboard and time zone. **Same as macOS** is preselected for the time zone, and the language follows the Mac's.

## The launcher

The launcher opens every time you open the app. It holds the VM's settings: resources, sharing, network, permissions and display.

- **Skip launcher** starts SigmaOS straight away with your saved settings. To see the launcher again, hold **Option** while opening the app.
- **Inside SigmaOS,** open the same settings with **Setup → Try SigmaOS Settings**. Most changes apply at the next launch; **Restart SigmaOS** applies them now. Save your work first.
- **Shut Down** from the settings gives you **Manage VMs**, where you can move, switch or delete a VM.

Restarting from inside SigmaOS reboots it in the app. Shutting down SigmaOS closes the app.

After an update, the launcher shows once what changed, with switches for the new settings.

## Full screen or a window

**Immersive** is on by default: SigmaOS opens full screen and hides the Mac's menu bar and Dock. Turn it off to use a resizable window. Either way, SigmaOS follows the window's size and the display's scaling.

**All Displays**, off by default, puts SigmaOS on every display connected to the Mac in Immersive mode, arranged as in System Settings. It's in **Startup** and in **Quick Settings**, under Immersive. See [SigmaOS on a Mac](sigmaos-on-a-mac.md#display-power-and-time).

## Permissions

All of these are optional. SigmaOS starts without any of them.

| Permission | What it's for |
| --- | --- |
| Accessibility | Lets Command shortcuts that macOS would take, such as Command-Space, reach SigmaOS |
| Microphone | Lets SigmaOS apps record. The Mac's microphone turns on only while one is recording |
| Camera | Shows the Mac's camera to SigmaOS. It turns on only while an app is using it |
| Networking helper | Needed only for bridged networking. You approve it once in System Settings |
