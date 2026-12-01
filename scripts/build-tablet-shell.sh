#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${TABLET_SHELL_REPO_URL:-https://github.com/Vorsente/tablet-shell.git}"
REPO_BRANCH="${TABLET_SHELL_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-tablet-shell}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
PKG_VERSION=$(tr -d ' \n' < VERSION 2>/dev/null || echo "0.8.0")
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)

# Build all components with system /usr/share prefix
PREFIX=/usr/share bash ./build.sh

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}/usr/bin" \
         "${PKG_DIR}/usr/share/tabletd" \
         "${PKG_DIR}/usr/share/tabletshell/sounds" \
         "${PKG_DIR}/usr/share/tablet-settings" \
         "${PKG_DIR}/usr/share/tablet-keyboard/sounds" \
         "${PKG_DIR}/usr/share/tablet-greeter" \
         "${PKG_DIR}/usr/share/webapps/runner" \
         "${PKG_DIR}/usr/share/tablet-i18n" \
         "${PKG_DIR}/usr/share/plasma" \
         "${PKG_DIR}/usr/share/applications" \
         "${PKG_DIR}/usr/lib/systemd/user"

# Install compiled binaries
install -Dm755 build/tabletd "${PKG_DIR}/usr/share/tabletd/tabletd"
install -Dm755 build/tablet-tools "${PKG_DIR}/usr/share/tabletd/tablet-tools"
install -Dm755 build/tabletshell "${PKG_DIR}/usr/share/tabletshell/tabletshell"
install -Dm755 build/tablet-settings "${PKG_DIR}/usr/share/tablet-settings/tablet-settings"
install -Dm755 build/tablet-keyboard "${PKG_DIR}/usr/share/tablet-keyboard/tablet-keyboard"
install -Dm755 build/tablet-greeter "${PKG_DIR}/usr/share/tablet-greeter/tablet-greeter"
install -Dm755 build/webapp-runner "${PKG_DIR}/usr/share/webapps/runner/webapp-runner"

# Convenience symlinks in /usr/bin
ln -sf /usr/share/tabletd/tabletd "${PKG_DIR}/usr/bin/tabletd"
ln -sf /usr/share/tabletd/tablet-tools "${PKG_DIR}/usr/bin/tablet-tools"
ln -sf /usr/share/tabletshell/tabletshell "${PKG_DIR}/usr/bin/tabletshell"
ln -sf /usr/share/tablet-settings/tablet-settings "${PKG_DIR}/usr/bin/tablet-settings"
ln -sf /usr/share/tablet-keyboard/tablet-keyboard "${PKG_DIR}/usr/bin/tablet-keyboard"
ln -sf /usr/share/tablet-greeter/tablet-greeter "${PKG_DIR}/usr/bin/tablet-greeter"
ln -sf /usr/share/webapps/runner/webapp-runner "${PKG_DIR}/usr/bin/webapp-runner"

# QML & UI assets
cp -a src/tabletshell/*.qml src/tabletshell/*.js "${PKG_DIR}/usr/share/tabletshell/" 2>/dev/null || true
[[ -d src/tablet-settings/qml ]] && cp -a src/tablet-settings/qml "${PKG_DIR}/usr/share/tablet-settings/"
[[ -d src/tablet-keyboard/qml ]] && cp -a src/tablet-keyboard/qml "${PKG_DIR}/usr/share/tablet-keyboard/"
cp -a src/tablet-greeter/*.qml src/tablet-greeter/*.js "${PKG_DIR}/usr/share/tablet-greeter/" 2>/dev/null || true
cp -a src/webapp-runner/*.qml "${PKG_DIR}/usr/share/webapps/runner/" 2>/dev/null || true

# Plasma shell plasmoids, wallpapers, shaders, translations & sounds
[[ -d shell ]] && cp -a shell/. "${PKG_DIR}/usr/share/plasma/"
if [[ -f build/weather.frag.qsb ]]; then
    install -Dm644 build/weather.frag.qsb \
        "${PKG_DIR}/usr/share/plasma/plasmoids/org.ipad.homescreen/contents/ui/shaders/weather.frag.qsb"
fi
[[ -f build/en.json ]] && install -Dm644 build/en.json "${PKG_DIR}/usr/share/tablet-i18n/en.json"
[[ -d build/sounds/shell ]] && cp -a build/sounds/shell/. "${PKG_DIR}/usr/share/tabletshell/sounds/"
[[ -d build/sounds/keyboard ]] && cp -a build/sounds/keyboard/. "${PKG_DIR}/usr/share/tablet-keyboard/sounds/"

# Helper scripts, desktop entries, systemd user units
if [[ -d bin ]]; then
    for f in bin/*; do
        [[ -f "$f" ]] && install -Dm755 "$f" "${PKG_DIR}/usr/bin/$(basename "$f")"
    done
fi
if [[ -d applications ]]; then
    for f in applications/*.desktop; do
        [[ -f "$f" ]] && install -Dm644 "$f" "${PKG_DIR}/usr/share/applications/$(basename "$f")"
    done
fi
if [[ -d systemd ]]; then
    for f in systemd/*; do
        [[ -f "$f" ]] && install -Dm644 "$f" "${PKG_DIR}/usr/lib/systemd/user/$(basename "$f")"
    done
fi

DEPENDS="libc6, libstdc++6, plasma-desktop, kwin-wayland, libqt6core6t64 | libqt6core6, libqt6gui6t64 | libqt6gui6, libqt6qml6, libqt6quick6, libqt6quickcontrols2-6, libqt6widgets6t64 | libqt6widgets6, libqt6dbus6t64 | libqt6dbus6, libqt6network6t64 | libqt6network6, libqt6waylandclient6, libqt6webenginequick6, libkf6configcore6, libkf6windowsystem6, libkf6kcmutils6, libkf6coreaddons6, libwayland-client0, libxkbcommon0"

create_deb_control \
    "${PKG_DIR}" \
    "tablet-shell" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Vorsente <noreply@github.com>" \
    "${DEPENDS}" \
    "iPadOS / Pixel Material Design tablet shell for KDE Plasma 6" \
    "https://github.com/Vorsente/tablet-shell"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "tablet-shell" "${FULL_VERSION}" "${ARCH}"
