import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "TaskbarModel.js" as Model

// Apple Liquid Glass Top Navigation Bar with Live System Telemetry,
// Unified Active-App + Window Controls Capsule, and Custom Widgets.
PanelWindow {
  id: topWin

  property var taskbarRoot: null
  property var metrics: null

  readonly property var monitor: Hyprland.monitorFor(screen)
  readonly property var activeWorkspace: monitor ? monitor.activeWorkspace : null
  readonly property int activeWorkspaceId: activeWorkspace ? activeWorkspace.id : 1
  readonly property bool isFloatingBar: taskbarRoot ? taskbarRoot.floating : false

  readonly property int fullscreenMode: {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var ht = toplevels[i]
      if (!ht.workspace || ht.workspace.id !== activeWorkspaceId) continue
      var ipc = ht.lastIpcObject
      mode = Math.max(mode, ipc && ipc.fullscreen ? ipc.fullscreen : 0)
    }
    return mode
  }

  // Per-monitor focused toplevel (falls back to globally activated on single-monitor).
  readonly property var focusedToplevel: {
    var toplevels = Hyprland.toplevels.values
    var fallback = null
    for (var i = 0; i < toplevels.length; i++) {
      var ht = toplevels[i]
      if (!ht.wayland || !ht.wayland.activated) continue
      if (ht.workspace && ht.workspace.id === activeWorkspaceId) return ht
      if (!fallback) fallback = ht
    }
    return fallback
  }

  readonly property bool focusedMaximized: {
    if (!focusedToplevel || !focusedToplevel.lastIpcObject) return false
    var ipc = focusedToplevel.lastIpcObject
    if (Number(ipc.fullscreen || 0) === 1) return true
    var tags = ipc.tags || []
    for (var i = 0; i < tags.length; i++) {
      if (String(tags[i]).replace(/\*$/, "") === "varx-maximized") return true
    }
    return false
  }

  readonly property string activeTitle: {
    if (!focusedToplevel || !focusedToplevel.wayland) return "Windows Desktop"
    var t = Model.plainText(focusedToplevel.wayland.title || focusedToplevel.wayland.appId, 32)
    return t || "Windows Desktop"
  }

  readonly property string activeAppIcon: {
    if (!focusedToplevel || !focusedToplevel.wayland || !taskbarRoot) return ""
    var appId = focusedToplevel.wayland.appId
    var entry = taskbarRoot.entryForAppId(appId)
    var key = entry ? entry.id : appId
    return taskbarRoot.iconPathFor({ key: key })
  }

  readonly property string surfaceMode: taskbarRoot ? taskbarRoot.surfaceMode : "glass"
  readonly property bool barEnabled: taskbarRoot ? (taskbarRoot.showTopBar && !taskbarRoot.barHidden && fullscreenMode < 2) : true
  readonly property bool isAutoHide: taskbarRoot ? taskbarRoot.topBarHideMode === "autohide" : false

  property bool edgeRevealed: false
  property bool holdOpen: false
  readonly property bool anyPopupOpen: metricsOpen || notesOpen || timerMenuOpen || topContextMenu.open || snapPopup.open || controlCenter.open
  readonly property bool pointerOnTop: topBarHover.hovered || topCushionHover.hovered || topEdgeHover.hovered
  readonly property bool tucked: barEnabled && isAutoHide && !(edgeRevealed || pointerOnTop || anyPopupOpen || holdOpen)
  readonly property bool topShown: barEnabled && !tucked

  function pulseHoldOpen(ms) {
    holdOpen = true
    topHoldTimer.interval = ms || 1500
    topHoldTimer.restart()
  }

  Timer {
    id: topHoldTimer
    interval: 1500
    onTriggered: {
      topWin.holdOpen = false
      if (topWin.isAutoHide && !topWin.pointerOnTop) topHideGraceTimer.restart()
    }
  }

  Timer {
    id: topHideGraceTimer
    interval: 1250
    onTriggered: {
      if (!topWin.pointerOnTop && !topWin.anyPopupOpen && !topWin.holdOpen) {
        topWin.edgeRevealed = false
      }
    }
  }

  onPointerOnTopChanged: {
    if (pointerOnTop) {
      topHideGraceTimer.stop()
      edgeRevealed = true
    } else if (isAutoHide) {
      topHideGraceTimer.restart()
    }
  }

  onAnyPopupOpenChanged: {
    if (!anyPopupOpen && isAutoHide && !pointerOnTop) topHideGraceTimer.restart()
  }

  readonly property int barH: isFloatingBar ? 42 : 34
  readonly property int cushionPx: 14

  visible: barEnabled
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "varx-topbar"
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: (barEnabled && !isAutoHide) ? ExclusionMode.Normal : ExclusionMode.Ignore
  exclusiveZone: (barEnabled && !isAutoHide) ? barH : 0

  anchors {
    top: true
    left: true
    right: true
  }
  implicitHeight: barH + cushionPx

  mask: Region {
    item: topWin.topShown ? topHoverEnvelope : null
    Region { item: (topWin.barEnabled && topWin.tucked) ? topEdgeTrigger : null }
  }

  // Calm slide-up / fade-out motion matching the bottom taskbar
  property real hideSlideY: topWin.topShown ? 0 : -(barH + 10)
  property real hideOpacity: topWin.topShown ? 1.0 : 0.0

  Behavior on hideSlideY {
    NumberAnimation {
      duration: Style.duration(topWin.topShown ? 210 : 420)
      easing.type: topWin.topShown ? Easing.Bezier : Easing.InOutCubic
      easing.bezierCurve: Style.easeOut
    }
  }
  Behavior on hideOpacity {
    NumberAnimation {
      duration: Style.duration(topWin.topShown ? 180 : 380)
      easing.type: Easing.OutCubic
    }
  }

  // Inward 14px hover cushion while open
  Item {
    id: topHoverEnvelope
    anchors.left: topBarSurface.left
    anchors.right: topBarSurface.right
    anchors.top: parent.top
    height: topWin.barH + (topWin.isAutoHide ? topWin.cushionPx : 0)

    HoverHandler { id: topCushionHover }
  }

  // 6px top screen edge reveal trigger while tucked
  Item {
    id: topEdgeTrigger
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    height: 6

    HoverHandler { id: topEdgeHover }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.NoButton
      onEntered: {
        topHideGraceTimer.stop()
        topWin.edgeRevealed = true
      }
    }
  }

  readonly property color bgBase: Commons.Color.bar.background
  readonly property color fgColor: Commons.Color.bar.text
  readonly property color accentColor: Commons.Color.accent
  readonly property color urgentColor: Commons.Color.urgent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45

  readonly property color surfaceFill: {
    if (surfaceMode === "clear") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.0)
    if (surfaceMode === "glass") return "transparent"
    if (surfaceMode === "blurred") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.68)
    return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 1.0)
  }

  // Apple HIG: ZERO nested bordered boxes at rest! Transparent idle state, subtle wash only on hover/active.
  readonly property color idleItemFill: "transparent"
  readonly property color hoverWash: darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
  readonly property color activeWash: darkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09)
  readonly property color dividerColor: darkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.10)
  readonly property color glassPillBorder: darkTheme
    ? Qt.rgba(1, 1, 1, surfaceMode === "glass" ? 0.18 : 0.10)
    : Qt.rgba(0, 0, 0, 0.10)
  readonly property color specularRim: darkTheme ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)

  readonly property color popupSurface: Qt.rgba(
    Commons.Color.popups.background.r,
    Commons.Color.popups.background.g,
    Commons.Color.popups.background.b,
    surfaceMode === "opaque" ? 0.98 : 0.90
  )

  // Focus / Pomodoro Timer State
  property int timerSecondsLeft: 25 * 60
  property int timerPresetSeconds: 25 * 60
  property bool timerRunning: false

  function formatTimer(secs) {
    var m = Math.floor(secs / 60)
    var s = secs % 60
    return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
  }

  Timer {
    interval: 1000
    repeat: true
    running: topWin.timerRunning
    onTriggered: {
      if (topWin.timerSecondsLeft > 1) {
        topWin.timerSecondsLeft--
      } else {
        topWin.timerSecondsLeft = 0
        topWin.timerRunning = false
        if (topWin.taskbarRoot)
          topWin.taskbarRoot.run("omarchy-notification-send 'Focus Timer' 'Session complete! Take a short break.'")
      }
    }
  }

  // Quick Scratchpad Notes Persistence (clean unidirectional sync)
  readonly property string notesPath: Quickshell.env("HOME") + "/.config/omarchy/varx-notes.txt"
  property string notesContent: ""
  property bool _syncingNotes: false

  FileView {
    id: notesFile
    path: topWin.notesPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var diskText = text()
      if (diskText !== topWin.notesContent) {
        topWin._syncingNotes = true
        topWin.notesContent = diskText
        if (noteEdit.text !== diskText) noteEdit.text = diskText
        topWin._syncingNotes = false
      }
    }
  }

  Timer {
    id: notesSaveDebounce
    interval: 450
    repeat: false
    onTriggered: {
      var tmp = topWin.notesPath + ".tmp"
      var cmd = "mkdir -p " + Util.shellQuote(Quickshell.env("HOME") + "/.config/omarchy")
        + " && printf '%s' " + Util.shellQuote(topWin.notesContent) + " > " + Util.shellQuote(tmp)
        + " && mv " + Util.shellQuote(tmp) + " " + Util.shellQuote(topWin.notesPath)
      Util.execDetached(cmd)
    }
  }

  // Active MPRIS Player
  readonly property var activePlayer: {
    var players = Mpris.players ? Mpris.players.values : []
    if (!players || players.length === 0) return null
    for (var i = 0; i < players.length; i++) {
      if (players[i] && players[i].isPlaying) return players[i]
    }
    return players[0] || null
  }

  // Popup toggles (only one open at a time)
  property bool metricsOpen: false
  property bool notesOpen: false
  property bool timerMenuOpen: false

  onMetricsOpenChanged: {
    if (metrics) metrics.expanded = metricsOpen
  }
  onNotesOpenChanged: {
    if (notesOpen) {
      notesPopup.beginFocusPrime()
    } else {
      notesPopup.endFocusPrime()
    }
  }

  function closeAllPopups() {
    metricsOpen = false
    notesOpen = false
    timerMenuOpen = false
    snapOpenTimer.stop()
    snapCloseTimer.stop()
    snapPopup.close()
    controlCenter.close()
    topContextMenu.close()
  }

  onFocusedToplevelChanged: {
    if (!focusedToplevel && snapPopup.open) snapPopup.close()
  }

  function openTopContextMenu(xPos) {
    closeAllPopups()
    if (!taskbarRoot) return
    topContextMenu.present(xPos, topBarSurface.y + topBarSurface.height + 6, 266, [
      { kind: "header", label: "APPEARANCE" },
      {
        kind: "segmented",
        options: [
          { label: "Glass", selected: taskbarRoot.surfaceMode === "glass", onTriggered: function() { taskbarRoot.updateSetting({ surfaceMode: "glass" }); openTopContextMenu(xPos) } },
          { label: "Blur", selected: taskbarRoot.surfaceMode === "blurred", onTriggered: function() { taskbarRoot.updateSetting({ surfaceMode: "blurred" }); openTopContextMenu(xPos) } },
          { label: "Clear", selected: taskbarRoot.surfaceMode === "clear", onTriggered: function() { taskbarRoot.updateSetting({ surfaceMode: "clear" }); openTopContextMenu(xPos) } },
          { label: "Solid", selected: taskbarRoot.surfaceMode === "opaque", onTriggered: function() { taskbarRoot.updateSetting({ surfaceMode: "opaque" }); openTopContextMenu(xPos) } }
        ]
      },
      { kind: "header", label: "TOP BAR VISIBILITY" },
      {
        kind: "segmented",
        options: [
          { label: "Locked", selected: taskbarRoot.topBarHideMode === "locked", onTriggered: function() { taskbarRoot.updateSetting({ topBarHideMode: "locked" }); openTopContextMenu(xPos) } },
          { label: "Auto-Hide", selected: taskbarRoot.topBarHideMode === "autohide", onTriggered: function() { taskbarRoot.updateSetting({ topBarHideMode: "autohide" }); topWin.pulseHoldOpen(1800); openTopContextMenu(xPos) } }
        ]
      },
      { kind: "separator" },
      { kind: "header", label: "TOP NAVBAR WIDGETS" },
      { kind: "toggle", icon: "\u{F035B}", label: "System Metrics", checked: taskbarRoot.showMetrics, keepOpen: true, onTriggered: function() { taskbarRoot.updateSetting({ showMetrics: !taskbarRoot.showMetrics }); openTopContextMenu(xPos) } },
      { kind: "toggle", icon: "\u{F03E4}", label: "Media Player", checked: taskbarRoot.showMedia, keepOpen: true, onTriggered: function() { taskbarRoot.updateSetting({ showMedia: !taskbarRoot.showMedia }); openTopContextMenu(xPos) } },
      { kind: "toggle", icon: "\u{F051F}", label: "Focus Timer", checked: taskbarRoot.showTimer, keepOpen: true, onTriggered: function() { taskbarRoot.updateSetting({ showTimer: !taskbarRoot.showTimer }); openTopContextMenu(xPos) } },
      { kind: "toggle", icon: "\u{F09A4}", label: "Quick Notes", checked: taskbarRoot.showNotes, keepOpen: true, onTriggered: function() { taskbarRoot.updateSetting({ showNotes: !taskbarRoot.showNotes }); openTopContextMenu(xPos) } },
      { kind: "toggle", icon: "\u{F056E}", label: "Desktop Glass Widgets", checked: taskbarRoot.showDesktopWidgets, keepOpen: true, onTriggered: function() { taskbarRoot.updateSetting({ showDesktopWidgets: !taskbarRoot.showDesktopWidgets }); openTopContextMenu(xPos) } },
      { kind: "separator" },
      { kind: "action", icon: "\u{F0379}", label: "Back to Windows Desktop", onTriggered: function() { taskbarRoot.toggleShowDesktop() } },
      { kind: "action", icon: "\u{F04C5}", label: "Task Manager (btop)", onTriggered: function() { taskbarRoot.run("omarchy-launch-or-focus-tui btop") } },
      { kind: "action", icon: "\u{F0209}", label: "Pure Windows Mode (Hide Top Bar)", onTriggered: function() { taskbarRoot.updateSetting({ showTopBar: false }) } }
    ], false)
  }

  // ------------------------------------------------------------------ Top Bar Apple Liquid Glass Surface
  Rectangle {
    id: topBarSurface
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.leftMargin: topWin.isFloatingBar ? 12 : 0
    anchors.rightMargin: topWin.isFloatingBar ? 12 : 0
    anchors.topMargin: topWin.isFloatingBar ? 6 : 0
    height: 34
    radius: topWin.isFloatingBar ? 14 : 0
    color: topWin.surfaceFill
    border.width: topWin.isFloatingBar && topWin.surfaceMode !== "clear" ? 1 : 0
    border.color: topWin.glassPillBorder
    opacity: topWin.hideOpacity
    transform: Translate { y: topWin.hideSlideY }

    HoverHandler { id: topBarHover }

    Behavior on color { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
    Behavior on radius { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
    Behavior on anchors.leftMargin { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
    Behavior on anchors.rightMargin { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }

    // Crisp 1px dark outer separation hairline in floating Glass mode so the menu bar edge stays razor-sharp over bright wallpapers
    Rectangle {
      z: -1
      visible: topWin.isFloatingBar && topWin.surfaceMode === "glass"
      anchors.fill: parent
      anchors.margins: -1
      radius: parent.radius + 1
      color: "transparent"
      border.width: 1
      border.color: topWin.darkTheme ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.12)
    }

    // Clear mode: whisper-soft top atmospheric vignette for effortless legibility — ZERO boxes!
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      visible: topWin.surfaceMode === "clear"
      gradient: Gradient {
        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.11) }
        GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.05) }
        GradientStop { position: 1.0; color: "transparent" }
      }
    }

    // Real-time Translucent Apple Tahoe Liquid Glass Shader (blends live apps + wallpaper via Hyprland 4-pass blur!)
    LiquidGlassSurface {
      anchors.fill: parent
      visible: topWin.surfaceMode === "glass"
      cornerRadius: parent.radius
      tintColor: topWin.bgBase
      accentColor: topWin.accentColor
      tintAlpha: topWin.taskbarRoot ? topWin.taskbarRoot.glassOpacity : 0.22
      refraction: topWin.taskbarRoot ? topWin.taskbarRoot.glassRefraction : 0.65
      dispersion: topWin.taskbarRoot ? topWin.taskbarRoot.glassDispersion : 0.48
      blurPx: topWin.taskbarRoot ? topWin.taskbarRoot.glassBlur : 4.5
      glowWeight: topWin.taskbarRoot ? topWin.taskbarRoot.glassGlow : 0.32
      noiseAmount: topWin.taskbarRoot ? topWin.taskbarRoot.glassNoise : 0.025
      squirclePower: topWin.taskbarRoot ? topWin.taskbarRoot.glassPower : 3.2
      cornerLight: topWin.isFloatingBar ? (topWin.taskbarRoot ? topWin.taskbarRoot.glassCornerLight : 0.65) : ((topWin.taskbarRoot ? topWin.taskbarRoot.glassCornerLight : 0.65) * 0.45)
    }

    // Blurred mode: serene Windows 11 Acrylic sheen
    Rectangle {
      anchors.fill: parent
      radius: parent.radius
      visible: topWin.surfaceMode === "blurred"
      gradient: Gradient {
        GradientStop { position: 0.0; color: topWin.darkTheme ? Util.alpha(Util.mix("#ffffff", topWin.accentColor, 0.16), 0.05) : Qt.rgba(1, 1, 1, 0.30) }
        GradientStop { position: 0.48; color: Qt.rgba(1, 1, 1, 0.01) }
        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.02) }
      }
    }

    // Single whisper-thin 1px bottom specular hairline (edge-to-edge mode)
    Rectangle {
      visible: !topWin.isFloatingBar && topWin.surfaceMode !== "clear"
      anchors.bottom: parent.bottom
      anchors.left: parent.left
      anchors.right: parent.right
      height: 1
      color: topWin.surfaceMode === "glass" ? topWin.specularRim : Util.alpha(topWin.fgColor, 0.08)
    }

    // Empty space right-click (menu) & double-left-click (toggle Auto-Hide <-> Locked!)
    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.RightButton | Qt.LeftButton
      onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) {
          topWin.openTopContextMenu(mouse.x)
        }
      }
      onDoubleClicked: function(mouse) {
        if (mouse.button === Qt.LeftButton && topWin.taskbarRoot) {
          var nextMode = topWin.isAutoHide ? "locked" : "autohide"
          topWin.taskbarRoot.updateSetting({ topBarHideMode: nextMode })
          if (nextMode === "autohide") topWin.pulseHoldOpen(1600)
          topWin.taskbarRoot.run("omarchy-notification-send 'Top Bar' " + Util.shellQuote(nextMode === "autohide" ? "Auto-Hide enabled (double-click to lock)" : "Locked on screen (double-click to auto-hide)"))
        }
      }
    }

    // ------------------------------------------------------------------ LEFT: Boxless Active App + Clean Window Controls
    Item {
      id: leftGlassCapsule
      anchors.left: parent.left
      anchors.leftMargin: 12
      anchors.verticalCenter: parent.verticalCenter
      height: 26
      width: Math.min(Math.max(140, metricsPill.x - 24), leftCapsuleRow.implicitWidth + 4)
      clip: true

      Row {
        id: leftCapsuleRow
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Active App Icon or subtle status dot
        Item {
          anchors.verticalCenter: parent.verticalCenter
          width: 15
          height: 15

          Image {
            id: topAppIcon
            anchors.fill: parent
            source: topWin.activeAppIcon
            sourceSize.width: 32
            sourceSize.height: 32
            smooth: true
            mipmap: true
            visible: status === Image.Ready
          }

          Rectangle {
            visible: topAppIcon.status !== Image.Ready
            anchors.centerIn: parent
            width: 6
            height: 6
            radius: 3
            color: topWin.focusedToplevel ? topWin.accentColor : Util.alpha(topWin.fgColor, 0.45)
          }
        }

        // Active Window Title (double-click minimizes mini-layout windows to taskbar,
        // or restores a full-screen window into mini layout)
        Item {
          anchors.verticalCenter: parent.verticalCenter
          width: Math.min(180, activeTitleText.implicitWidth)
          height: 22

          Text {
            id: activeTitleText
            anchors.fill: parent
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: topWin.activeTitle
            color: topWin.fgColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.DemiBold
            font.letterSpacing: 0.1
          }

          MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: topWin.focusedToplevel ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: function(mouse) {
              if (mouse.button === Qt.RightButton) {
                var pt = parent.mapToItem(topBarSurface, mouse.x, 0)
                topWin.openTopContextMenu(pt.x)
              }
            }
            onDoubleClicked: function(mouse) {
              if (mouse.button !== Qt.LeftButton || !topWin.focusedToplevel || !topWin.taskbarRoot) return
              var addr = "0x" + String(topWin.focusedToplevel.address).replace(/^0x/, "")
              if (!topWin.focusedMaximized) {
                // Mini layout -> send straight to taskbar!
                topWin.taskbarRoot.minimizeWindow({
                  address: addr,
                  workspaceId: topWin.focusedToplevel.workspace ? topWin.focusedToplevel.workspace.id : topWin.activeWorkspaceId
                })
              } else {
                // Full-screen -> restore to mini layout
                topWin.taskbarRoot.run(Quickshell.env("HOME") + "/.local/bin/varx-window-snap restore " + Util.shellQuote(addr))
              }
            }
          }
        }

        Rectangle {
          visible: topWin.focusedToplevel !== null
          anchors.verticalCenter: parent.verticalCenter
          width: 1
          height: 12
          color: topWin.dividerColor
        }

        // Clean Windows Controls: Minimize / Maximize-Restore / Close (hover pill only)
        Row {
          visible: topWin.focusedToplevel !== null
          anchors.verticalCenter: parent.verticalCenter
          spacing: 2

          Rectangle {
            width: 24
            height: 20
            radius: 6
            color: minMouse.pressed
              ? topWin.activeWash
              : (minMouse.containsMouse ? topWin.hoverWash : "transparent")
            scale: minMouse.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "\u2212"
              color: minMouse.containsMouse ? topWin.fgColor : Util.alpha(topWin.fgColor, 0.76)
              font.family: Style.font.family
              font.pixelSize: 12
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }

            MouseArea {
              id: minMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (topWin.focusedToplevel && topWin.taskbarRoot) {
                  topWin.taskbarRoot.minimizeWindow({
                    address: topWin.focusedToplevel.address,
                    workspaceId: topWin.focusedToplevel.workspace ? topWin.focusedToplevel.workspace.id : topWin.activeWorkspaceId
                  })
                }
              }
            }
          }

          Rectangle {
            id: maxBtn
            width: 24
            height: 20
            radius: 6
            color: maxMouse.pressed
              ? topWin.activeWash
              : ((maxMouse.containsMouse || snapPopup.open) ? topWin.hoverWash : "transparent")
            scale: maxMouse.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: topWin.focusedMaximized ? "\u2750" : "\u25A1"
              color: (maxMouse.containsMouse || snapPopup.open) ? topWin.accentColor : Util.alpha(topWin.fgColor, 0.76)
              font.family: Style.font.family
              font.pixelSize: topWin.focusedMaximized ? 11 : 10
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }

            MouseArea {
              id: maxMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              onEntered: {
                snapCloseTimer.stop()
                if (topWin.focusedToplevel && !snapPopup.open) snapOpenTimer.restart()
              }
              onExited: {
                snapOpenTimer.stop()
                if (snapPopup.open) snapCloseTimer.restart()
              }
              onClicked: function(mouse) {
                snapOpenTimer.stop()
                if (mouse.button === Qt.RightButton) {
                  if (snapPopup.open) {
                    snapPopup.close()
                  } else if (topWin.focusedToplevel) {
                    var rpt = maxBtn.mapToItem(topBarSurface, maxBtn.width / 2, 0)
                    var raddr = "0x" + String(topWin.focusedToplevel.address).replace(/^0x/, "")
                    topWin.closeAllPopups()
                    snapPopup.showAt(rpt.x, topBarSurface.y + topBarSurface.height + 6, raddr)
                  }
                  return
                }
                snapPopup.close()
                if (topWin.focusedToplevel && topWin.taskbarRoot) {
                  var addr = "0x" + String(topWin.focusedToplevel.address).replace(/^0x/, "")
                  topWin.taskbarRoot.run(Quickshell.env("HOME") + "/.local/bin/varx-window-snap toggle-max " + Util.shellQuote(addr))
                }
              }
            }
          }

          Rectangle {
            width: 24
            height: 20
            radius: 6
            color: clsMouse.pressed
              ? "#BE123C"
              : (clsMouse.containsMouse ? "#E11D48" : "transparent")
            scale: clsMouse.pressed ? 0.92 : 1.0
            Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "\u00D7"
              color: clsMouse.containsMouse ? "#FFFFFF" : Util.alpha(topWin.fgColor, 0.76)
              font.family: Style.font.family
              font.pixelSize: 13
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }

            MouseArea {
              id: clsMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                if (topWin.focusedToplevel && topWin.focusedToplevel.wayland) {
                  topWin.focusedToplevel.wayland.close()
                }
              }
            }
          }
        }
      }
    }

    // ------------------------------------------------------------------ CENTER: Boxless Typographic System Metrics (hover pill only!)
    Rectangle {
      id: metricsPill
      visible: topWin.taskbarRoot ? topWin.taskbarRoot.showMetrics : true
      anchors.centerIn: parent
      height: 24
      width: metricsRow.implicitWidth + 18
      radius: 8
      color: topWin.metricsOpen
        ? topWin.activeWash
        : (metricsMouse.containsMouse ? topWin.hoverWash : "transparent")
      scale: metricsMouse.pressed ? 0.97 : 1.0
      Behavior on color { ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Row {
        id: metricsRow
        anchors.centerIn: parent
        spacing: 11

        // CPU (Eww-inspired crisp vector chip + inline 3px live bar)
        Row {
          spacing: 5
          UiIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "cpu"
            width: 13
            height: 13
            color: (topWin.metrics && topWin.metrics.cpuPercent > 85) ? topWin.urgentColor : topWin.accentColor
          }
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 3
            radius: 1.5
            color: Util.alpha(topWin.fgColor, 0.16)
            Rectangle {
              height: parent.height
              radius: 1.5
              width: Math.max(3, parent.width * ((topWin.metrics ? topWin.metrics.cpuPercent : 0) / 100.0))
              color: (topWin.metrics && topWin.metrics.cpuPercent > 85) ? topWin.urgentColor : topWin.accentColor
              Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
            }
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            text: (topWin.metrics ? topWin.metrics.cpuPercent : 0) + "%"
            color: topWin.fgColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.DemiBold
          }
        }

        // RAM (Eww-inspired crisp memory icon + inline 3px live bar)
        Row {
          spacing: 5
          UiIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "ram"
            width: 13
            height: 13
            color: (topWin.metrics && topWin.metrics.ramPercent > 85) ? topWin.urgentColor : "#34D399"
          }
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 3
            radius: 1.5
            color: Util.alpha(topWin.fgColor, 0.16)
            Rectangle {
              height: parent.height
              radius: 1.5
              width: Math.max(3, parent.width * ((topWin.metrics ? topWin.metrics.ramPercent : 0) / 100.0))
              color: (topWin.metrics && topWin.metrics.ramPercent > 85) ? topWin.urgentColor : "#34D399"
              Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
            }
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 28
            horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            text: (topWin.metrics ? topWin.metrics.ramPercent : 0) + "%"
            color: topWin.fgColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.DemiBold
          }
        }

        // Temp
        Row {
          visible: topWin.metrics && topWin.metrics.tempCelsius > 0
          spacing: 3
          UiIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "temp"
            width: 13
            height: 13
            color: (topWin.metrics && topWin.metrics.tempCelsius > 80) ? topWin.urgentColor : "#FBBF24"
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 30
            horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            text: (topWin.metrics ? topWin.metrics.tempCelsius : 0) + "°C"
            color: Util.alpha(topWin.fgColor, 0.90)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.Medium
          }
        }

        // Net Download / Upload (fixed-width so pill never shifts)
        Text {
          anchors.verticalCenter: parent.verticalCenter
          width: 92
          horizontalAlignment: Text.AlignRight
          textFormat: Text.PlainText
          text: "↓" + (topWin.metrics ? topWin.metrics.rxText : "0K") + " ↑" + (topWin.metrics ? topWin.metrics.txText : "0K")
          color: Util.alpha(topWin.fgColor, 0.78)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption - 1
          font.weight: Font.Medium
        }
      }

      MouseArea {
        id: metricsMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: function(mouse) {
          if (mouse.button === Qt.RightButton) {
            var pt = metricsPill.mapToItem(topBarSurface, mouse.x, 0)
            topWin.openTopContextMenu(pt.x)
          } else {
            var was = topWin.metricsOpen
            topWin.closeAllPopups()
            topWin.metricsOpen = !was
            if (topWin.metricsOpen) {
              Qt.callLater(function() { metricsPopup.anchor.updateAnchor() })
            }
          }
        }
      }
    }

    // ------------------------------------------------------------------ RIGHT: Boxless Custom Widgets Cluster (hover wash only!)
    Row {
      id: rightCluster
      anchors.right: parent.right
      anchors.rightMargin: 12
      anchors.verticalCenter: parent.verticalCenter
      spacing: 5

      // 1. Media / Now Playing
      Rectangle {
        visible: (topWin.taskbarRoot ? topWin.taskbarRoot.showMedia : true) && topWin.activePlayer !== null
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: mediaRow.implicitWidth + 10
        radius: 7
        color: mediaHover.hovered ? topWin.hoverWash : "transparent"
        Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        HoverHandler { id: mediaHover }

        Row {
          id: mediaRow
          anchors.centerIn: parent
          spacing: 4

          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 18
            radius: 6
            color: playBtnMouse.pressed ? topWin.activeWash : (playBtnMouse.containsMouse ? topWin.hoverWash : "transparent")
            scale: playBtnMouse.pressed ? 0.90 : 1.0
            Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: (topWin.activePlayer && topWin.activePlayer.isPlaying) ? "\u{F03E4}" : "\u{F040A}"
              color: topWin.accentColor
              font.family: Style.font.family
              font.pixelSize: 12
            }
            MouseArea {
              id: playBtnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (topWin.activePlayer) topWin.activePlayer.togglePlaying()
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(115, implicitWidth)
            elide: Text.ElideRight
            textFormat: Text.PlainText
            text: topWin.activePlayer ? Model.plainText(topWin.activePlayer.trackTitle || "Playing", 24) : ""
            color: Util.alpha(topWin.fgColor, 0.90)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.Medium
          }

          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 18
            radius: 6
            color: nextBtnMouse.pressed ? topWin.activeWash : (nextBtnMouse.containsMouse ? topWin.hoverWash : "transparent")
            scale: nextBtnMouse.pressed ? 0.90 : 1.0
            Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "\u{F04AD}"
              color: nextBtnMouse.containsMouse ? topWin.fgColor : Util.alpha(topWin.fgColor, 0.76)
              font.family: Style.font.family
              font.pixelSize: 12
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }
            MouseArea {
              id: nextBtnMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (topWin.activePlayer) topWin.activePlayer.next()
            }
          }
        }
      }

      // 2. Focus / Pomodoro Timer
      Rectangle {
        id: timerPill
        visible: topWin.taskbarRoot ? topWin.taskbarRoot.showTimer : true
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: timerRow.implicitWidth + 12
        radius: 7
        color: topWin.timerRunning
          ? Util.alpha(topWin.accentColor, 0.18)
          : (timerMouse.pressed ? topWin.activeWash : (timerMouse.containsMouse ? topWin.hoverWash : "transparent"))
        scale: timerMouse.pressed ? 0.95 : 1.0
        Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

        Row {
          id: timerRow
          anchors.centerIn: parent
          spacing: 5

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: topWin.timerRunning ? "\u{F051B}" : "\u{F051F}"
            color: topWin.timerRunning ? topWin.accentColor : Util.alpha(topWin.fgColor, 0.78)
            font.family: Style.font.family
            font.pixelSize: 12
            Behavior on color { ColorAnimation { duration: Style.duration(130) } }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: topWin.formatTimer(topWin.timerSecondsLeft)
            color: topWin.fgColor
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: topWin.timerRunning ? Font.DemiBold : Font.Medium
          }
        }

        MouseArea {
          id: timerMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
              var was = topWin.timerMenuOpen
              topWin.closeAllPopups()
              topWin.timerMenuOpen = !was
              if (topWin.timerMenuOpen) Qt.callLater(function() { timerPopup.anchor.updateAnchor() })
            } else {
              if (topWin.timerSecondsLeft <= 0) topWin.timerSecondsLeft = topWin.timerPresetSeconds
              topWin.timerRunning = !topWin.timerRunning
            }
          }
        }
      }

      // 3. Quick Notes
      Rectangle {
        id: notesPill
        visible: topWin.taskbarRoot ? topWin.taskbarRoot.showNotes : true
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: 26
        radius: 7
        color: topWin.notesOpen
          ? topWin.activeWash
          : (notesMouse.pressed ? topWin.activeWash : (notesMouse.containsMouse ? topWin.hoverWash : "transparent"))
        scale: notesMouse.pressed ? 0.92 : 1.0
        Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

        UiIcon {
          anchors.centerIn: parent
          name: "notes"
          width: 13
          height: 13
          color: topWin.notesOpen ? topWin.accentColor : Util.alpha(topWin.fgColor, 0.84)
        }

        MouseArea {
          id: notesMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var was = topWin.notesOpen
            topWin.closeAllPopups()
            topWin.notesOpen = !was
          }
        }
      }

      // 4. Unified Apple Liquid Glass Control Center Toggle
      Rectangle {
        id: ccPill
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: 26
        radius: 7
        color: controlCenter.open
          ? topWin.activeWash
          : (ccMouse.pressed ? topWin.activeWash : (ccMouse.containsMouse ? topWin.hoverWash : "transparent"))
        scale: ccMouse.pressed ? 0.92 : 1.0
        Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

        UiIcon {
          anchors.centerIn: parent
          name: "sliders"
          width: 14
          height: 14
          color: controlCenter.open ? topWin.accentColor : Util.alpha(topWin.fgColor, 0.86)
        }

        MouseArea {
          id: ccMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            var was = controlCenter.open
            topWin.closeAllPopups()
            if (!was) {
              var pt = ccPill.mapToItem(topBarSurface, ccPill.width / 2, 0)
              controlCenter.showCenter(pt.x, topBarSurface.y + topBarSurface.height + 6)
            }
          }
        }
      }

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: 12
        color: topWin.dividerColor
      }

      // 5. Desktop Quick-Return
      Rectangle {
        id: backWinPill
        anchors.verticalCenter: parent.verticalCenter
        height: 24
        width: backWinRow.implicitWidth + 12
        radius: 7
        color: backWinMouse.pressed ? topWin.activeWash : (backWinMouse.containsMouse ? topWin.hoverWash : "transparent")
        scale: backWinMouse.pressed ? 0.95 : 1.0
        Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

        Row {
          id: backWinRow
          anchors.centerIn: parent
          spacing: 5

          UiIcon {
            anchors.verticalCenter: parent.verticalCenter
            name: "desktop"
            width: 13
            height: 13
            color: topWin.accentColor
          }
          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: "Desktop"
            color: Util.alpha(topWin.fgColor, 0.90)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.weight: Font.Medium
          }
        }

        MouseArea {
          id: backWinMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          acceptedButtons: Qt.LeftButton | Qt.RightButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
              var pt = backWinPill.mapToItem(topBarSurface, mouse.x, 0)
              topWin.openTopContextMenu(pt.x)
            } else if (topWin.taskbarRoot) {
              topWin.taskbarRoot.toggleShowDesktop()
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------------ TELEMETRY DASHBOARD POPUP (Apple Tahoe Glass + Spring Motion + Live KPI Cards!)
  PopupWindow {
    id: metricsPopup
    property real cardOpacity: topWin.metricsOpen ? 1.0 : 0.0
    property real cardScale: topWin.metricsOpen ? 1.0 : 0.94
    property real cardSlideY: topWin.metricsOpen ? 0 : -10

    Behavior on cardOpacity { NumberAnimation { duration: Style.duration(topWin.metricsOpen ? 185 : 125); easing.type: Easing.OutCubic } }
    Behavior on cardScale { NumberAnimation { duration: Style.duration(topWin.metricsOpen ? 210 : 125); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
    Behavior on cardSlideY { NumberAnimation { duration: Style.duration(topWin.metricsOpen ? 210 : 125); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

    visible: topWin.metricsOpen || cardOpacity > 0.01
    color: "transparent"
    implicitWidth: 404
    implicitHeight: Math.ceil(metricsCard.implicitHeight) + 18

    anchor {
      window: topWin
      adjustment: PopupAdjustment.Slide
      edges: Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right
      onAnchoring: {
        var x = Math.round((topWin.width - metricsPopup.implicitWidth) / 2)
        metricsPopup.anchor.rect.x = Math.max(8, Math.min(topWin.width - metricsPopup.implicitWidth - 8, x))
        metricsPopup.anchor.rect.y = topBarSurface.y + topBarSurface.height + 6
      }
    }

    HyprlandFocusGrab {
      active: topWin.metricsOpen
      windows: [metricsPopup, topWin]
      onCleared: topWin.metricsOpen = false
    }

    Item {
      anchors.fill: parent
      focus: topWin.metricsOpen
      Keys.onEscapePressed: topWin.metricsOpen = false

      Rectangle {
        id: metricsCard
        anchors.centerIn: parent
        width: 388
        implicitHeight: metricsCol.implicitHeight + 28
        radius: 18
        color: topWin.surfaceMode === "glass" ? "transparent" : topWin.popupSurface
        border.width: 1
        border.color: topWin.glassPillBorder
        opacity: metricsPopup.cardOpacity
        scale: metricsPopup.cardScale
        transform: Translate { y: metricsPopup.cardSlideY }

        // Crisp 1px outer separation hairline
        Rectangle {
          z: -1
          anchors.fill: parent
          anchors.margins: -1
          radius: parent.radius + 1
          color: "transparent"
          border.width: 1
          border.color: topWin.darkTheme ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.12)
        }

        // Translucent Apple Tahoe Liquid Glass shader (blends live apps + wallpaper via Hyprland popup blur!)
        LiquidGlassSurface {
          anchors.fill: parent
          visible: topWin.surfaceMode === "glass"
          cornerRadius: parent.radius
          tintColor: Commons.Color.popups.background
          accentColor: topWin.accentColor
          tintAlpha: Math.max(0.32, Math.min(0.60, (topWin.taskbarRoot ? topWin.taskbarRoot.glassOpacity : 0.22) + 0.18))
          refraction: topWin.taskbarRoot ? topWin.taskbarRoot.glassRefraction : 0.65
          dispersion: topWin.taskbarRoot ? topWin.taskbarRoot.glassDispersion : 0.48
          blurPx: topWin.taskbarRoot ? topWin.taskbarRoot.glassBlur : 4.5
          glowWeight: topWin.taskbarRoot ? topWin.taskbarRoot.glassGlow : 0.32
          noiseAmount: topWin.taskbarRoot ? topWin.taskbarRoot.glassNoise : 0.025
          squirclePower: topWin.taskbarRoot ? topWin.taskbarRoot.glassPower : 3.2
          cornerLight: topWin.taskbarRoot ? topWin.taskbarRoot.glassCornerLight : 0.65
        }

        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: 20
          anchors.rightMargin: 20
          height: 1
          color: topWin.specularRim
        }

        ColumnLayout {
          id: metricsCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: 14
          spacing: 11

          // Header
          RowLayout {
            Layout.fillWidth: true
            Text {
              textFormat: Text.PlainText
              text: "SYSTEM TELEMETRY"
              color: Util.alpha(topWin.fgColor, 0.58)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption - 1
              font.bold: true
              font.letterSpacing: 1.0
            }
            Item { Layout.fillWidth: true }
            Rectangle {
              height: 18
              width: upLbl.implicitWidth + 12
              radius: 9
              color: Util.alpha(topWin.fgColor, 0.08)
              Text {
                id: upLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "Up " + (topWin.metrics ? topWin.metrics.uptimeText : "0m")
                color: Util.alpha(topWin.fgColor, 0.72)
                font.family: Style.font.family
                font.pixelSize: 9
                font.weight: Font.Medium
              }
            }
          }

          // 3-Column Apple Tahoe Live KPI Tiles (CPU / RAM / TEMP)
          RowLayout {
            Layout.fillWidth: true
            spacing: 8

            // CPU KPI
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 54
              radius: 12
              color: Util.alpha(topWin.fgColor, 0.06)
              border.width: 1
              border.color: Util.alpha(topWin.accentColor, 0.24)
              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 4
                RowLayout {
                  Layout.fillWidth: true
                  Text { textFormat: Text.PlainText; text: "CPU"; color: Util.alpha(topWin.fgColor, 0.56); font.family: Style.font.family; font.pixelSize: 9; font.bold: true }
                  Item { Layout.fillWidth: true }
                  Text { textFormat: Text.PlainText; text: (topWin.metrics ? topWin.metrics.cpuPercent : 0) + "%"; color: topWin.accentColor; font.family: Style.font.family; font.pixelSize: 13; font.bold: true }
                }
                Rectangle {
                  Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2; color: Util.alpha(topWin.fgColor, 0.12)
                  Rectangle {
                    height: parent.height; radius: 2; color: topWin.accentColor
                    width: Math.max(4, parent.width * ((topWin.metrics ? topWin.metrics.cpuPercent : 0) / 100.0))
                    Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
                  }
                }
              }
            }

            // RAM KPI
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 54
              radius: 12
              color: Util.alpha(topWin.fgColor, 0.06)
              border.width: 1
              border.color: Util.alpha("#34D399", 0.24)
              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 4
                RowLayout {
                  Layout.fillWidth: true
                  Text { textFormat: Text.PlainText; text: "RAM"; color: Util.alpha(topWin.fgColor, 0.56); font.family: Style.font.family; font.pixelSize: 9; font.bold: true }
                  Item { Layout.fillWidth: true }
                  Text { textFormat: Text.PlainText; text: (topWin.metrics ? topWin.metrics.ramPercent : 0) + "%"; color: "#34D399"; font.family: Style.font.family; font.pixelSize: 13; font.bold: true }
                }
                Rectangle {
                  Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2; color: Util.alpha(topWin.fgColor, 0.12)
                  Rectangle {
                    height: parent.height; radius: 2; color: "#34D399"
                    width: Math.max(4, parent.width * ((topWin.metrics ? topWin.metrics.ramPercent : 0) / 100.0))
                    Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
                  }
                }
              }
            }

            // TEMP KPI
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 54
              radius: 12
              color: Util.alpha(topWin.fgColor, 0.06)
              border.width: 1
              border.color: Util.alpha("#FBBF24", 0.24)
              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 9
                spacing: 4
                RowLayout {
                  Layout.fillWidth: true
                  Text { textFormat: Text.PlainText; text: "TEMP"; color: Util.alpha(topWin.fgColor, 0.56); font.family: Style.font.family; font.pixelSize: 9; font.bold: true }
                  Item { Layout.fillWidth: true }
                  Text { textFormat: Text.PlainText; text: (topWin.metrics && topWin.metrics.tempCelsius > 0 ? topWin.metrics.tempCelsius + "°" : "--"); color: "#FBBF24"; font.family: Style.font.family; font.pixelSize: 13; font.bold: true }
                }
                Rectangle {
                  Layout.fillWidth: true; Layout.preferredHeight: 4; radius: 2; color: Util.alpha(topWin.fgColor, 0.12)
                  Rectangle {
                    height: parent.height; radius: 2; color: (topWin.metrics && topWin.metrics.tempCelsius > 80) ? topWin.urgentColor : "#FBBF24"
                    width: Math.max(4, parent.width * Math.min(1.0, (topWin.metrics ? topWin.metrics.tempCelsius : 0) / 100.0))
                    Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
                  }
                }
              }
            }
          }

          // Smooth Bézier CPU Sparkline Card
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 88
            radius: 11
            color: Util.alpha(topWin.fgColor, 0.05)
            border.width: 1
            border.color: Util.alpha(topWin.fgColor, 0.09)

            RowLayout {
              anchors.top: parent.top
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.margins: 10
              Text {
                textFormat: Text.PlainText
                text: "CPU Activity"
                color: Util.alpha(topWin.fgColor, 0.80)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Item { Layout.fillWidth: true }
              Text {
                textFormat: Text.PlainText
                text: (topWin.metrics ? topWin.metrics.cpuPercent : 0) + "%"
                color: topWin.accentColor
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }
            }

            Canvas {
              id: cpuCanvas
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              anchors.margins: 8
              height: 46
              property var points: topWin.metrics ? topWin.metrics.cpuHistory : []
              property color strokeCol: topWin.accentColor
              onPointsChanged: requestPaint()
              onStrokeColChanged: requestPaint()
              onVisibleChanged: if (visible) requestPaint()
              Component.onCompleted: requestPaint()
              onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                if (!points || points.length < 2) return

                // Subtle 25/50/75 guide lines
                ctx.save()
                ctx.strokeStyle = Util.alpha(topWin.fgColor, 0.08).toString()
                ctx.lineWidth = 1
                for (var g = 1; g <= 3; g++) {
                  var gy = Math.round((height / 4) * g) + 0.5
                  ctx.beginPath()
                  ctx.moveTo(0, gy)
                  ctx.lineTo(width, gy)
                  ctx.stroke()
                }
                ctx.restore()

                var step = (width - 6) / (points.length - 1)
                var coords = []
                for (var i = 0; i < points.length; i++) {
                  coords.push({
                    x: 3 + i * step,
                    y: height - 3 - (points[i] / 100.0) * (height - 8)
                  })
                }

                // Smooth quadratic Bézier path
                ctx.beginPath()
                ctx.moveTo(coords[0].x, coords[0].y)
                for (var j = 1; j < coords.length - 1; j++) {
                  var mx = (coords[j].x + coords[j + 1].x) / 2
                  var my = (coords[j].y + coords[j + 1].y) / 2
                  ctx.quadraticCurveTo(coords[j].x, coords[j].y, mx, my)
                }
                var last = coords[coords.length - 1]
                ctx.lineTo(last.x, last.y)

                ctx.strokeStyle = strokeCol.toString()
                ctx.lineWidth = 2
                ctx.stroke()

                // Soft vertical gradient fill underneath
                ctx.lineTo(last.x, height)
                ctx.lineTo(coords[0].x, height)
                ctx.closePath()
                var grad = ctx.createLinearGradient(0, 0, 0, height)
                grad.addColorStop(0, Util.alpha(strokeCol, 0.28).toString())
                grad.addColorStop(1, Util.alpha(strokeCol, 0.01).toString())
                ctx.fillStyle = grad
                ctx.fill()

                // Glowing latest-point dot
                ctx.beginPath()
                ctx.arc(last.x, last.y, 3.2, 0, Math.PI * 2)
                ctx.fillStyle = strokeCol.toString()
                ctx.fill()
              }
            }
          }

          // Memory Bar
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
              Layout.fillWidth: true
              Text {
                textFormat: Text.PlainText
                text: "Memory"
                color: Util.alpha(topWin.fgColor, 0.80)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Item { Layout.fillWidth: true }
              Text {
                textFormat: Text.PlainText
                text: topWin.metrics ? (topWin.metrics.ramUsedText + " / " + topWin.metrics.ramTotalText + " (" + topWin.metrics.ramPercent + "%)") : ""
                color: Util.alpha(topWin.fgColor, 0.92)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 6
              radius: 3
              color: Util.alpha(topWin.fgColor, 0.10)
              Rectangle {
                height: parent.height
                radius: 3
                width: Math.max(4, parent.width * ((topWin.metrics ? topWin.metrics.ramPercent : 0) / 100.0))
                color: "#34D399"
                Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
              }
            }
          }

          // Storage Bar
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 4
            RowLayout {
              Layout.fillWidth: true
              Text {
                textFormat: Text.PlainText
                text: "Storage (/)"
                color: Util.alpha(topWin.fgColor, 0.80)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
              Item { Layout.fillWidth: true }
              Text {
                textFormat: Text.PlainText
                text: topWin.metrics ? (topWin.metrics.diskUsedText + " / " + topWin.metrics.diskTotalText + " (" + topWin.metrics.diskPercent + "%)") : ""
                color: Util.alpha(topWin.fgColor, 0.92)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
            Rectangle {
              Layout.fillWidth: true
              Layout.preferredHeight: 6
              radius: 3
              color: Util.alpha(topWin.fgColor, 0.10)
              Rectangle {
                height: parent.height
                radius: 3
                width: Math.max(4, parent.width * ((topWin.metrics ? topWin.metrics.diskPercent : 0) / 100.0))
                color: "#FBBF24"
                Behavior on width { NumberAnimation { duration: Style.duration(260); easing.type: Easing.OutCubic } }
              }
            }
          }

          // Top Processes
          ColumnLayout {
            Layout.fillWidth: true
            spacing: 4

            Text {
              textFormat: Text.PlainText
              text: "TOP PROCESSES"
              color: Util.alpha(topWin.fgColor, 0.52)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption - 1
              font.bold: true
              font.letterSpacing: 0.8
            }

            Repeater {
              model: topWin.metrics ? topWin.metrics.topProcesses : []
              delegate: RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 8

                Text {
                  Layout.fillWidth: true
                  elide: Text.ElideRight
                  textFormat: Text.PlainText
                  text: modelData.name
                  color: Util.alpha(topWin.fgColor, 0.88)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
                Text {
                  Layout.preferredWidth: 46
                  horizontalAlignment: Text.AlignRight
                  textFormat: Text.PlainText
                  text: modelData.cpu + "%"
                  color: topWin.accentColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
                Text {
                  Layout.preferredWidth: 46
                  horizontalAlignment: Text.AlignRight
                  textFormat: Text.PlainText
                  text: modelData.mem + "%"
                  color: Util.alpha(topWin.fgColor, 0.68)
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }

          // Action button
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: 9
            color: openBtopMouse.containsMouse ? Util.alpha(topWin.accentColor, 0.28) : Util.alpha(topWin.fgColor, 0.08)
            border.width: 1
            border.color: Util.alpha(topWin.accentColor, 0.40)
            Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }

            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "Open Task Manager (btop)"
              color: topWin.fgColor
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }

            MouseArea {
              id: openBtopMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                topWin.metricsOpen = false
                if (topWin.taskbarRoot) topWin.taskbarRoot.run("omarchy-launch-or-focus-tui btop")
              }
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------------ FOCUS TIMER PRESETS POPUP
  PopupWindow {
    id: timerPopup
    visible: topWin.timerMenuOpen
    color: "transparent"
    implicitWidth: 214
    implicitHeight: Math.ceil(timerCard.implicitHeight) + 14

    anchor {
      window: topWin
      adjustment: PopupAdjustment.Slide
      edges: Edges.Top | Edges.Left
      gravity: Edges.Bottom | Edges.Right
      onAnchoring: {
        var pt = topWin.contentItem.mapFromItem(timerPill, timerPill.width / 2, 0)
        timerPopup.anchor.rect.x = Math.max(8, Math.min(topWin.width - timerPopup.implicitWidth - 8, Math.round(pt.x - timerPopup.implicitWidth / 2)))
        timerPopup.anchor.rect.y = topBarSurface.y + topBarSurface.height + 6
      }
    }

    HyprlandFocusGrab {
      active: topWin.timerMenuOpen
      windows: [timerPopup, topWin]
      onCleared: topWin.timerMenuOpen = false
    }

    Item {
      anchors.fill: parent
      focus: topWin.timerMenuOpen
      Keys.onEscapePressed: topWin.timerMenuOpen = false

      Rectangle {
        id: timerCard
        anchors.centerIn: parent
        width: 200
        implicitHeight: timerMenuCol.implicitHeight + 16
        radius: 13
        color: topWin.popupSurface
        border.width: 1
        border.color: topWin.glassPillBorder

        Column {
          id: timerMenuCol
          anchors.fill: parent
          anchors.margins: 8
          spacing: 3

          Text {
            leftPadding: 8
            textFormat: Text.PlainText
            text: "FOCUS TIMER"
            color: Util.alpha(topWin.fgColor, 0.52)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption - 1
            font.bold: true
            font.letterSpacing: 0.8
          }

          Repeater {
            model: [
              { label: "25 min — Pomodoro", secs: 25 * 60 },
              { label: "15 min — Sprint", secs: 15 * 60 },
              { label: "5 min — Short Break", secs: 5 * 60 },
              { label: "Reset Timer", secs: -1 }
            ]

            delegate: Rectangle {
              required property var modelData
              width: timerMenuCol.width
              height: 28
              radius: 7
              color: tpMouse.containsMouse ? Util.alpha(topWin.fgColor, 0.10) : "transparent"
              Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

              Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 10
                textFormat: Text.PlainText
                text: modelData.label
                color: topWin.fgColor
                font.family: Style.font.family
                font.pixelSize: Style.font.caption + 1
              }

              MouseArea {
                id: tpMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  if (modelData.secs < 0) {
                    topWin.timerRunning = false
                    topWin.timerSecondsLeft = topWin.timerPresetSeconds
                  } else {
                    topWin.timerPresetSeconds = modelData.secs
                    topWin.timerSecondsLeft = modelData.secs
                    topWin.timerRunning = true
                  }
                  topWin.timerMenuOpen = false
                }
              }
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------------ QUICK NOTES OVERLAY (PanelWindow + Wayland KeyboardFocus Prime + Tahoe Glass + Auto-save)
  PanelWindow {
    id: notesPopup

    property bool focusPrimed: false
    property real cardOpacity: topWin.notesOpen ? 1.0 : 0.0
    property real cardScale: topWin.notesOpen ? 1.0 : 0.95
    property real cardSlideY: topWin.notesOpen ? 0 : -10

    Behavior on cardOpacity { NumberAnimation { duration: Style.duration(topWin.notesOpen ? 175 : 120); easing.type: Easing.OutCubic } }
    Behavior on cardScale { NumberAnimation { duration: Style.duration(topWin.notesOpen ? 195 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
    Behavior on cardSlideY { NumberAnimation { duration: Style.duration(topWin.notesOpen ? 195 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

    function beginFocusPrime() {
      focusPrimed = false
      notesFocusTimer.restart()
      Qt.callLater(function() { noteEdit.forceActiveFocus() })
    }

    function endFocusPrime() {
      notesFocusTimer.stop()
      focusPrimed = false
    }

    Timer {
      id: notesFocusTimer
      interval: 60
      repeat: false
      onTriggered: {
        notesPopup.focusPrimed = true
        if (topWin.notesOpen) noteEdit.forceActiveFocus()
      }
    }

    screen: topWin.screen
    visible: topWin.notesOpen || cardOpacity > 0.01
    color: "transparent"
    surfaceFormat.opaque: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "varx-notes"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: topWin.notesOpen
      ? (focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
      : WlrKeyboardFocus.None

    onBackingWindowVisibleChanged: if (topWin.notesOpen) beginFocusPrime()

    anchors {
      top: true
      bottom: true
      left: true
      right: true
    }

    Item {
      anchors.fill: parent
      Keys.onEscapePressed: topWin.notesOpen = false

      // Outside-click dismissal
      MouseArea {
        anchors.fill: parent
        enabled: topWin.notesOpen
        onClicked: topWin.notesOpen = false
      }

      Rectangle {
        id: notesCard
        readonly property real pillCenterX: topWin.contentItem.mapFromItem(notesPill, notesPill.width / 2, 0).x
        x: Math.max(10, Math.min(notesPopup.width - width - 10, Math.round(pillCenterX - width / 2)))
        y: topBarSurface.y + topBarSurface.height + 8
        width: 344
        height: 272
        radius: 16
        color: topWin.surfaceMode === "glass" ? "transparent" : topWin.popupSurface
        border.width: 1
        border.color: topWin.glassPillBorder
        opacity: notesPopup.cardOpacity
        scale: notesPopup.cardScale
        transform: Translate { y: notesPopup.cardSlideY }

        // Crisp 1px outer separation hairline
        Rectangle {
          z: -1
          anchors.fill: parent
          anchors.margins: -1
          radius: parent.radius + 1
          color: "transparent"
          border.width: 1
          border.color: topWin.darkTheme ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.12)
        }

        // Absorb clicks inside card so outside-click MouseArea doesn't dismiss it
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.AllButtons
          onClicked: noteEdit.forceActiveFocus()
        }

        // Translucent Apple Tahoe Liquid Glass shader
        LiquidGlassSurface {
          anchors.fill: parent
          visible: topWin.surfaceMode === "glass"
          cornerRadius: parent.radius
          tintColor: Commons.Color.popups.background
          accentColor: topWin.accentColor
          tintAlpha: Math.max(0.34, Math.min(0.62, (topWin.taskbarRoot ? topWin.taskbarRoot.glassOpacity : 0.22) + 0.18))
          refraction: topWin.taskbarRoot ? topWin.taskbarRoot.glassRefraction : 0.65
          dispersion: topWin.taskbarRoot ? topWin.taskbarRoot.glassDispersion : 0.48
          blurPx: topWin.taskbarRoot ? topWin.taskbarRoot.glassBlur : 4.5
          glowWeight: topWin.taskbarRoot ? topWin.taskbarRoot.glassGlow : 0.32
          noiseAmount: topWin.taskbarRoot ? topWin.taskbarRoot.glassNoise : 0.025
          squirclePower: topWin.taskbarRoot ? topWin.taskbarRoot.glassPower : 3.2
          cornerLight: topWin.taskbarRoot ? topWin.taskbarRoot.glassCornerLight : 0.65
        }

        Rectangle {
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: 18
          anchors.rightMargin: 18
          height: 1
          color: topWin.specularRim
        }

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 14
          spacing: 8

          RowLayout {
            Layout.fillWidth: true
            spacing: 6
            UiIcon {
              name: "notes"
              width: 12
              height: 12
              color: topWin.accentColor
            }
            Text {
              textFormat: Text.PlainText
              text: "QUICK NOTES"
              color: Util.alpha(topWin.fgColor, 0.60)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption - 1
              font.bold: true
              font.letterSpacing: 0.9
            }
            Item { Layout.fillWidth: true }
            Rectangle {
              visible: noteEdit.text.length > 0
              height: 18
              width: clrLbl.implicitWidth + 10
              radius: 6
              color: clrM.containsMouse ? Util.alpha(Commons.Color.urgent, 0.24) : Util.alpha(topWin.fgColor, 0.08)
              Text {
                id: clrLbl
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "Clear"
                color: clrM.containsMouse ? Commons.Color.urgent : Util.alpha(topWin.fgColor, 0.72)
                font.family: Style.font.family
                font.pixelSize: 9
              }
              MouseArea {
                id: clrM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  noteEdit.text = ""
                  noteEdit.forceActiveFocus()
                }
              }
            }
            Text {
              textFormat: Text.PlainText
              text: "Auto-saved"
              color: Util.alpha(topWin.fgColor, 0.45)
              font.family: Style.font.family
              font.pixelSize: 9
            }
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 11
            color: Util.alpha(topWin.fgColor, 0.06)
            border.width: 1
            border.color: noteEdit.activeFocus ? Util.alpha(topWin.accentColor, 0.62) : Util.alpha(topWin.fgColor, 0.12)
            Behavior on border.color { ColorAnimation { duration: Style.duration(130) } }

            Flickable {
              id: notesFlick
              anchors.fill: parent
              anchors.margins: 10
              clip: true
              contentWidth: width
              contentHeight: Math.max(height, noteEdit.implicitHeight)
              boundsBehavior: Flickable.StopAtBounds

              Text {
                visible: noteEdit.text.length === 0
                textFormat: Text.PlainText
                text: "Jot down quick notes, links, or TODOs..."
                color: Util.alpha(topWin.fgColor, 0.36)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
              }

              TextEdit {
                id: noteEdit
                width: notesFlick.width
                height: Math.max(notesFlick.height, implicitHeight)
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                color: topWin.fgColor
                selectionColor: Util.alpha(topWin.accentColor, 0.35)
                selectedTextColor: topWin.fgColor
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                Keys.onEscapePressed: topWin.notesOpen = false
                onTextChanged: {
                  if (!topWin._syncingNotes && text !== topWin.notesContent) {
                    topWin.notesContent = text
                    notesSaveDebounce.restart()
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  // Hover-intent timers for Windows 11 Pro Snap Layout Picker
  Timer {
    id: snapOpenTimer
    interval: 320
    repeat: false
    onTriggered: {
      if (!maxMouse.containsMouse || !topWin.focusedToplevel) return
      var pt = maxBtn.mapToItem(topBarSurface, maxBtn.width / 2, 0)
      var addr = "0x" + String(topWin.focusedToplevel.address).replace(/^0x/, "")
      topWin.closeAllPopups()
      snapPopup.showAt(pt.x, topBarSurface.y + topBarSurface.height + 6, addr)
    }
  }

  Timer {
    id: snapCloseTimer
    interval: 280
    repeat: false
    onTriggered: {
      if (!maxMouse.containsMouse && !snapPopup.hovered) snapPopup.close()
    }
  }

  SnapLayoutPopup {
    id: snapPopup
    anchorWindow: topWin
    taskbarRoot: topWin.taskbarRoot
    surfaceMode: topWin.surfaceMode
    onHoveredChanged: {
      if (hovered) snapCloseTimer.stop()
      else if (open && !maxMouse.containsMouse) snapCloseTimer.restart()
    }
    onZoneChosen: function(zone) {
      if (!topWin.taskbarRoot) return
      var addr = targetAddress
      if (!addr && topWin.focusedToplevel) {
        addr = "0x" + String(topWin.focusedToplevel.address).replace(/^0x/, "")
      }
      var cmd = Quickshell.env("HOME") + "/.local/bin/varx-window-snap " + Util.shellQuote(zone)
      if (addr) cmd += " " + Util.shellQuote(addr)
      topWin.taskbarRoot.run(cmd)
    }
  }

  ControlCenterPopup {
    id: controlCenter
    anchorWindow: topWin
    taskbarRoot: topWin.taskbarRoot
    surfaceMode: topWin.surfaceMode
  }

  // Unified Apple Liquid Glass Context Menu for Top Navbar
  ContextMenuPopup {
    id: topContextMenu
    anchorWindow: topWin
    taskbarRoot: topWin.taskbarRoot
    surfaceMode: topWin.surfaceMode
  }
}
