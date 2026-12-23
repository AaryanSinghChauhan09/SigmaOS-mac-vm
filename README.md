# SigmaOS-mac-vm

  <img src="macos/SigmaOSIcon.svg" width="128" height="128" alt="Try SigmaOS logo">
</p>

<h1 align="center">Try SigmaOS</h1>

<h3 align="center">SigmaOS inside Apple's Ecosystem.</h3>

Try SigmaOS is a Mac app that runs stock SigmaOS in a fast virtual machine deeply integrated with macOS. Use it as your daily driver, or give SigmaOS a try and migrate to a native install. Integrations include Apple's universal clipboard, AirPods, Touch ID, the Retina display, Super shortcuts, Mac clipboard, audio, camera, battery, and a shared folder. The official SigmaOS Mac image is used, so it behaves and updates like any other SigmaOS install.

## Get started

1. Download the latest `.dmg` from [Releases](https://github.com/AaryanSinghChauhan09/SigmaOS-mac-vm/releases).
2. Drag **Try SigmaOS** to **Applications** and open it.
3. Optionally configure permissions for the full experience.
3. Click **Launch SigmaOS**.

The first launch downloads the SigmaOS image (about 3 GB). You need an Apple Silicon Mac with macOS 15 or newer and about 15 GB of free space.

<img width="1920" height="1173" alt="Try SigmaOS on a MacBook Pro" src="https://github.com/user-attachments/assets/44f67c59-ba85-4819-8905-71b188bc02fe" />

## How it works

- **SigmaOS is stock.** The VM runs the official `aarch64` SigmaOS from SigmaOS's own repositories. Try SigmaOS adds one package, `sigmaos-mac-vm`, and changes no file that SigmaOS owns.
- **SigmaOS updates itself.** Run `sigmaos update`, or use **Update → SigmaOS**, whenever you like. Each update takes a snapshot first, so you can roll back from the boot menu.
- **The app updates the Mac integrations.** Each app release brings a newer, local `sigmaos-mac-vm` package, which the VM installs at its next boot.
- **Edge channel for now.** SigmaOS publishes for ARM on `edge` only.

## What you get

- Native CPU speed through Apple's Hypervisor framework, and GPU-accelerated graphics
- A full-screen or windowed desktop that follows your display's resolution, scaling and supports the notch
- Command works as Super. Mac keyboard layouts are mapped correctly
- Two-way clipboard for text and images
- Mac audio output and microphone, with live device switching
- The Mac camera, available to SigmaOS as a webcam
- The Mac's battery in the SigmaOS bar, including detailed information
- One shared Mac folder, under the same name (`~/Work` stays `~/Work`)
- Touch ID for `sudo` and 1Password
- Port forwarding, SSH, bridged networking and USB passthrough (experimental)

**Limitations:**

- Video decoding uses the CPU, so multiple high-resolution playback can stutter.
- Vulkan is not available.
- Nested virtualization is opt-in for now.

## Manual

Settings live in the launcher. Once SigmaOS is running, open them with **Setup → Try SigmaOS Settings**.

The [manual](manual/README.md) covers what's specific to running SigmaOS in Try SigmaOS:

- [Getting started](manual/getting-started.md)
- [SigmaOS on a Mac](manual/sigmaos-on-a-mac.md)
- [Files, network and devices](manual/files-network-devices.md)
- [Touch ID](manual/touch-id.md)
- [Updates and your data](manual/updates-and-data.md)
- [Troubleshooting](manual/troubleshooting.md)

For Omarchy itself, see [the Omarchy manual](https://learn.omacom.io/2/the-omarchy-manual).

## Help

- **Problems with Try SigmaOS:** see [troubleshooting](manual/troubleshooting.md), or open an [issue](https://github.com/AaryanSinghChauhan09/SigmaOS-mac-vm/issues).
- **Problems in SigmaOS itself:** if it also happens on real hardware, report it to [SigmaOS](https://github.com/AaryanSinghChauhan09/SigmaOS).
- **Security issues:** follow [SECURITY.md](SECURITY.md).

## Power users and contributors

- [Architecture](docs/architecture.md): how the app, QEMU, the image and the guest package fit together.
- [Contributing](CONTRIBUTING.md): principles, building from source, tests and CI.
- [AGENTS.md](AGENTS.md): instructions for coding agents.
- [docs/](docs/README.md): how each part works.

## License

GPL-3.0-or-later — see [LICENSE](LICENSE). Created by [Eduardo Martinez](https://x.com/martiano). SigmaOS and bundled components keep their own licenses; see [THIRD_PARTY_NOTICES.md](docs/THIRD_PARTY_NOTICES.md). The Omarchy mark comes from the [official brand kit](https://omarchy.org/brand/) and remains subject to Omarchy's trademark rights.
## Documentation

Wiki documentation is available in the SigmaOS Wiki Staging repository:

- [SigmaOS Wiki Staging](https://github.com/AaryanSinghChauhan09/sigmaos-wiki-staging#SigmaOS-mac-vm) - Full Wiki documentation for all SigmaOS components

## What's next

- Harden edge cases, extend differential tests against the reference behavior, and wire the component into the ISO image / dependent suites.
- Agent entry points: `AGENTS.md` (rules), `STATUS.md` (current state + fleet connections), `COMPONENT.toml` (contract), `wiki/` (full docs).

## See Also

Related SigmaOS **sigmaos** repositories:

- [SigmaOS-aether](https://github.com/AaryanSinghChauhan09/SigmaOS-aether) — Aether - visual theming app: wallpaper color extraction (median-cut palette) applied as desktop-wide themes (Wails)
- [SigmaOS-aether.nvim](https://github.com/AaryanSinghChauhan09/SigmaOS-aether.nvim) — Neovim aether plugin for SigmaOS
- [SigmaOS-amiga-screensaver](https://github.com/AaryanSinghChauhan09/SigmaOS-amiga-screensaver) — Amiga demo screensaver component — plays packaged FS-UAE demo disks under /usr/share when selected in Appearance > Branding > Screensaver
- [SigmaOS-app-env](https://github.com/AaryanSinghChauhan09/SigmaOS-app-env) — Application runtime environment manager — sandboxed app profiles (env vars, filesystem mounts, network access, resource hints) that generate launch commands
- [SigmaOS-arch](https://github.com/AaryanSinghChauhan09/SigmaOS-arch) — arch(1)-compatible machine hardware name printer
