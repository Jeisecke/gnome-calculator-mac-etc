#!/bin/bash
#
# Copyright (C) 2026 GNOME Calculator contributors
#
# This program is free software: you can redistribute it and/or modify it under
# the terms of the GNU General Public License as published by the Free Software
# Foundation, either version 3 of the License, or (at your option) any later
# version. See http://www.gnu.org/copyleft/gpl.html the full text of the
# license.
#
set -e

DEPS_PREFIX="${DEPS_PREFIX:-$(brew --prefix 2>/dev/null || echo /usr/local)}"
export PATH="$DEPS_PREFIX/bin:/usr/local/bin:$PATH"

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_DIR"

echo "==> Building project with ninja..."
ninja -C build

echo "==> Ensuring AppIcon.icns exists..."
if [ ! -f "data/AppIcon.icns" ]; then
    python3 -c '
import os, subprocess, cairosvg
svg_path = "data/icons/hicolor/scalable/apps/org.gnome.Calculator.svg"
iconset_dir = "/tmp/Calculator.iconset"
os.makedirs(iconset_dir, exist_ok=True)
sizes = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png"),
]
for size, filename in sizes:
    out_path = os.path.join(iconset_dir, filename)
    cairosvg.svg2png(url=svg_path, write_to=out_path, output_width=size, output_height=size)
os.makedirs("data", exist_ok=True)
subprocess.run(["iconutil", "-c", "icns", iconset_dir, "-o", "data/AppIcon.icns"], check=True)
'
fi

APP="Calculator.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"
SHARE="$RESOURCES/share"

echo "==> Setting up bundle directories..."
mkdir -p "$MACOS"
mkdir -p "$RESOURCES"
mkdir -p "$SHARE/glib-2.0/schemas"
mkdir -p "$SHARE/icons/hicolor"
mkdir -p "$SHARE/icons/Adwaita"

echo "==> Copying binaries..."
cp "build/src/gnome-calculator" "$MACOS/Calculator"
ln -sf "Calculator" "$MACOS/gnome-calculator"
cp "build/src/gcalccmd" "$MACOS/gcalccmd"
chmod +x "$MACOS/Calculator"
chmod +x "$MACOS/gcalccmd"

echo "==> Bundling dynamic libraries into Contents/Frameworks..."
FRAMEWORKS="$CONTENTS/Frameworks"
rm -rf "$FRAMEWORKS"
mkdir -p "$FRAMEWORKS"
DEPS_PREFIX="$DEPS_PREFIX" python3 - <<'PYEOF'
import os, shutil, subprocess

frameworks_dir = os.path.join("Calculator.app", "Contents", "Frameworks")
targets = [
    os.path.join("Calculator.app", "Contents", "MacOS", "Calculator"),
    os.path.join("Calculator.app", "Contents", "MacOS", "gcalccmd"),
]
search_dirs = []
for p in [
    os.environ.get("DEPS_PREFIX", ""),
    "/opt/homebrew",
    "/opt/local",
    "/usr/local",
]:
    if p and os.path.isdir(os.path.join(p, "lib")):
        search_dirs.append(os.path.join(p, "lib"))

def is_system_lib(path):
    return path.startswith("/System/") or path.startswith("/usr/lib/")

def get_deps(binary):
    out = subprocess.check_output(["otool", "-L", binary], text=True)
    deps = []
    for line in out.splitlines()[1:]:
        line = line.strip()
        if not line:
            continue
        dep = line.split(" (", 1)[0]
        deps.append(dep)
    return deps

def resolve_dep(dep, parent_real_dir):
    if is_system_lib(dep):
        return None
    if dep.startswith("@executable_path/") or dep.startswith("@loader_path/"):
        rel = dep.split("/", 1)[1]
        cand = os.path.normpath(os.path.join(parent_real_dir, rel))
        if os.path.isfile(cand):
            return os.path.realpath(cand)
        base = os.path.basename(dep)
        for d in search_dirs:
            c2 = os.path.join(d, base)
            if os.path.isfile(c2):
                return os.path.realpath(c2)
        return None
    if dep.startswith("@rpath/"):
        rel = dep[len("@rpath/"):]
        for d in [parent_real_dir] + search_dirs:
            cand = os.path.join(d, rel)
            if os.path.isfile(cand):
                return os.path.realpath(cand)
            cand2 = os.path.join(d, os.path.basename(rel))
            if os.path.isfile(cand2):
                return os.path.realpath(cand2)
        return None
    if os.path.isfile(dep):
        return os.path.realpath(dep)
    base = os.path.basename(dep)
    for d in search_dirs:
        cand = os.path.join(d, base)
        if os.path.isfile(cand):
            return os.path.realpath(cand)
    return None

