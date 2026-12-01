#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${SYNSHELL_REPO_URL:-https://github.com/VitaminDB/synshell.git}"
REPO_BRANCH="${SYNSHELL_REPO_BRANCH:-master}"
WORK_DIR="${WORK_DIR:-/tmp/build-synshell}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
ensure_rust_toolchain

# FFmpeg < 8.0 (e.g. Debian Trixie's FFmpeg 7.1, libswscale 8.x) defines SWS_POINT
# as a macro (ffi::SWS_POINT) rather than enum ffi::SwsFlags::SWS_POINT.
SWSCALE_VER=$(pkg-config --modversion libswscale 2>/dev/null || echo "0")
if [[ "${SWSCALE_VER%%.*}" -lt 9 ]]; then
    echo "Detected libswscale ${SWSCALE_VER} (FFmpeg < 8); patching ffi::SwsFlags:: -> ffi::"
    grep -rl 'ffi::SwsFlags::' crates/ | xargs -r sed -i 's/ffi::SwsFlags::/ffi::/g'
fi

PKG_VERSION=$(grep -m1 '^version' Cargo.toml | sed -E 's/.*"([^"]+)".*/\1/')
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)

RUSTC_BOOTSTRAP=1 cargo build --workspace --release

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}/usr/bin" \
         "${PKG_DIR}/usr/share/synshell" \
         "${PKG_DIR}/usr/share/wayland-sessions" \
         "${PKG_DIR}/usr/share/applications"

while IFS= read -r -d '' bin; do
    if file "${bin}" | grep -q "ELF"; then
        install -Dm755 "${bin}" "${PKG_DIR}/usr/bin/$(basename "${bin}")"
    fi
done < <(find target/release -maxdepth 1 -type f -executable -print0)

if [[ -d data ]]; then
    cp -a data/. "${PKG_DIR}/usr/share/synshell/"
fi

# Create a default Wayland session entry if none was copied
if [[ ! -f "${PKG_DIR}/usr/share/wayland-sessions/synshell.desktop" ]]; then
    cat > "${PKG_DIR}/usr/share/wayland-sessions/synshell.desktop" <<'EOF'
[Desktop Entry]
Name=synshell
Comment=Wayland desktop and mobile shell in Rust
Exec=synwm
Type=Application
DesktopNames=synshell
EOF
fi

DEPENDS="libc6, libstdc++6, libdrm2, libgbm1, libegl1, libgles2, libinput10, libxkbcommon0, libudev1, libseat1, libpam0g, libfontconfig1, libfreetype6, libpixman-1-0, libpipewire-0.3-0, libasound2t64 | libasound2, libarchive13t64 | libarchive13, ffmpeg"

create_deb_control \
    "${PKG_DIR}" \
    "synshell" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Alexeyev Vitaly <noreply@github.com>" \
    "${DEPENDS}" \
    "Wayland desktop, phone, and game-mode shell written in Rust (Smithay + syngui)" \
    "https://github.com/VitaminDB/synshell"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "synshell" "${FULL_VERSION}" "${ARCH}"
