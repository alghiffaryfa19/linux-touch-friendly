#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${ZTOS_REPO_URL:-https://github.com/Zerone-Laboratories/ztOS.git}"
REPO_BRANCH="${ZTOS_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-ztmetro}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"
# Target can be "all" (full ztmetro + apps) or "desktop" (shell + core desktop apps)
ZTMETRO_TARGET="${ZTMETRO_TARGET:-all}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

MULTIARCH=$(dpkg-architecture -qDEB_HOST_MULTIARCH)
export PKG_CONFIG_PATH="/usr/local/lib/${MULTIARCH}/pkgconfig:/usr/local/lib/pkgconfig:/usr/local/share/pkgconfig:${PKG_CONFIG_PATH:-}"
export PATH="/usr/local/bin:${PATH}"

# Ensure wayland >= 1.24.0 if wlroots-0.20 is not already installed
if ! pkg-config --exists wlroots-0.20; then
    if ! pkg-config --atleast-version=1.24.0 wayland-server; then
        echo "wayland-server < 1.24.0; building wayland 1.24.0 from source..."
        git clone --depth 1 --branch 1.24.0 https://gitlab.freedesktop.org/wayland/wayland.git "${WORK_DIR}/wayland"
        meson setup "${WORK_DIR}/wayland/build" "${WORK_DIR}/wayland" --prefix=/usr/local -Ddocumentation=false -Dtests=false
        ninja -C "${WORK_DIR}/wayland/build"
        ninja -C "${WORK_DIR}/wayland/build" install

        echo "Building wayland-protocols from source..."
        git clone --depth 1 --branch 1.44 https://gitlab.freedesktop.org/wayland/wayland-protocols.git "${WORK_DIR}/wayland-protocols" \
            || git clone --depth 1 https://gitlab.freedesktop.org/wayland/wayland-protocols.git "${WORK_DIR}/wayland-protocols"
        meson setup "${WORK_DIR}/wayland-protocols/build" "${WORK_DIR}/wayland-protocols" --prefix=/usr/local -Dtests=false
        ninja -C "${WORK_DIR}/wayland-protocols/build"
        ninja -C "${WORK_DIR}/wayland-protocols/build" install
        ldconfig
    fi

    if ! pkg-config --atleast-version=0.46.0 pixman-1; then
        echo "pixman-1 < 0.46.0; building pixman-0.46.4 from source..."
        git clone --depth 1 --branch pixman-0.46.4 https://gitlab.freedesktop.org/pixman/pixman.git "${WORK_DIR}/pixman"
        meson setup "${WORK_DIR}/pixman/build" "${WORK_DIR}/pixman" --prefix=/usr/local -Dtests=disabled -Ddemos=disabled
        ninja -C "${WORK_DIR}/pixman/build"
        ninja -C "${WORK_DIR}/pixman/build" install
        ldconfig
    fi

    echo "wlroots-0.20 not found via pkg-config; building wlroots 0.20 from source..."
    git clone --depth 1 --branch 0.20 https://gitlab.freedesktop.org/wlroots/wlroots.git "${WORK_DIR}/wlroots" \
        || git clone --depth 1 https://gitlab.freedesktop.org/wlroots/wlroots.git "${WORK_DIR}/wlroots"
    meson setup "${WORK_DIR}/wlroots/build" "${WORK_DIR}/wlroots" --prefix=/usr/local --wrap-mode=default -Dbuildtype=release -Dwerror=false -Dexamples=false
    ninja -C "${WORK_DIR}/wlroots/build"
    ninja -C "${WORK_DIR}/wlroots/build" install
    ldconfig
fi

cd "${WORK_DIR}/src"
PKG_VERSION=$(tr -d ' \n' < ztmetro/VERSION 2>/dev/null || echo "0.1.0")
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH=$(detect_deb_arch)

pushd ztmetro >/dev/null
make -j"$(nproc)" "${ZTMETRO_TARGET}" || {
    echo "Fallback: building desktop target..."
    make -j"$(nproc)" desktop
}
popd >/dev/null

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}/usr/local/bin" \
         "${PKG_DIR}/usr/local/sbin" \
         "${PKG_DIR}/usr/share/wayland-sessions" \
         "${PKG_DIR}/usr/local/share/applications" \
         "${PKG_DIR}/usr/local/share/icons/hicolor/scalable/apps" \
         "${PKG_DIR}/usr/local/share/fonts/segoe" \
         "${PKG_DIR}/usr/local/share/fonts/selawik" \
         "${PKG_DIR}/etc/fonts/conf.d"

# Collect all built ELF binaries in ztmetro/
while IFS= read -r -d '' bin; do
    if file "${bin}" | grep -q "ELF"; then
        install -Dm755 "${bin}" "${PKG_DIR}/usr/local/bin/$(basename "${bin}")"
    fi
done < <(find "${WORK_DIR}/src/ztmetro" -maxdepth 2 -type f -executable -print0)