copied = {}  # basename -> original_real_dir
queue = [(t, os.path.dirname(os.path.abspath(t))) for t in targets]
visited_bins = set()

while queue:
    bin_path, real_dir = queue.pop(0)
    if bin_path in visited_bins:
        continue
    visited_bins.add(bin_path)
    for dep in get_deps(bin_path):
        if is_system_lib(dep):
            continue
        resolved = resolve_dep(dep, real_dir)
        if not resolved:
            continue
        base = os.path.basename(dep)
        dest = os.path.join(frameworks_dir, base)
        if base not in copied:
            shutil.copy2(resolved, dest)
            os.chmod(dest, 0o755)
            copied[base] = os.path.dirname(resolved)
            queue.append((dest, copied[base]))

# Rewrite install names on all binaries and copied dylibs
all_files = list(targets) + [os.path.join(frameworks_dir, b) for b in sorted(copied)]
for f in all_files:
    os.chmod(f, 0o755)
    base = os.path.basename(f)
    if f.startswith(frameworks_dir):
        subprocess.run(["install_name_tool", "-id", f"@executable_path/../Frameworks/{base}", f], check=True)
    for dep in get_deps(f):
        if is_system_lib(dep):
            continue
        dep_base = os.path.basename(dep)
        if dep_base in copied:
            new_ref = f"@executable_path/../Frameworks/{dep_base}"
            if dep != new_ref:
                subprocess.run(["install_name_tool", "-change", dep, new_ref, f], check=True)

print(f"    Bundled {len(copied)} dynamic libraries.")
PYEOF

echo "==> Copying AppIcon.icns..."
cp "data/AppIcon.icns" "$RESOURCES/AppIcon.icns"

echo "==> Copying schemas and compiling..."
cp data/org.gnome.calculator.gschema.xml "$SHARE/glib-2.0/schemas/"
glib-compile-schemas "$SHARE/glib-2.0/schemas"

echo "==> Compiling and copying translations..."
if command -v msgfmt >/dev/null 2>&1; then
    for po_file in po/*.po; do
        lang="$(basename "$po_file" .po)"
        mkdir -p "$SHARE/locale/$lang/LC_MESSAGES"
        msgfmt -o "$SHARE/locale/$lang/LC_MESSAGES/gnome-calculator.mo" "$po_file"
    done
fi

echo "==> Copying icons..."
cp -R data/icons/hicolor/* "$SHARE/icons/hicolor/"
ADWAITA_ICONS="$DEPS_PREFIX/share/icons/Adwaita"
if [ ! -d "$ADWAITA_ICONS" ] && [ -d "/opt/local/share/icons/Adwaita" ]; then
    ADWAITA_ICONS="/opt/local/share/icons/Adwaita"
fi
if [ ! -d "$ADWAITA_ICONS" ] && [ -d "/usr/local/share/icons/Adwaita" ]; then
    ADWAITA_ICONS="/usr/local/share/icons/Adwaita"
fi
if [ -d "$ADWAITA_ICONS" ]; then
    cp -L "$ADWAITA_ICONS/index.theme" "$SHARE/icons/Adwaita/" 2>/dev/null || true
    if [ -d "$ADWAITA_ICONS/symbolic" ]; then
        cp -R -L "$ADWAITA_ICONS/symbolic" "$SHARE/icons/Adwaita/"
    fi
    if [ -d "$ADWAITA_ICONS/scalable" ]; then
        cp -R -L "$ADWAITA_ICONS/scalable" "$SHARE/icons/Adwaita/"
    fi
    if [ -d "$ADWAITA_ICONS/16x16" ]; then
        cp -R -L "$ADWAITA_ICONS/16x16" "$SHARE/icons/Adwaita/"
    fi
    gtk4-update-icon-cache -t -f "$SHARE/icons/Adwaita" 2>/dev/null || true
fi
gtk4-update-icon-cache -t -f "$SHARE/icons/hicolor" 2>/dev/null || true

echo "==> Signing bundle with ad-hoc signature..."
codesign --force --deep --sign - "$APP"

echo "==> Setting up CLI link 'gcalc'..."
if [ -w "/usr/local/bin" ]; then
    ln -sf "$REPO_DIR/$APP/Contents/MacOS/gcalccmd" /usr/local/bin/gcalc
    echo "    Created /usr/local/bin/gcalc"
fi

echo "==> Bundle ready at $REPO_DIR/$APP"
