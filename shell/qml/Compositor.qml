// LunaOS Wayland Compositor Root
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell
import LunaOS

WaylandCompositor {
    id: compositor
    socketName: waylandSocketName

    XdgShell {
        onToplevelCreated: (xdgToplevel, xdgSurface) => {
            windows.addWindow(xdgSurface, xdgToplevel)
        }
        onPopupCreated: (popup, xdgSurface) => {
            windows.addWindow(xdgSurface, popup)
        }
    }

    XdgDecorationManagerV1 {
        preferredMode: XdgToplevel.ServerSideDecoration
    }

    WaylandOutput {
        scaleFactor: 1
        automaticFrameCallback: true

        Window {
            id: rootWindow
            visible: true
            // Always match the actual output. Forcing 1440x900 on a portrait
            // panel makes the Dock and half the desktop render off-screen.
            width: Math.max(1, Screen.width)
            height: Math.max(1, Screen.height)
            color: Theme.desktopBg
            flags: Qt.FramelessWindowHint | Qt.Window

            Binding {
                target: Theme
                property: "darkMode"
                value: luna.darkMode
            }
            Binding {
                target: Theme
                property: "accentIndex"
                value: luna.accentIndex
            }
            Binding {
                target: Theme
                property: "reducedTransparency"
                value: luna.reducedTransparency
            }
            Binding {
                target: Theme
                property: "reducedMotion"
                value: luna.reducedMotion
            }

            DesktopSurface {
                id: desktop
                anchors.fill: parent
                externalWindowModel: windows
                opacity: luna.desktopReady ? 1 : 0
                enabled: luna.desktopReady
                Behavior on opacity {
                    NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.OutCubic }
                }
            }

            BootSplash {
                anchors.fill: parent
                running: !luna.desktopReady
                message: luna.bootMessage
            }
        }
    }
}
