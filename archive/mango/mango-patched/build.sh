#!/bin/sh
# Rebuild the patched mango for the mango version that dnf has installed.
# Run after every mango update. Builds in a throwaway Fedora container and
# installs nothing on the host except ~/.local/libexec/mango-patched.
#
# Patches (mango-<version>.patch next to this script):
#   - no wallpaper copy in the workspace overview cards
#   - focus_gradient=colour,colour[,colour[,colour[,colour]]],angle  (gradient focus border)
# The gradient needs scenefx newer than the released 0.5, so scenefx is built
# from the pinned commit below and linked in statically.
set -e
scenefx_commit=40c7188fe44e0701987ae690f7bbef7376efa8d4

here=$(cd "$(dirname "$0")" && pwd)
ver=$(rpm -q --qf '%{VERSION}' mangowm)
rel=$(rpm -E %fedora)
patch_file=$here/mango-$ver.patch
[ -f "$patch_file" ] || { echo "no patch for mango $ver: port $(ls "$here"/mango-*.patch) first" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/mango/subprojects/scenefx"

curl -fsSL "https://github.com/mangowm/mango/archive/refs/tags/$ver.tar.gz" | tar xz -C "$work/mango" --strip-components=1
patch -d "$work/mango" -p1 < "$patch_file"
curl -fsSL "https://github.com/wlrfx/scenefx/archive/$scenefx_commit.tar.gz" | tar xz -C "$work/mango/subprojects/scenefx" --strip-components=1
printf '[wrap-file]\ndirectory = scenefx\n\n[provide]\ndependency_names = scenefx-0.5\n' > "$work/mango/subprojects/scenefx.wrap"

podman run --rm -v "$work:/work:Z" "registry.fedoraproject.org/fedora:$rel" sh -ec '
    dnf -y -q install gcc meson ninja-build pkgconf-pkg-config findutils wlroots-devel \
        libinput-devel libxkbcommon-devel wayland-devel wayland-protocols-devel pcre2-devel \
        pixman-devel cjson-devel pango-devel libdrm-devel mesa-libGLES-devel mesa-libEGL-devel \
        mesa-libgbm-devel lcms2-devel libxcb-devel xcb-util-wm-devel
    cd /work/mango
    meson setup build --prefix=/usr --buildtype=plain --force-fallback-for=scenefx-0.5 \
        -Dscenefx:default_library=static -Dscenefx:examples=false -Dscenefx:werror=false
    ninja -C build'
install -D -m 755 "$work/mango/build/mango" "$HOME/.local/libexec/mango-patched"
"$HOME/.local/libexec/mango-patched" -v
