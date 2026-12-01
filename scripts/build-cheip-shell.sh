#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${CHEIP_REPO_URL:-https://github.com/cheipstudio-cmyk/cheip-os.git}"
REPO_BRANCH="${CHEIP_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-cheip-shell}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"
CHEIP_FEATURES="${CHEIP_FEATURES:-device}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
ensure_rust_toolchain

PKG_VERSION=$(grep -m1 '^version' shell/Cargo.toml | sed -E 's/.*"([^"]+)".*/\1/')
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)

# Build cheip-shell
pushd shell >/dev/null
cargo build --release --no-default-features --features "${CHEIP_FEATURES}" --bin cheip-shell
popd >/dev/null

# Build gpuflip helper if present
if [[ -f tools/gpuflip/gpuflip.c ]]; then
    gcc -O2 $(pkg-config --cflags libdrm) tools/gpuflip/gpuflip.c \
        -o tools/gpuflip/cheip-gpuflip -lgbm -lEGL -lGLESv2 -ldrm
fi

# Stage .deb contents (shell + supporting apps/scripts only, no kernel/bootloader)
PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}/usr/bin" \
         "${PKG_DIR}/usr/libexec/cheip" \
         "${PKG_DIR}/usr/share/cheip/www" \
         "${PKG_DIR}/usr/share/wayland-sessions" \
         "${PKG_DIR}/usr/share/plymouth/themes/cheip" \
         "${PKG_DIR}/usr/lib/udev/rules.d" \
         "${PKG_DIR}/etc/NetworkManager/conf.d" \
         "${PKG_DIR}/etc/sysctl.d"

install -Dm755 shell/target/release/cheip-shell "${PKG_DIR}/usr/bin/cheip-shell"

cat > "${PKG_DIR}/usr/share/wayland-sessions/cheip.desktop" <<'EOF'
[Desktop Entry]
Name=Cheip OS
Comment=Cheip OS touch-friendly mobile shell
Exec=/usr/bin/cheip-shell
Type=Application
DesktopNames=cheip
EOF

if [[ -f tools/gpuflip/cheip-gpuflip ]]; then
    install -Dm755 tools/gpuflip/cheip-gpuflip "${PKG_DIR}/usr/libexec/cheip/cheip-gpuflip"
fi

for script in cheip-session cheip-helper cheip-preinstall cheip-gpu cheip-usb cheip-charge cheip-report cheip-remote cheip-bootfix cheip-cmdline; do
    if [[ -f "system/${script}" ]]; then
        install -Dm755 "system/${script}" "${PKG_DIR}/usr/libexec/cheip/${script}"
    fi
done

[[ -f system/www/index.html ]] && install -Dm644 system/www/index.html "${PKG_DIR}/usr/share/cheip/www/index.html"
[[ -f system/90-cheip.rules ]] && install -Dm644 system/90-cheip.rules "${PKG_DIR}/usr/lib/udev/rules.d/90-cheip.rules"
[[ -f system/cheip-wifi.conf ]] && install -Dm644 system/cheip-wifi.conf "${PKG_DIR}/etc/NetworkManager/conf.d/cheip-wifi.conf"
[[ -f system/cheip-sysctl.conf ]] && install -Dm644 system/cheip-sysctl.conf "${PKG_DIR}/etc/sysctl.d/90-cheip.conf"

if [[ -d system/plymouth/cheip ]]; then
    for f in system/plymouth/cheip/*; do
        [[ -f "$f" ]] && install -Dm644 "$f" "${PKG_DIR}/usr/share/plymouth/themes/cheip/$(basename "$f")"
    done
fi

DEPENDS="libc6, libstdc++6, libdrm2, libgbm1, libegl1, libgles2, libinput10, libxkbcommon0, libfontconfig1, libudev1, libgstreamer1.0-0, gstreamer1.0-plugins-base, gstreamer1.0-plugins-good, network-manager, bluez, alsa-utils, python3"

create_deb_control \
    "${PKG_DIR}" \
    "cheip-shell" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Cheip Studio <cheipstudio@gmail.com>" \
    "${DEPENDS}" \
    "Cheip OS touch-friendly mobile shell and built-in system apps (Slint + Rust)" \
    "https://github.com/cheipstudio-cmyk/cheip-os"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "cheip-shell" "${FULL_VERSION}" "${ARCH}"
