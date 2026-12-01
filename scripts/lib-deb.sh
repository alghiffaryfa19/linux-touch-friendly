#!/usr/bin/env bash
set -euo pipefail

# Shared helper functions for building .deb packages in a staging directory.

create_deb_control() {
    local pkg_dir="$1"
    local pkg_name="$2"
    local pkg_version="$3"
    local pkg_arch="$4"
    local pkg_maintainer="$5"
    local pkg_depends="$6"
    local pkg_desc="$7"
    local pkg_homepage="${8:-}"

    mkdir -p "${pkg_dir}/DEBIAN"
    local installed_size
    installed_size=$(du -sk "${pkg_dir}" | awk '{print $1}')

    {
        echo "Package: ${pkg_name}"
        echo "Version: ${pkg_version}"
        echo "Section: x11"
        echo "Priority: optional"
        echo "Architecture: ${pkg_arch}"
        echo "Maintainer: ${pkg_maintainer}"
        if [[ -n "${pkg_depends}" ]]; then
            echo "Depends: ${pkg_depends}"
        fi
        if [[ -n "${pkg_homepage}" ]]; then
            echo "Homepage: ${pkg_homepage}"
        fi
        echo "Installed-Size: ${installed_size}"
        echo "Description: ${pkg_desc}"
    } > "${pkg_dir}/DEBIAN/control"
}

finalize_deb() {
    local pkg_dir="$1"
    local out_dir="$2"
    local pkg_name="$3"
    local pkg_version="$4"
    local pkg_arch="$5"

    mkdir -p "${out_dir}"
    local deb_file="${out_dir}/${pkg_name}_${pkg_version}_${pkg_arch}.deb"
    dpkg-deb --root-owner-group --build "${pkg_dir}" "${deb_file}"
    echo "Built: ${deb_file}"
}

detect_deb_arch() {
    dpkg --print-architecture
}

ensure_rust_toolchain() {
    if ! command -v cargo >/dev/null 2>&1; then
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
        # shellcheck disable=SC1091
        source "${HOME}/.cargo/env"
    fi
}
