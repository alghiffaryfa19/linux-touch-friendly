#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib-deb.sh
source "${SCRIPT_DIR}/lib-deb.sh"

REPO_URL="${MEOWSHELL_REPO_URL:-https://github.com/MeowArch-open/MeowShell_Mobile.git}"
REPO_BRANCH="${MEOWSHELL_REPO_BRANCH:-main}"
WORK_DIR="${WORK_DIR:-/tmp/build-meowshell}"
OUT_DIR="${OUT_DIR:-${PWD}/dist}"

rm -rf "${WORK_DIR}"
mkdir -p "${WORK_DIR}"
git clone --depth 1 --branch "${REPO_BRANCH}" "${REPO_URL}" "${WORK_DIR}/src"

cd "${WORK_DIR}/src"
PKG_VERSION=$(tr -d ' \n' < VERSION 2>/dev/null || echo "0.1.0")
GIT_SHA=$(git rev-parse --short HEAD)
FULL_VERSION="${PKG_VERSION}+git${GIT_SHA}"
ARCH="all"

PKG_DIR="${WORK_DIR}/pkg"
mkdir -p "${PKG_DIR}"
make install DESTDIR="${PKG_DIR}" PREFIX=/usr SYSCONFDIR=/etc

DEPENDS="python3, python3-pyside6.qtcore | python3-pyside6, kwin-wayland, qml6-module-org-kde-kirigami | qml-module-org-kde-kirigami2, liblayershellqtinterface6 | liblayershellqtinterface5, dbus, systemd"

create_deb_control \
    "${PKG_DIR}" \
    "meowshell" \
    "${FULL_VERSION}" \
    "${ARCH}" \
    "MeowArch-open <noreply@github.com>" \
    "${DEPENDS}" \
    "Android-like mobile shell layer on top of KDE Plasma/KWin" \
    "https://github.com/MeowArch-open/MeowShell_Mobile"

finalize_deb "${PKG_DIR}" "${OUT_DIR}" "meowshell" "${FULL_VERSION}" "${ARCH}"
