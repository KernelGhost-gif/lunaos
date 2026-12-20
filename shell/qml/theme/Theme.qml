// LunaOS Theme Singleton — macOS-caliber visual tokens (Dark & Light)
// SPDX-License-Identifier: GPL-3.0-only
pragma Singleton
import QtQuick

QtObject {
    id: theme

    property bool darkMode: true
    property int accentIndex: 0
    property bool reducedTransparency: false
    property bool reducedMotion: false

    // Adaptive glass surfaces
    readonly property color desktopBg: darkMode ? "#060B18" : "#DCE5F2"
    readonly property color menuBarBg: reducedTransparency
        ? (darkMode ? "#111622" : "#F3F6FA")
        : (darkMode ? "#B8121726" : "#CCF5F7FB")
    readonly property color menuBarBorder: darkMode ? "#26FFFFFF" : "#1A0F172A"

    readonly property color windowBg: reducedTransparency
        ? (darkMode ? "#181C26" : "#F8FAFC")
        : (darkMode ? "#EB161B28" : "#F0FAFBFE")
    readonly property color sidebarBg: reducedTransparency
        ? (darkMode ? "#121620" : "#EEF2F7")
        : (darkMode ? "#C40F1420" : "#D6EAEFF6")
    readonly property color cardBg: darkMode ? "#1FFFFFFF" : "#CCFFFFFF"
    readonly property color cardBgHover: darkMode ? "#2BFFFFFF" : "#EEFFFFFF"
    readonly property color controlBg: darkMode ? "#22FFFFFF" : "#140F172A"
    readonly property color controlBgHover: darkMode ? "#30FFFFFF" : "#220F172A"

    readonly property color dockBg: reducedTransparency
        ? (darkMode ? "#171B26" : "#EEF2F7")
        : (darkMode ? "#88151B2C" : "#9EFFFFFF")
    readonly property color dockBorder: darkMode ? "#38FFFFFF" : "#66FFFFFF"
    readonly property color specularHighlight: darkMode ? "#42FFFFFF" : "#AAFFFFFF"

    readonly property color border: darkMode ? "#24FFFFFF" : "#1F0F172A"
    readonly property color borderStrong: darkMode ? "#3BFFFFFF" : "#330F172A"
    readonly property color shadow: darkMode ? "#88000000" : "#360F172A"

    // Typography hierarchy
    readonly property color text: darkMode ? "#F5F7FC" : "#0F172A"
    readonly property color textMuted: darkMode ? "#A8B2C6" : "#475569"
    readonly property color textDim: darkMode ? "#7B8599" : "#64748B"

    // Semantic accents (0: Sapphire, 1: Cyan, 2: Indigo, 3: Emerald)
    readonly property color accent: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158"][clamp(accentIndex, 0, 3)]
    readonly property color accentSoft: ["#2E0A84FF", "#2E32ADE6", "#2E5E5CE6", "#2E30D158"][clamp(accentIndex, 0, 3)]
    readonly property color accentText: "#FFFFFF"

    // Classic refined semantic status colors
    readonly property color ok: darkMode ? "#30D158" : "#248A3D"
    readonly property color okSoft: darkMode ? "#2930D158" : "#22248A3D"
    readonly property color warn: darkMode ? "#FF9F0A" : "#C96A00"
    readonly property color warnSoft: darkMode ? "#2BFF9F0A" : "#22FF9F0A"
    readonly property color danger: darkMode ? "#FF453A" : "#D70015"
    readonly property color dangerSoft: darkMode ? "#2BFF453A" : "#20D70015"
    readonly property color vmPurple: darkMode ? "#BF5AF2" : "#8944AB"
    readonly property color vmPurpleSoft: darkMode ? "#2BBF5AF2" : "#228944AB"

    // Window traffic-light tones
    readonly property color trafficClose: "#FF5F57"
    readonly property color trafficMin: "#FEBC2E"
    readonly property color trafficZoom: "#28C840"
    readonly property color trafficInactive: darkMode ? "#4D5566" : "#CBD5E1"

    // Metrics (macOS proportions)
    readonly property int menuBarHeight: 30
    readonly property int dockHeight: 68
    readonly property int titleBarHeight: 40
    readonly property int windowRadius: 16
    readonly property int panelRadius: 14
    readonly property int cardRadius: 11

    // Spacing grid
    readonly property int sp1: 4
    readonly property int sp2: 8
    readonly property int sp3: 12
    readonly property int sp4: 16
    readonly property int sp5: 20
    readonly property int sp6: 24

    // Motion
    readonly property int motionFast: reducedMotion ? 0 : 140
    readonly property int motionNormal: reducedMotion ? 0 : 220
    readonly property int motionSlow: reducedMotion ? 0 : 340

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrains Mono"

    function clamp(value, minVal, maxVal) {
        return Math.max(minVal, Math.min(maxVal, value))
    }
}
