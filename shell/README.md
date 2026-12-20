# LunaOS Desktop Shell (`shell/`)

Native **Qt 6 / QML / C++20 Wayland compositor** for LunaOS, structured after the same Qt 6 architecture as `brainos-desktop`.

> **Design note:** The shell delivers a polished, macOS-caliber desktop experience (thin translucent top menu bar, floating parabolic glass dock, rounded windows with left-aligned traffic-light controls, Spotlight search, Control Center, and vibrancy sidebars) using original LunaOS visual assets and zero Apple trademarks. The shell runs unprivileged and never enforces security boundaries itself; sample data is displayed until wired to `luna-portald` over an authenticated Unix-domain socket.

## Structure

- `CMakeLists.txt` — Qt 6.4+ CMake build (`Core`, `Gui`, `Qml`, `Quick`, `QuickControls2`, `WaylandCompositor`, `ShaderTools`)
- `src/main.cpp` — Compositor entrypoint with `--socket-name`, `--preview-windows`, and `--screenshot <path>` support
- `src/common/` — `LunaState`, `PermissionBrokerModel`, `WindowModel`, `IconProvider`
- `qml/Compositor.qml` — `WaylandCompositor`, `XdgShell`, `XdgDecorationManagerV1`, `WaylandOutput`
- `qml/theme/Theme.qml` — Singleton design tokens (Dark & Light, 4 accent palettes, glass materials, reduced transparency & reduced motion)
- `qml/components/LiquidGlass.qml` + `qml/shaders/liquidglass.frag` — wallpaper sampling, compact blur, subtle edge refraction and specular tint
- `qml/components/CursorHalo.qml` — pointer halo without replacing the native Wayland cursor
- `qml/system/` — `MenuBar.qml`, `ControlCenter.qml`, `Spotlight.qml`, `PermissionDialog.qml`
- `qml/dock/Dock.qml` — Floating frosted glass dock with hover magnification & running indicators
- `qml/windows/AppWindow.qml` — Rounded window frame with left-aligned traffic-light controls & corner resize
- `qml/pages/` — `PrivacyCenterPage.qml`, `FilesPage.qml`, `TerminalPage.qml`, `SettingsPage.qml`, `AboutPage.qml`
- `qml/assets/` — Original LunaOS crescent mark, SVG wallpapers (*Midnight Tide*, *Lunar Horizon*, *Silver Mist*), and vector icons
- `packaging/` — `lunaos-session` wrapper and hardened systemd unit (`NoNewPrivileges=yes`, `ProtectSystem=strict`)

## Build on Linux (Qt 6.4+)

```sh
sudo apt install cmake ninja-build g++ \
  qt6-base-dev qt6-declarative-dev qt6-wayland-dev qt6-wayland qt6-wayland-dev-tools qt6-shadertools-dev

cmake -S shell -B shell/build -G Ninja
cmake --build shell/build
```

## Capture a live compositor screenshot

```sh
QT_QPA_PLATFORM=offscreen ./shell/build/lunaos-desktop \
  --preview-windows \
  --screenshot lunaos-desktop.png \
  --screenshot-delay 2600
```

## Static validation (no Qt required)

```sh
python3 shell/tests/validate_qml_shell.py
```

## Liquid Glass and motion

The dock, menu/status rail, Control Center and Spotlight share a shader-backed glass
material. It samples the wallpaper beneath each surface, applies a compact blur and
small edge refraction, then layers tint and a specular hairline. The capture source is
the wallpaper image rather than the entire compositor scene, avoiding recursive
self-capture; it does not claim to blur arbitrary Wayland client surfaces.

Dock icons magnify continuously according to pointer distance and settle with spring
motion. Hover labels and running indicators are animated. A non-interactive pointer
halo follows the cursor while native Wayland cursor-shape requests remain visible.

Reduced transparency replaces the sampled shader with a solid material. Reduced motion
turns off spring travel and pointer-follow easing. Glass is concentrated on navigation
and transient controls rather than covering all app content.
