# Linux Touch-Friendly Desktop Environment Builder (Debian `.deb`)

This repository provides an automated **GitHub Actions builder** to package touchscreen-friendly Linux desktop environments and mobile shells into **Debian (`.deb`)** installation packages.

## Desktop Environments & Shells

| Name | Screenshot | Short Description | Optimized For | Based / Build / Written on | Source | License |
|---|---|---|---|---|---|---|
| **Cheip OS (`cheip-shell`)** | <img src="https://raw.githubusercontent.com/cheipstudio-cmyk/cheip-os/main/docs/gallery.jpg" width="220" alt="Cheip OS"> | Lightweight mobile Linux shell and built-in system apps (home, multitasking, quick settings, files, clock, calendar, notes, calculator, browser, store, etc.) for touchscreens. *(Shell and supporting apps/scripts only, without kernel/bootloader).* | **Phone** *(tablet UI planned)* | Rust, Slint (`1.19`), Smithay (Wayland), GStreamer, DRM/KMS (`linuxkms`) | [cheipstudio-cmyk/cheip-os](https://github.com/cheipstudio-cmyk/cheip-os) | `GPL-3.0-or-later` |
| **ztOS (`ztMETRO`)** | <img src="https://raw.githubusercontent.com/Zerone-Laboratories/ztOS/main/docs/screenshots/start.png" width="140" alt="ztOS ztMETRO"> | Desktop/mobile shell featuring the Windows Phone 8.1 look and motion along with its supporting apps (settings, files, phone, messages, contacts, camera, store, notifyd, etc.). *(ztMETRO shell and supporting apps only).* | **Both** *(phone-first, includes `desktop` target for tablets/desktops)* | C (`C11`), Wayland (`wlroots-0.20`), OpenGL ES / EGL, Cairo, Pango, GTK/GDK-Pixbuf | [Zerone-Laboratories/ztOS](https://github.com/Zerone-Laboratories/ztOS) | `GPL-3.0` |
| **Penumbra Environment (`penumbra-env`)** | <img src="https://raw.githubusercontent.com/penumbra-mobile/penumbra-env/main/assets/screenshots/homescreen.png" width="140" alt="Penumbra"> | Convergent Material 3 Expressive desktop environment and shell for phones, tablets, and laptops (mobile shell, desktop convergence shell, greeter, virtual keyboard, and native apps). | **Both** *(Phone, Tablet & Desktop Convergence)* | Rust, Smithay (Wayland compositor), Slint (`1.19`) | [penumbra-mobile/penumbra-env](https://github.com/penumbra-mobile/penumbra-env) | `MIT OR Apache-2.0` |
| **synshell** | <img src="https://raw.githubusercontent.com/VitaminDB/synshell/master/docs/screenshots/desktop.png" width="220" alt="synshell"> | Multi-form-factor Wayland desktop environment and shell (desktop, phone, and game mode) with compositor, panels, dock, launcher, on-screen keyboard, and 30+ integrated apps. | **Both** *(Desktop/Tablet & `synmobile-shell` for Phone)* | Rust, Smithay (`0.7`), `syngui` (custom retained-mode GUI framework) | [VitaminDB/synshell](https://github.com/VitaminDB/synshell) | `GPL-3.0-only` *(commercial license also available)* |
| **MeowShell (`MeowShell_Mobile`)** | *Not available in repo* | Android-like mobile shell layer on top of KDE Plasma/KWin (launcher, app drawer, status bar + quick settings shade, touch navigation gestures, and hardware key daemon). | **Phone** | Python, PySide6, QML, Kirigami, `layer-shell-qt`, KWin (`kwin_wayland`) | [MeowArch-open/MeowShell_Mobile](https://github.com/MeowArch-open/MeowShell_Mobile) | `GPL-3.0-or-later` |
| **Marathon Shell** | <img src="https://raw.githubusercontent.com/patrickjquinn/Marathon-Shell/main/screenshots/screen0.png" width="160" alt="Marathon Shell"> | Qt 6/QML Wayland compositor and mobile shell with first-party apps (Hub, task switcher, quick settings, lock screen, sandboxed app runner, and Deckard Android app integration). | **Phone** | C++ (Qt 6 / `QtWaylandCompositor`), QML (`Keel Silica`), Rust (`crates/`) | [patrickjquinn/Marathon-Shell](https://github.com/patrickjquinn/Marathon-Shell) | `Apache-2.0` |
| **tablet-shell** | <img src="https://raw.githubusercontent.com/Vorsente/tablet-shell/main/docs/screenshots/en/tablet-home.jpg" width="220" alt="tablet-shell"> | iPadOS / Google Pixel Material Design tablet shell for KDE Plasma 6 featuring app grid, widgets, edge gestures, control center, custom Wayland on-screen keyboard, and automatic tablet/PC/dock mode switching. | **Tablet** *(auto-switches to PC/Dock mode with keyboard)* | C++ (Qt 6, KDE Frameworks 6, Wayland), QML, KDE Plasma 6 / KWin | [Vorsente/tablet-shell](https://github.com/Vorsente/tablet-shell) | `GPL-3.0` |
| **Wild OS Mobile (`wildos-mobile`)** | <img src="https://raw.githubusercontent.com/wildorigins/wildos-mobile/main/docs/readme/apps.png" width="220" alt="Wild OS Mobile"> | Touch-first Linux phone apps and system packages (Browser, Maps, Chat, Zignal, Reel, Encore, VPN, Authenticator, Terminal, Voice Memos, etc.) built via `tools/build.sh packages` & `apps/`. | **Phone** | C++ (Qt 6 / Kirigami), Rust, Phosh / Debian | [wildorigins/wildos-mobile](https://github.com/wildorigins/wildos-mobile) | `GPL-3.0` |

## Repository Structure

- [`.github/workflows/build-deb.yml`](.github/workflows/build-deb.yml) — GitHub Actions workflow to build `.deb` packages inside Debian containers (`trixie`, `bookworm`, or `sid`) for `amd64` and `arm64`.
- [`scripts/lib-deb.sh`](scripts/lib-deb.sh) — Shared helper functions for generating `DEBIAN/control` and running `dpkg-deb`.
- [`scripts/build-cheip-shell.sh`](scripts/build-cheip-shell.sh) — Builder for `cheip-shell` and its supporting apps/scripts.
- [`scripts/build-ztmetro.sh`](scripts/build-ztmetro.sh) — Builder for `ztmetro` and its supporting apps.
- [`scripts/build-penumbra.sh`](scripts/build-penumbra.sh) — Builder for the `penumbra-env` workspace and `penumbra-comp`.
- [`scripts/build-synshell.sh`](scripts/build-synshell.sh) — Builder for the `synshell` workspace and assets.
- [`scripts/build-meowshell.sh`](scripts/build-meowshell.sh) — Builder for `meowshell` (`Architecture: all`).
- [`scripts/build-marathon.sh`](scripts/build-marathon.sh) — Builder for `marathon-shell` (CMake/Qt6 + Rust crates).
- [`scripts/build-tablet-shell.sh`](scripts/build-tablet-shell.sh) — Builder for `tablet-shell` (Qt6/KF6 + QML for KDE Plasma 6).
- [`scripts/build-wildos.sh`](scripts/build-wildos.sh) — Builder for `wildos-mobile` (`tools/build.sh packages` + `apps/`).

## Usage

### 1. Via GitHub Actions (Automated)

1. Open the **Actions** tab in your GitHub repository.
2. Select the **Build Debian Packages (.deb)** workflow and click **Run workflow**.
3. Configure the inputs:
   - `target`: `all` or a specific package (`cheip-shell`, `ztmetro`, `penumbra-env`, `synshell`, `meowshell`, `marathon-shell`, `tablet-shell`, `wildos`).
   - `debian_suite`: `trixie` (recommended), `forky`, `sid`, or `bookworm`.
   - `arch`: `arm64` (default) or `amd64`.
4. Download the generated `.deb` files from the **Artifacts** section once the run completes.
5. Pushing a version tag (e.g. `v1.0.0`) automatically creates a **GitHub Release** with all `.deb` packages attached.

### 2. Local Build on Debian

Ensure the required build dependencies are installed, then run the desired build script:

```bash
./scripts/build-cheip-shell.sh
./scripts/build-ztmetro.sh
./scripts/build-penumbra.sh
./scripts/build-synshell.sh
./scripts/build-meowshell.sh
./scripts/build-marathon.sh
./scripts/build-tablet-shell.sh
./scripts/build-wildos.sh
```

The resulting `.deb` packages will be saved in the `dist/` directory.

### 3. Installing `.deb` Packages

```bash
sudo apt install ./dist/<package-name>.deb
```
