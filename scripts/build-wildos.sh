#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${WILDOS_REPO_URL:-https://github.com/wildorigins/wildos-mobile.git}"
REPO_BRANCH="${WILDOS_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-wildos}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"
WILDOS_MODE="${WILDOS_MODE:-all}"
WILDOS_ARCH="${WILDOS_ARCH:-$(detect_deb_arch)}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}" "${OUT_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"

GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="0.1.0+git${GIT_SHA}"
ARCH="${WILDOS_ARCH}"
MULTIARCH=$(dpkg-architecture -qDEB_HOST_MULTIARCH)

if [[ "${ARCH}" == "arm64" ]]; then
    WILDOS_DEVICE="${WILDOS_DEVICE:-qemu-virt}"
else
    WILDOS_DEVICE="${WILDOS_DEVICE:-qemu-x86}"
fi

if [[ "${WILDOS_MODE}" == "all" || "${WILDOS_MODE}" == "packages" ]]; then
    # 1. Build Debian packages from packages/ using tools/build.sh packages
    # Build shared library packages (libssc, libqmi, libcamera) first so wildos-local.list
    # provides their -dev packages (e.g. libssc-dev for iio-sensor-proxy) on the full pass.
    echo "=== Building wildos-mobile packages (device=${WILDOS_DEVICE}, arch=${ARCH}) ==="
    WILDOS_IN_CONTAINER=1 WILDOS_JOBS="$(nproc)" ./tools/build.sh -d "${WILDOS_DEVICE}" packages -- libssc libqmi libcamera
    WILDOS_IN_CONTAINER=1 WILDOS_JOBS="$(nproc)" ./tools/build.sh -d "${WILDOS_DEVICE}" packages

    if compgen -G "build/debs/${ARCH}/*.deb" >/dev/null 2>&1; then
        cp -v "build/debs/${ARCH}"/*.deb "${OUT_DIR}/"
    else
        echo "Warning: no .deb files produced in build/debs/${ARCH}" >&2
    fi
fi

if [[ "${WILDOS_MODE}" == "all" || "${WILDOS_MODE}" == "apps" ]]; then
    ensure_rust_toolchain
    # 2. Build first-party apps from apps/ into wildos-apps_<version>_<arch>.deb
echo "=== Installing app build-depends ==="
APP_DEPS=()
for dep_file in apps/*/build-depends; do
    [[ -f "${dep_file}" ]] || continue
    while IFS= read -r line || [[ -n "${line}" ]]; do
        line="${line%%#*}"
        for pkg in ${line}; do
            APP_DEPS+=("${pkg}")
        done
    done < "${dep_file}"
done

if [[ ${#APP_DEPS[@]} -gt 0 ]]; then
    apt-get update -qq
    apt-get install -y --no-install-recommends "${APP_DEPS[@]}"
fi

PKG_DIR="${WORK_DIR}/pkg-apps"
mkdir -p "${PKG_DIR}"

    export PATH="${HOME}/.cargo/bin:${PATH}"
    RUSTC_BIN="$(rustup which rustc 2>/dev/null || command -v rustc)"
    CARGO_BIN="$(rustup which cargo 2>/dev/null || command -v cargo)"

    for app_dir in apps/*/; do
        [[ -f "${app_dir}CMakeLists.txt" ]] || continue
        app_name="$(basename "${app_dir}")"
        echo "=== Building Wild OS app: ${app_name} ==="
        app_build="${WORK_DIR}/build-app-${app_name}"
        cmake -S "${app_dir}" -B "${app_build}" -G Ninja \
            -DCMAKE_BUILD_TYPE=Release \
            -DCMAKE_INSTALL_PREFIX=/usr \
            -DBUILD_TESTING=OFF \
            -DQt6_DIR="/usr/lib/${MULTIARCH}/cmake/Qt6" \
            -DCMAKE_PREFIX_PATH="/usr/lib/${MULTIARCH}/cmake" \
            -DRust_COMPILER="${RUSTC_BIN}" \
            -DRust_CARGO="${CARGO_BIN}"
        cmake --build "${app_build}" -j"$(nproc)"
        DESTDIR="${PKG_DIR}" cmake --install "${app_build}"
    done

DEPENDS="libc6, libstdc++6, libqt6core6t64 | libqt6core6, libqt6gui6t64 | libqt6gui6, libqt6qml6, libqt6quick6, libqt6quickcontrols2-6, libqt6network6t64 | libqt6network6, libqt6sql6"

create_deb_control \
    "${PKG_DIR}" \
    "wildos-apps" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Wild Origins <noreply@github.com>" \
    "${DEPENDS}" \
    "Wild OS Mobile touch-first applications (Browser, Maps, Chat, Zignal, Reel, Encore, VPN, Terminal, etc.)" \
    "https://github.com/wildorigins/wildos-mobile"

    finalize_deb "${PKG_DIR}" "${OUT_DIR}" "wildos-apps" "${FULL_VERSION}" "${ARCH}"
fi
