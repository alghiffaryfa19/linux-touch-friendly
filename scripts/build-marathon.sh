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

# Qt < 6.9 (e.g. Debian Trixie's Qt 6.8) does not support TS_OUTPUT_DIRECTORY /
# TS_FILE_BASE in qt_add_translations(), and rejects `boolean` as a JS identifier.
QT_VER=$(pkg-config --modversion Qt6Core 2>/dev/null || echo "0.0.0")
if dpkg --compare-versions "${QT_VER}" lt "6.9.0"; then
    if [[ -f shell/qml/components/FilePickerSheet.qml ]]; then
        sed -i 's/\bconst boolean =/const isBoolean =/g; s/\bboolean &&/isBoolean \&\&/g' shell/qml/components/FilePickerSheet.qml
    fi
    if [[ -f shell/qml/components/AccessDialog.qml ]]; then
        sed -i 's/\bproperty bool boolean:/property bool isBoolean:/g; s/\bchoice\.boolean\b/choice.isBoolean/g; s/\bboolean ?/isBoolean ?/g; s/!boolean\b/!isBoolean/g' shell/qml/components/AccessDialog.qml
    fi
    find shell apps tools -type f \( -name '*.cpp' -o -name '*.h' \) -exec sed -i 's/\.flipped()/\.mirrored()/g' {} +
    echo "Detected Qt ${QT_VER} (< 6.9); patching qt_add_translations() TS_OUTPUT_DIRECTORY -> TS_FILES"
    python3 - <<'PY'
import glob, os, re

for root, _, files in os.walk("."):
    if "CMakeLists.txt" not in files:
        continue
    path = os.path.join(root, "CMakeLists.txt")
    text = open(path, encoding="utf-8").read()
    if "TS_OUTPUT_DIRECTORY" not in text:
        continue

    def repl(m):
        block = m.group(0)
        dir_m = re.search(r"TS_OUTPUT_DIRECTORY\s+([^\s)]+)", block)
        base_m = re.search(r"TS_FILE_BASE\s+([^\s)]+)", block)
        if not dir_m:
            return block
        ts_dir = dir_m.group(1).replace("${CMAKE_SOURCE_DIR}", ".").replace("${CMAKE_CURRENT_SOURCE_DIR}", root)
        base = base_m.group(1) if base_m else "*"
        found = sorted(glob.glob(os.path.join(ts_dir, f"{base}_*.ts")))
        cmake_ts = " ".join("${CMAKE_SOURCE_DIR}/" + os.path.relpath(f, ".") for f in found)
        block = re.sub(r"\n\s*TS_OUTPUT_DIRECTORY\s+[^\s)]+", "", block)
        block = re.sub(r"\n\s*TS_FILE_BASE\s+[^\s)]+", "", block)
        if cmake_ts:
            block = re.sub(r"(RESOURCE_PREFIX\b)", f"TS_FILES {cmake_ts}\n    \\1", block, count=1)
        return block

    new_text = re.sub(r"qt_add_translations\([^)]*\)", repl, text, flags=re.S)
    if new_text != text:
        open(path, "w", encoding="utf-8").write(new_text)
        print(f"Patched {path}")
PY
fi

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
