// LunaOS Theme Singleton — crystal glass, quiet contrast and fluid motion.
// SPDX-License-Identifier: GPL-3.0-only
pragma Singleton
import QtQuick

QtObject {
    id: theme
    property bool darkMode: true
    property int accentIndex: 0
    property bool reducedTransparency: false
    property bool reducedMotion: false

    readonly property color desktopBg: darkMode ? "#07132D" : "#DCE6F5"
    readonly property color menuBarBg: reducedTransparency ? (darkMode ? "#131926" : "#F5F7FB") : (darkMode ? "#2E09132B" : "#44FFFFFF")
    readonly property color menuBarBorder: darkMode ? "#1EFFFFFF" : "#180F172A"
    readonly property color windowBg: reducedTransparency ? (darkMode ? "#181D2B" : "#F8FAFC") : (darkMode ? "#CC141B2D" : "#DAFFFFFF")
    readonly property color sidebarBg: reducedTransparency ? (darkMode ? "#131826" : "#EDF2F9") : (darkMode ? "#660E1528" : "#80FFFFFF")
    readonly property color cardBg: darkMode ? "#18FFFFFF" : "#B8FFFFFF"
    readonly property color cardBgHover: darkMode ? "#26FFFFFF" : "#DCFFFFFF"
    readonly property color controlBg: darkMode ? "#22FFFFFF" : "#140F172A"
    readonly property color controlBgHover: darkMode ? "#32FFFFFF" : "#220F172A"

    readonly property color glassTint: reducedTransparency ? (darkMode ? "#EE1B2437" : "#F2F7FAFF") : (darkMode ? "#4D15233D" : "#58FFFFFF")
    readonly property color solidGlassTint: darkMode ? "#EE1B2437" : "#F2F7FAFF"
    readonly property color menuGlassTint: reducedTransparency ? (darkMode ? "#F2141B2C" : "#EDF7FAFF") : (darkMode ? "#31131B30" : "#2EFFFFFF")
    readonly property color dockGlassTint: reducedTransparency ? (darkMode ? "#E6212B40" : "#F0F7FAFF") : (darkMode ? "#65121E38" : "#70FFFFFF")
    readonly property color popoverGlassTint: reducedTransparency ? (darkMode ? "#F21B2437" : "#F3F7FAFF") : (darkMode ? "#A51B2A45" : "#BDEAF2FF")
    readonly property color windowGlassTint: darkMode ? "#C9111D32" : "#D8FFFFFF"
    readonly property color glassTileTint: darkMode ? "#36FFFFFF" : "#70FFFFFF"
    readonly property color tooltipGlassTint: darkMode ? "#D91A263B" : "#E8FFFFFF"
    readonly property color glassEdge: darkMode ? "#60FFFFFF" : "#9BFFFFFF"
    readonly property color glassEdgeStrong: darkMode ? "#A8FFFFFF" : "#D8FFFFFF"
    readonly property color glassTopSheen: darkMode ? "#20FFFFFF" : "#55FFFFFF"
    readonly property color glassBottomShade: darkMode ? "#18030A18" : "#120F172A"
    readonly property color glassSpecular: darkMode ? "#9AFFFFFF" : "#E8FFFFFF"
    readonly property color glassDivider: darkMode ? "#48FFFFFF" : "#5A334155"
    readonly property color cursorHaloFill: darkMode ? "#1AFFFFFF" : "#180A84FF"
    readonly property color cursorHaloEdge: darkMode ? "#BFFFFFFF" : "#BA0A84FF"
    readonly property color cursorHaloDot: darkMode ? "#EFFFFFFF" : "#FF0A84FF"
    readonly property color scrim: darkMode ? "#52030A18" : "#380C172A"

    readonly property color dockBg: reducedTransparency ? (darkMode ? "#1A2133" : "#EDF2F8") : (darkMode ? "#4D121E3A" : "#66FFFFFF")
    readonly property color dockBorder: darkMode ? "#52FFFFFF" : "#99FFFFFF"
    readonly property color specularHighlight: darkMode ? "#5EFFFFFF" : "#DDF5FBFF"
    readonly property color border: darkMode ? "#26FFFFFF" : "#1E0F172A"
    readonly property color borderStrong: darkMode ? "#42FFFFFF" : "#300F172A"
    readonly property color shadow: darkMode ? "#99000000" : "#300F172A"

    readonly property color text: darkMode ? "#F8FAFC" : "#0F172A"
    readonly property color textMuted: darkMode ? "#B6C0D2" : "#475569"
    readonly property color textDim: darkMode ? "#828DA3" : "#64748B"
    readonly property color accent: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158"][clamp(accentIndex, 0, 3)]
    readonly property color accentSoft: ["#380A84FF", "#3432ADE6", "#385E5CE6", "#3430D158"][clamp(accentIndex, 0, 3)]
    readonly property color accentText: "#FFFFFF"

    readonly property color ok: darkMode ? "#30D158" : "#248A3D"
    readonly property color okSoft: darkMode ? "#2430D158" : "#1F248A3D"
    readonly property color warn: darkMode ? "#FF9F0A" : "#C96A00"
    readonly property color warnSoft: darkMode ? "#26FF9F0A" : "#1FFF9F0A"
    readonly property color danger: darkMode ? "#FF453A" : "#D70015"
    readonly property color dangerSoft: darkMode ? "#24FF453A" : "#1DD70015"
    readonly property color vmPurple: darkMode ? "#BF5AF2" : "#8944AB"
    readonly property color vmPurpleSoft: darkMode ? "#24BF5AF2" : "#1F8944AB"

    readonly property color trafficClose: "#FF5F57"
    readonly property color trafficMin: "#FEBC2E"
    readonly property color trafficZoom: "#28C840"
    readonly property color trafficInactive: darkMode ? "#4D5566" : "#CBD5E1"

    readonly property int menuBarHeight: 34
    readonly property int dockHeight: 86
    readonly property int titleBarHeight: 46
    readonly property int windowRadius: 22
    readonly property int panelRadius: 20
    readonly property int cardRadius: 16
    readonly property int sp1: 4
    readonly property int sp2: 8
    readonly property int sp3: 12
    readonly property int sp4: 16
    readonly property int sp5: 20
    readonly property int sp6: 24

    readonly property int motionFast: reducedMotion ? 0 : 150
    readonly property int motionNormal: reducedMotion ? 0 : 260
    readonly property int motionSlow: reducedMotion ? 0 : 420

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrains Mono"

    function clamp(value, minVal, maxVal) {
        return Math.max(minVal, Math.min(maxVal, value))
    }
}