# Session script & desktop entry
[[ -f ztmetro/ztmetro-session ]] && install -Dm755 ztmetro/ztmetro-session "${PKG_DIR}/usr/local/bin/ztmetro-session"
[[ -f ztmetro/desktop/ztmetro.desktop ]] && install -Dm644 ztmetro/desktop/ztmetro.desktop "${PKG_DIR}/usr/share/wayland-sessions/ztmetro.desktop"

# Supporting .desktop files and SVG icons
while IFS= read -r -d '' desktop_file; do
    install -Dm644 "${desktop_file}" "${PKG_DIR}/usr/local/share/applications/$(basename "${desktop_file}")"
done < <(find "${WORK_DIR}/src/ztmetro" -name '*.desktop' ! -path '*/desktop/*' -print0)

while IFS= read -r -d '' svg_file; do
    install -Dm644 "${svg_file}" "${PKG_DIR}/usr/local/share/icons/hicolor/scalable/apps/$(basename "${svg_file}")"
done < <(find "${WORK_DIR}/src/ztmetro" -maxdepth 2 -name '*.svg' -print0)

# Fonts & helper scripts from os/
if [[ -d os/overlay/usr/local/share/fonts/segoe ]]; then
    cp -a os/overlay/usr/local/share/fonts/segoe/*.ttf "${PKG_DIR}/usr/local/share/fonts/segoe/" 2>/dev/null || true
fi
if [[ -d os/fonts/selawik ]]; then
    cp -a os/fonts/selawik/* "${PKG_DIR}/usr/local/share/fonts/selawik/" 2>/dev/null || true
fi
[[ -f os/overlay/etc/fonts/conf.d/45-ztos-segoe.conf ]] && \
    install -Dm644 os/overlay/etc/fonts/conf.d/45-ztos-segoe.conf "${PKG_DIR}/etc/fonts/conf.d/45-ztos-segoe.conf"
[[ -f os/overlay/usr/local/bin/ztos-askpass ]] && \
    install -Dm755 os/overlay/usr/local/bin/ztos-askpass "${PKG_DIR}/usr/local/bin/ztos-askpass"
[[ -f os/overlay/usr/local/bin/ztos-bt-state ]] && \
    install -Dm755 os/overlay/usr/local/bin/ztos-bt-state "${PKG_DIR}/usr/local/bin/ztos-bt-state"

# Bundle locally built wlroots-0.20 / wayland libs if present in /usr/local
mkdir -p "${PKG_DIR}/usr/local/lib/${MULTIARCH}"
for libdir in "/usr/local/lib/${MULTIARCH}" "/usr/local/lib"; do
    if compgen -G "${libdir}/libwlroots-0.20.so*" >/dev/null 2>&1; then
        cp -a "${libdir}"/libwlroots-0.20.so* "${PKG_DIR}/usr/local/lib/${MULTIARCH}/"
    fi
    if compgen -G "${libdir}/libwayland-*.so*" >/dev/null 2>&1; then
        cp -a "${libdir}"/libwayland-*.so* "${PKG_DIR}/usr/local/lib/${MULTIARCH}/"
    fi
    if compgen -G "${libdir}/libxkbcommon*.so*" >/dev/null 2>&1; then
        cp -a "${libdir}"/libxkbcommon*.so* "${PKG_DIR}/usr/local/lib/${MULTIARCH}/"
    fi
    if compgen -G "${libdir}/libpixman-1.so*" >/dev/null 2>&1; then
        cp -a "${libdir}"/libpixman-1.so* "${PKG_DIR}/usr/local/lib/${MULTIARCH}/"
    fi
    if compgen -G "${libdir}/libdrm*.so*" >/dev/null 2>&1; then
        cp -a "${libdir}"/libdrm*.so* "${PKG_DIR}/usr/local/lib/${MULTIARCH}/"
    fi
done

mkdir -p "${PKG_DIR}/etc/ld.so.conf.d"
cat > "${PKG_DIR}/etc/ld.so.conf.d/ztmetro.conf" <<EOF
/usr/local/lib/${MULTIARCH}
/usr/local/lib
EOF

DEPENDS="libc6, libwayland-server0, libwayland-client0, libwayland-egl1, libxkbcommon0, libcairo2, libpangocairo-1.0-0, librsvg2-2, libgdk-pixbuf-2.0-0, libpixman-1-0, libdrm2, libegl1, libgles2, libpulse0, libsystemd0, libjson-c5 | libjson-c4"

create_deb_control \
    "${PKG_DIR}" \
    "ztmetro" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "Zerone Laboratories <noreply@github.com>" \
    "${DEPENDS}" \
    "ztOS ztMETRO Wayland shell (Windows Phone 8.1 look) and supporting apps" \
    "https://github.com/Zerone-Laboratories/ztOS"

cat > "${PKG_DIR}/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
ldconfig
EOF
chmod 0755 "${PKG_DIR}/DEBIAN/postinst"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "ztmetro" "${FULL_VERSION}" "${ARCH}"
