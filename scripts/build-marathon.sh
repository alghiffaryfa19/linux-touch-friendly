#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${MARATHON_REPO_URL:-https://github.com/patrickjquinn/Marathon-Shell.git}"
REPO_BRANCH="${MARATHON_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-marathon}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" --recurse-submodules --shallow-submodules "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
ensure_rust_toolchain

PKG_VERSION=$(grep -m1 'project(MarathonOS VERSION' CMakeLists.txt | sed -E 's/.*VERSION ([0-9.]+).*/\1/' || echo "1.0.0")
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)
MULTIARCH=$(dpkg-architecture -qDEB_HOST_MULTIARCH)

cmake -B build -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/usr \
    -DBUILD_TESTING=OFF \
    -DQt6_DIR="/usr/lib/${MULTIARCH}/cmake/Qt6" \
    -DCMAKE_PREFIX_PATH="/usr/lib/${MULTIARCH}/cmake"

cmake --build build -j"$(nproc)"

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}"
DESTDIR="${PKG_DIR}" cmake --install build

DEPENDS="libc6, libstdc++6, libqt6core6t64 | libqt6core6, libqt6gui6t64 | libqt6gui6, libqt6qml6, libqt6quick6, libqt6quickcontrols2-6, libqt6svg6, libqt6dbus6t64 | libqt6dbus6, libqt6sql6, libqt6multimedia6, libqt6positioning6, libqt6waylandcompositor6, qt6-wayland, libwayland-client0, libwayland-server0, libpam0g, libpolkit-gobject-1-0, bubblewrap"

create_deb_control \
    "${PKG_DIR}" \
    "marathon-shell" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Patrick Quinn <noreply@github.com>" \
    "${DEPENDS}" \
    "Marathon OS Qt6/QML Wayland compositor, mobile shell, and first-party apps" \
    "https://github.com/patrickjquinn/Marathon-Shell"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "marathon-shell" "${FULL_VERSION}" "${ARCH}"
