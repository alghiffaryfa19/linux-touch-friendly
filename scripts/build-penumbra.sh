#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${PENUMBRA_REPO_URL:-https://github.com/penumbra-mobile/penumbra-env.git}"
REPO_BRANCH="${PENUMBRA_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-penumbra}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
ensure_rust_toolchain

PKG_VERSION=$(grep -m1 '^version' Cargo.toml | sed -E 's/.*"([^"]+)".*/\1/')
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)

cargo build --workspace --exclude penumbra-comp --release
cargo build -p penumbra-comp --features native-drm --release

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}/usr/local/bin" \
         "${PKG_DIR}/usr/share/applications" \
         "${PKG_DIR}/usr/share/wayland-sessions" \
         "${PKG_DIR}/usr/share/icons/hicolor/scalable/apps" \
         "${PKG_DIR}/usr/share/penumbra/assets"

while IFS= read -r -d '' bin; do
    if file "${bin}" | grep -q "ELF"; then
        install -Dm755 "${bin}" "${PKG_DIR}/usr/local/bin/$(basename "${bin}")"
    fi
done < <(find target/release -maxdepth 1 -type f -executable -print0)

for sess in penumbra-session penumbra-nested-session penumbra-native-session; do
    [[ -f "scripts/${sess}" ]] && install -Dm755 "scripts/${sess}" "${PKG_DIR}/usr/local/bin/${sess}"
done

if [[ -d assets ]]; then
    cp -a assets/. "${PKG_DIR}/usr/share/penumbra/assets/"
    if [[ -d assets/sounds/penumbra ]]; then
        mkdir -p "${PKG_DIR}/usr/share/sounds/penumbra"
        cp -a assets/sounds/penumbra/. "${PKG_DIR}/usr/share/sounds/penumbra/"
    fi
fi

if [[ -d data ]]; then
    [[ -f data/penumbra.desktop ]] && install -Dm644 data/penumbra.desktop "${PKG_DIR}/usr/share/wayland-sessions/penumbra.desktop"
    for f in data/*.desktop; do
        [[ -f "$f" && "$(basename "$f")" != "penumbra.desktop" ]] && \
            install -Dm644 "$f" "${PKG_DIR}/usr/share/applications/$(basename "$f")"
    done
    for f in data/*.svg; do
        [[ -f "$f" ]] && install -Dm644 "$f" "${PKG_DIR}/usr/share/icons/hicolor/scalable/apps/$(basename "$f")"
    done
fi

DEPENDS="libc6, libstdc++6, libdrm2, libgbm1, libegl1, libgles2, libinput10, libxkbcommon0, libudev1, libseat1, libfontconfig1, libfreetype6, libsqlite3-0, libwayland-client0, libwayland-server0"

create_deb_control \
    "${PKG_DIR}" \
    "penumbra-env" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Nitescu Ion Laurentiu <me@nyl.ro>" \
    "${DEPENDS}" \
    "Material 3 Expressive convergent Linux mobile and desktop environment (Rust + Smithay + Slint)" \
    "https://github.com/penumbra-mobile/penumbra-env"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "penumbra-env" "${FULL_VERSION}" "${ARCH}"
