# Calculator (Community Fork of GNOME Calculator)

An enhanced cross-platform (macOS, Linux, Windows) fork of [GNOME Calculator](https://gitlab.gnome.org/GNOME/gnome-calculator) with full LaTeX input support, configurable scientific vs. normal notation, dot-decimal normalization with smart Copy/Paste, and native macOS integration.

> **Fork & License Notice:**
> This project is an unofficial community fork of GNOME Calculator and is **not** affiliated with or endorsed by The GNOME Project.
> It is licensed under the **GNU General Public License v3.0 or later (GPL-3.0-or-later)** — see [COPYING](COPYING) for full license terms. All upstream copyright notices are preserved, and all modifications in this fork are released under the same GPL-3.0-or-later license.

## Key Additions in This Fork

- **Full LaTeX Input & Auto-Completion**
  - Fractions (`\frac`, `\dfrac`, `\tfrac`, `\cfrac`, `\frac12`), roots (`\sqrt`, `\sqrt[n]{}`), powers (`2^{3+1}`, `10^{-7}`), logarithms (`\log_{2}(8)`, `\ln`, `\lg`), trigonometry (`\sin^{-1}`, `\sin^2(30)`, `\arcsin`, `\cot`, `\sec`, `\csc`), binomials (`\binom{n}{k}`, `{a \choose b}`), finite sums & products (`\sum_{i=1}^{n}`, `\prod_{k=1}^{n}`), and definite numerical integration (`\int_{a}^{b} expr \, dx`).
  - Interactive `\` LaTeX auto-completion popup in the equation editor.
- **Scientific vs. Normal Notation Setting**
  - Switch directly in **Preferences → Number Format** (or macOS menu **View → Number Format**) between *Automatic*, *Normal (`0.000001`)*, *Scientific (`1×10⁻⁷`)*, and *Engineering (`100×10⁻⁹`)*.
- **Dot Decimal Separator & Smart Copy/Paste**
  - Uses `.` consistently as decimal separator.
  - **Paste** automatically normalizes German/English numbers (`3,14`, `1.234,56`, `1,234.56`, `1,234,567`), ASCII scientific notation (`1e-7`, `2.5E+3`), and LaTeX without breaking multi-argument functions like `\gcd(12, 18)`.
  - **Copy** exports clean ASCII (`-` and `.`), plus **Copy as LaTeX** (`Cmd+Shift+C` / `Ctrl+Shift+C`) and **Copy with Comma (DE)** (`1E-7`, `3,14`).
- **Native macOS Integration**
  - Native macOS menu bar, Touch Bar with visual configurator and live base/mode sync, Finder `.app` bundling (`./package-app.sh`), and German localization inside the bundle.

## Building & Testing

### Linux (Debian/Ubuntu/Fedora)

```bash
meson setup build
ninja -C build
meson test -C build --print-errorlogs
```

### macOS (Homebrew)

Dependencies: `meson`, `ninja`, `vala`, `gtk4`, `libadwaita`, `gtksourceview5`, `libsoup`, `libxml2`, `mpfr`, `libmpc`, `gmp`, `libgee`, `blueprint-compiler`, `gettext`.

```bash
meson setup build
ninja -C build
meson test -C build --print-errorlogs
./package-app.sh   # Builds Calculator.app bundle and links 'gcalc' CLI
```

### Windows (MSYS2 / MinGW64)

```bash
meson setup build
ninja -C build
meson test -C build --print-errorlogs
```

## Upstream Links

- Original GNOME Calculator: <https://gitlab.gnome.org/GNOME/gnome-calculator>
- GNOME Calculator Homepage: <https://apps.gnome.org/Calculator>
