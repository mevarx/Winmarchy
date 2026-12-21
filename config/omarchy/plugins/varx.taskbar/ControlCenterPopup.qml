import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons

// Authentic Apple macOS Tahoe Control Center Flyout with Real Optical Liquid Glass.
PopupWindow {
  id: ccWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property real anchorX: 1100
  property real anchorY: 40
  property bool open: false
  property bool openUpward: false
  property string surfaceMode: "glass"

  // Collapsible Liquid Glass Studio (expanded by default in glass mode, 1-click toggle)
  property bool studioExpanded: true

  Component.onCompleted: {
    studioExpanded = (surfaceMode === "glass")
  }
  onSurfaceModeChanged: {
    if (surfaceMode === "glass") studioExpanded = true
  }

  signal dismissed()

  property bool nightLightOn: false
  property bool stayAwakeOn: false
  property int batteryPct: -1
  property string batteryStatus: ""

  readonly property real screenW: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.width
    : (anchorWindow ? anchorWindow.width : 1280)
  readonly property real screenH: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.height
    : 720

  function refreshStatus() {
    if (!statusProc.running) statusProc.running = true
  }

  function showCenter(xPos, yPos) {
    anchorX = xPos
    anchorY = yPos
    open = true
    refreshStatus()
    Qt.callLater(function() { ccWin.anchor.updateAnchor() })
  }

  function close() {
    if (!open) return
    open = false
    dismissed()
  }

  property real displayBrightness: 1.0
  property bool hasBacklight: true
  property int pendingBrightnessPct: 100

  Timer {
    id: brightnessApplyTimer
    interval: 28
    repeat: false
    onTriggered: {
      if (ccWin.taskbarRoot) ccWin.taskbarRoot.run("brightnessctl -q set " + ccWin.pendingBrightnessPct + "%")
    }
  }

  Process {
    id: statusProc
    command: ["sh", "-c", "printf 'NL='; omarchy toggle nightlight --status 2>/dev/null || echo '{}'; printf 'ID='; omarchy toggle idle status 2>/dev/null || echo '{}'; printf 'BR='; brightnessctl -m 2>/dev/null | head -n 1 || echo ''; printf 'BAT='; cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -n 1 || echo ''; printf 'BSTS='; cat /sys/class/power_supply/BAT*/status 2>/dev/null | head -n 1 || echo ''"]
    stdout: StdioCollector {
      onStreamFinished: {
        var lines = String(text || "").split("\n")
        for (var i = 0; i < lines.length; i++) {
          var line = lines[i].trim()
          if (line.indexOf("NL=") === 0) {
            try {
              var nl = JSON.parse(line.slice(3))
              ccWin.nightLightOn = nl && nl.enabled === true
            } catch (e) {}
          } else if (line.indexOf("ID=") === 0) {
            try {
              var idl = JSON.parse(line.slice(3))
              ccWin.stayAwakeOn = idl && idl.enabled === false
            } catch (e) {}
          } else if (line.indexOf("BR=") === 0) {
            var rawBr = line.slice(3).trim()
            if (rawBr !== "") {
              var parts = rawBr.split(",")
              if (parts.length >= 4) {
                var pct = parseFloat(String(parts[3]).replace("%", ""))
                if (isFinite(pct)) {
                  ccWin.hasBacklight = true
                  ccWin.displayBrightness = Math.max(0.05, Math.min(1.0, pct / 100.0))
                }
              }
            } else {
              ccWin.hasBacklight = false
            }
          } else if (line.indexOf("BAT=") === 0) {
            var b = parseInt(line.slice(4).trim(), 10)
            ccWin.batteryPct = isFinite(b) ? Math.max(0, Math.min(100, b)) : -1
          } else if (line.indexOf("BSTS=") === 0) {
            ccWin.batteryStatus = line.slice(5).trim()
          }
        }
      }
    }
  }

  Timer {
    id: delayedRefresh
    interval: 450
    repeat: false
    onTriggered: ccWin.refreshStatus()
  }

  readonly property var sink: Pipewire.defaultAudioSink
  PwObjectTracker {
    objects: ccWin.sink ? [ccWin.sink] : []
  }
  readonly property bool sinkMuted: !!(sink && sink.audio && sink.audio.muted)
  readonly property real sinkVolume: (sink && sink.audio && isFinite(sink.audio.volume)) ? Math.max(0, Math.min(1, sink.audio.volume)) : 0.5

  visible: open || cardOpacity > 0.01
  color: "transparent"
  implicitWidth: 348
  implicitHeight: Math.ceil(ccCard.implicitHeight) + 16

  anchor {
    window: ccWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!ccWin.anchorWindow) return
      var w = ccWin.implicitWidth
      var sw = ccWin.anchorWindow.width
      var x = Math.max(8, Math.min(sw - w - 10, Math.round(ccWin.anchorX - w + 40)))
      ccWin.anchor.rect.x = x
      ccWin.anchor.rect.y = ccWin.openUpward
        ? Math.max(8, Math.round(ccWin.anchorY - ccWin.implicitHeight))
        : Math.round(ccWin.anchorY)
    }
  }

  HyprlandFocusGrab {
    active: ccWin.open
    windows: ccWin.anchorWindow ? [ccWin, ccWin.anchorWindow] : [ccWin]
    onCleared: ccWin.close()
  }

  property real cardOpacity: open ? 1.0 : 0.0
  property real cardScale: open ? 1.0 : 0.96
  property real cardSlideY: open ? 0 : -8

  Behavior on cardOpacity { NumberAnimation { duration: Style.duration(ccWin.open ? 175 : 120); easing.type: Easing.OutCubic } }
  Behavior on cardScale { NumberAnimation { duration: Style.duration(ccWin.open ? 190 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on cardSlideY { NumberAnimation { duration: Style.duration(ccWin.open ? 190 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

  readonly property color bgBase: Commons.Color.popups.background
  readonly property color fgColor: Commons.Color.popups.text
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property color surfaceColor: {
    if (surfaceMode === "glass") return "transparent"
    if (surfaceMode === "opaque") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.98)
    if (surfaceMode === "clear") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.72)
    return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.88)
  }
  readonly property color moduleFill: darkTheme ? Qt.rgba(1, 1, 1, 0.065) : Qt.rgba(0, 0, 0, 0.045)
  readonly property color moduleHoverFill: darkTheme ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.08)
  readonly property color moduleBorder: darkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.09)

  // Authentic macOS Tahoe Toggle Tile Module
  component GlassTile: Rectangle {
    id: gt
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    signal clicked()

    Layout.fillWidth: true
    Layout.preferredHeight: 56
    radius: 14
    color: gt.active
      ? Util.alpha(ccWin.accentColor, ccWin.darkTheme ? 0.24 : 0.18)
      : (gtMouse.containsMouse ? ccWin.moduleHoverFill : ccWin.moduleFill)
    border.width: 1
    border.color: gt.active
      ? Util.alpha(ccWin.accentColor, 0.48)
      : ccWin.moduleBorder
    scale: gtMouse.pressed ? 0.975 : 1.0
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(100); easing.type: Easing.OutCubic } }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 11
      anchors.rightMargin: 10
      spacing: 9

      Rectangle {
        Layout.preferredWidth: 32
        Layout.preferredHeight: 32
        radius: 16
        color: gt.active
          ? ccWin.accentColor
          : (ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08))
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }

        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: gt.icon
          color: gt.active ? Commons.Color.background : ccWin.fgColor
          font.family: Style.font.family
          font.pixelSize: 14
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        spacing: 1
        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: gt.title
          color: ccWin.fgColor
          font.family: Style.font.family
          font.pixelSize: 11
          font.weight: Font.DemiBold
        }
        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: gt.subtitle
          color: gt.active ? Util.alpha(ccWin.fgColor, 0.78) : Util.alpha(ccWin.fgColor, 0.56)
          font.family: Style.font.family
          font.pixelSize: 9
        }
      }
    }

    MouseArea {
      id: gtMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: gt.clicked()
    }
  }

  // Authentic macOS Tahoe Mini Capsule Slider for Liquid Glass Studio
  component GlassCapsuleSlider: RowLayout {
    id: gs
    property string label: ""
    property real value: 0.5
    property real minVal: 0.0
    property real maxVal: 1.0
    property string valueText: Math.round(value * 100) + "%"
    readonly property real normRatio: Math.max(0, Math.min(1, (gs.value - gs.minVal) / Math.max(0.0001, gs.maxVal - gs.minVal)))
    signal adjusted(real nextValue)

    Layout.fillWidth: true
    spacing: 8

    Text {
      Layout.preferredWidth: 74
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: gs.label
      color: Util.alpha(ccWin.fgColor, 0.80)
      font.family: Style.font.family
      font.pixelSize: 10
      font.weight: Font.Medium
    }

    Item {
      id: gsTrack
      Layout.fillWidth: true
      Layout.preferredHeight: 18

      // Rounded pill capsule track
      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 12
        radius: 6
        color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09)
        border.width: 1
        border.color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
        clip: true

        // Filled Tahoe pill bar
        Rectangle {
          anchors.left: parent.left
          anchors.top: parent.top
          anchors.bottom: parent.bottom
          width: Math.max(height, parent.width * gs.normRatio)
          radius: height / 2
          color: gsMouse.containsMouse || gsMouse.pressed
            ? Util.mix(ccWin.accentColor, "#ffffff", 0.12)
            : ccWin.accentColor
          Behavior on color { ColorAnimation { duration: Style.duration(110) } }

          // Subtle Tahoe circular thumb cap inside leading edge of capsule
          Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 2
            anchors.verticalCenter: parent.verticalCenter
            width: 8
            height: 8
            radius: 4
            color: Qt.rgba(1, 1, 1, 0.92)
            opacity: gs.normRatio > 0.04 ? 0.95 : 0.65
          }
        }
      }

      MouseArea {
        id: gsMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        function emitAt(mx) {
          var ratio = Math.max(0, Math.min(1, mx / Math.max(1, gsTrack.width)))
          gs.adjusted(gs.minVal + ratio * (gs.maxVal - gs.minVal))
        }
        onPressed: function(mouse) { emitAt(mouse.x) }
        onPositionChanged: function(mouse) { if (pressed) emitAt(mouse.x) }
      }
    }

    Text {
      Layout.preferredWidth: 34
      horizontalAlignment: Text.AlignRight
      textFormat: Text.PlainText
      text: gs.valueText
      color: Util.alpha(ccWin.fgColor, 0.84)
      font.family: Style.font.family
      font.pixelSize: 9
      font.bold: true
    }
  }

  Item {
    anchors.fill: parent
    focus: ccWin.open
    Keys.onEscapePressed: ccWin.close()

    Rectangle {
      id: ccCard
      anchors.centerIn: parent
      width: 332
      implicitHeight: ccCol.implicitHeight + 28
      radius: 18
      color: ccWin.surfaceColor
      border.width: 1
      border.color: ccWin.darkTheme
        ? Qt.rgba(1, 1, 1, ccWin.surfaceMode === "glass" ? 0.24 : 0.18)
        : Qt.rgba(0, 0, 0, 0.14)
      opacity: ccWin.cardOpacity
      scale: ccWin.cardScale
      transform: Translate { y: ccWin.cardSlideY }

      // Translucent Apple Tahoe Liquid Glass Surface (blends live apps + wallpaper via Hyprland popup blur!)
      LiquidGlassSurface {
        anchors.fill: parent
        visible: ccWin.surfaceMode === "glass"
        cornerRadius: parent.radius
        tintColor: ccWin.bgBase
        accentColor: ccWin.accentColor
        tintAlpha: ccWin.taskbarRoot
          ? Math.min(0.62, Math.max(0.32, ccWin.taskbarRoot.glassOpacity + 0.16))
          : 0.40
        refraction: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassRefraction : 0.65
        dispersion: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassDispersion : 0.48
        blurPx: ccWin.taskbarRoot ? Math.max(4.5, ccWin.taskbarRoot.glassBlur + 1.5) : 6.0
        glowWeight: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassGlow : 0.32
        noiseAmount: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassNoise : 0.025
        squirclePower: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassPower : 3.2
        cornerLight: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassCornerLight : 0.65
      }

      // Non-glass fallback refraction sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: ccWin.surfaceMode !== "opaque" && ccWin.surfaceMode !== "glass"
        gradient: Gradient {
          GradientStop { position: 0.0; color: ccWin.darkTheme ? Util.alpha(Util.mix("#ffffff", ccWin.accentColor, 0.16), 0.14) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.07) }
        }
      }

      // Subtle Tahoe outer separation inner hairline
      Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, parent.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.38)
      }

      // Specular top rim highlight
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        height: 1
        color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.72)
      }

      ColumnLayout {
        id: ccCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 11

        // Header Row
        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "CONTROL CENTER"
            color: Util.alpha(ccWin.fgColor, 0.58)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.1
          }
          Rectangle {
            visible: ccWin.batteryPct >= 0
            radius: 7
            height: 18
            implicitWidth: batText.implicitWidth + 12
            color: ccWin.moduleFill
            border.width: 1
            border.color: ccWin.moduleBorder

            Text {
              id: batText
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: (ccWin.batteryStatus === "Charging" ? "\u{F0084} " : "\u{F0079} ")
                + ccWin.batteryPct + "%"
              color: ccWin.batteryStatus === "Charging"
                ? ccWin.accentColor
                : Util.alpha(ccWin.fgColor, 0.86)
              font.family: Style.font.family
              font.pixelSize: 9
              font.weight: Font.DemiBold
            }
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: "Esc to close"
            color: Util.alpha(ccWin.fgColor, 0.42)
            font.family: Style.font.family
            font.pixelSize: 9
          }
        }

        // 2x2 Interactive Tahoe Feature Tiles
        GridLayout {
          Layout.fillWidth: true
          columns: 2
          rowSpacing: 8
          columnSpacing: 8

          GlassTile {
            icon: "\u{F0594}"
            title: "Night Light"
            subtitle: ccWin.nightLightOn ? "Warm filter ON" : "Standard display"
            active: ccWin.nightLightOn
            onClicked: {
              ccWin.nightLightOn = !ccWin.nightLightOn
              if (ccWin.taskbarRoot) ccWin.taskbarRoot.run("omarchy toggle nightlight")
              delayedRefresh.restart()
            }
          }

          GlassTile {
            icon: "\u{F0176}"
            title: "Stay Awake"
            subtitle: ccWin.stayAwakeOn ? "Idle lock paused" : "Auto-sleep normal"
            active: ccWin.stayAwakeOn
            onClicked: {
              ccWin.stayAwakeOn = !ccWin.stayAwakeOn
              if (ccWin.taskbarRoot) ccWin.taskbarRoot.run("omarchy toggle idle toggle")
              delayedRefresh.restart()
            }
          }

          GlassTile {
            icon: "\u{F056E}"
            title: "Widgets"
            subtitle: (ccWin.taskbarRoot && ccWin.taskbarRoot.showDesktopWidgets) ? "Visible on desktop" : "Hidden"
            active: !!(ccWin.taskbarRoot && ccWin.taskbarRoot.showDesktopWidgets)
            onClicked: if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ showDesktopWidgets: !ccWin.taskbarRoot.showDesktopWidgets })
          }

          GlassTile {
            icon: "\u{F018D}"
            title: "Floating"
            subtitle: (ccWin.taskbarRoot && ccWin.taskbarRoot.floating) ? "Liquid Islands" : "Full-Width Edge"
            active: !!(ccWin.taskbarRoot && ccWin.taskbarRoot.floating)
            onClicked: if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ floating: !ccWin.taskbarRoot.floating })
          }
        }

        // Authentic macOS Tahoe Sound Module (28px Pill-Capsule Slider)
        Rectangle {
          Layout.fillWidth: true
          implicitHeight: volCol.implicitHeight + 18
          radius: 14
          color: ccWin.moduleFill
          border.width: 1
          border.color: ccWin.moduleBorder

          ColumnLayout {
            id: volCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 9
            spacing: 7

            RowLayout {
              Layout.fillWidth: true
              Text {
                textFormat: Text.PlainText
                text: "Sound"
                color: Util.alpha(ccWin.fgColor, 0.88)
                font.family: Style.font.family
                font.pixelSize: 10
                font.weight: Font.DemiBold
              }
              Item { Layout.fillWidth: true }
              Text {
                textFormat: Text.PlainText
                text: ccWin.sinkMuted ? "Muted" : (Math.round(ccWin.sinkVolume * 100) + "%")
                color: ccWin.sinkMuted ? Commons.Color.urgent : Util.alpha(ccWin.fgColor, 0.68)
                font.family: Style.font.family
                font.pixelSize: 10
                font.bold: true
              }
            }

            // Thick 28px macOS Tahoe Pill-Capsule Track
            Item {
              id: volTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 28

              readonly property real effectiveRatio: ccWin.sinkMuted ? 0.0 : ccWin.sinkVolume
              readonly property real fillW: Math.max(28, width * effectiveRatio)

              Rectangle {
                anchors.fill: parent
                radius: 14
                color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09)
                border.width: 1
                border.color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)
                clip: true

                // Filled capsule bar
                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: volTrack.fillW
                  radius: 14
                  color: ccWin.sinkMuted
                    ? Util.alpha(Commons.Color.urgent, 0.36)
                    : (ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.90) : ccWin.accentColor)
                  Behavior on color { ColorAnimation { duration: Style.duration(130) } }

                  // Subtle circular thumb highlight at the capsule tip
                  Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    visible: !ccWin.sinkMuted && volTrack.fillW > 36
                    color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.96) : Qt.rgba(1, 1, 1, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.08)
                  }
                }
              }

              // Drag / click across the capsule to adjust volume
              MouseArea {
                id: volDragMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function applyAt(mx) {
                  if (!ccWin.sink || !ccWin.sink.audio) return
                  var usable = Math.max(1, volTrack.width - 28)
                  var ratio = Math.max(0, Math.min(1, (mx - 14) / usable))
                  ccWin.sink.audio.muted = false
                  ccWin.sink.audio.volume = ratio
                }
                onPressed: function(mouse) { applyAt(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) applyAt(mouse.x) }
              }

              // Embedded Speaker Glyph inside the left side of the capsule (click to toggle mute)
              Item {
                id: muteBtn
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 30

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: ccWin.sinkMuted ? "\u{F0581}" : (ccWin.sinkVolume < 0.35 ? "\u{F057F}" : "\u{F057E}")
                  color: ccWin.sinkMuted
                    ? ccWin.fgColor
                    : (ccWin.darkTheme ? Qt.rgba(0.10, 0.12, 0.16, 0.92) : "#FFFFFF")
                  font.family: Style.font.family
                  font.pixelSize: 14
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: function(mouse) {
                    mouse.accepted = true
                    if (ccWin.sink && ccWin.sink.audio) ccWin.sink.audio.muted = !ccWin.sink.audio.muted
                  }
                }
              }

              // Right-aligned live percentage inside track when room permits
              Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: volTrack.fillW < (volTrack.width - 42)
                textFormat: Text.PlainText
                text: ccWin.sinkMuted ? "Mute" : (Math.round(ccWin.sinkVolume * 100) + "%")
                color: Util.alpha(ccWin.fgColor, 0.62)
                font.family: Style.font.family
                font.pixelSize: 9
                font.bold: true
              }
            }
          }
        }

        // macOS Tahoe Display Brightness Capsule Slider Module
        Rectangle {
          visible: ccWin.hasBacklight
          Layout.fillWidth: true
          implicitHeight: brightCol.implicitHeight + 18
          radius: 14
          color: ccWin.moduleFill
          border.width: 1
          border.color: ccWin.moduleBorder

          ColumnLayout {
            id: brightCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 9
            spacing: 6

            RowLayout {
              Layout.fillWidth: true
              Text {
                textFormat: Text.PlainText
                text: "DISPLAY"
                color: Util.alpha(ccWin.fgColor, 0.56)
                font.family: Style.font.family
                font.pixelSize: 9
                font.bold: true
                font.letterSpacing: 0.9
              }
              Item { Layout.fillWidth: true }
              Text {
                textFormat: Text.PlainText
                text: Math.round(ccWin.displayBrightness * 100) + "%"
                color: Util.alpha(ccWin.fgColor, 0.85)
                font.family: Style.font.family
                font.pixelSize: 10
                font.bold: true
              }
            }

            Item {
              id: brightTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 28

              readonly property real fillW: Math.max(28, width * ccWin.displayBrightness)

              Rectangle {
                anchors.fill: parent
                radius: 14
                color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09)
                border.width: 1
                border.color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)
                clip: true

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: brightTrack.fillW
                  radius: 14
                  color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.90) : ccWin.accentColor

                  Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    visible: brightTrack.fillW > 36
                    color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.96) : Qt.rgba(1, 1, 1, 0.92)
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.08)
                  }
                }
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                function applyAt(mx) {
                  var usable = Math.max(1, brightTrack.width - 28)
                  var ratio = Math.max(0.05, Math.min(1.0, (mx - 14) / usable))
                  ccWin.displayBrightness = ratio
                  ccWin.pendingBrightnessPct = Math.max(5, Math.min(100, Math.round(ratio * 100)))
                  brightnessApplyTimer.restart()
                }
                onPressed: function(mouse) { applyAt(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) applyAt(mouse.x) }
              }

              Item {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 30

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: ccWin.displayBrightness < 0.35 ? "\u{F00DE}" : (ccWin.displayBrightness < 0.7 ? "\u{F00DF}" : "\u{F00E0}")
                  color: ccWin.darkTheme ? Qt.rgba(0.10, 0.12, 0.16, 0.92) : "#FFFFFF"
                  font.family: Style.font.family
                  font.pixelSize: 14
                }
              }

              Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                visible: brightTrack.fillW < (brightTrack.width - 42)
                textFormat: Text.PlainText
                text: Math.round(ccWin.displayBrightness * 100) + "%"
                color: Util.alpha(ccWin.fgColor, 0.62)
                font.family: Style.font.family
                font.pixelSize: 9
                font.bold: true
              }
            }
          }
        }

        // Surface Material Segmented Control + Collapsible Liquid Glass Studio
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 7

          Text {
            textFormat: Text.PlainText
            text: "SURFACE MATERIAL"
            color: Util.alpha(ccWin.fgColor, 0.52)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 0.9
          }

          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            radius: 11
            color: ccWin.moduleFill
            border.width: 1
            border.color: ccWin.moduleBorder

            RowLayout {
              anchors.fill: parent
              anchors.margins: 3
              spacing: 3

              Repeater {
                model: [
                  { key: "glass", label: "Glass" },
                  { key: "blurred", label: "Blur" },
                  { key: "clear", label: "Clear" },
                  { key: "opaque", label: "Solid" }
                ]
                delegate: Rectangle {
                  required property var modelData
                  readonly property bool sel: ccWin.surfaceMode === modelData.key
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  radius: 8
                  color: sel
                    ? Util.alpha(ccWin.accentColor, ccWin.darkTheme ? 0.30 : 0.22)
                    : (smM.containsMouse ? ccWin.moduleHoverFill : "transparent")
                  border.width: sel ? 1 : 0
                  border.color: Util.alpha(ccWin.accentColor, 0.55)
                  Behavior on color { ColorAnimation { duration: Style.duration(120) } }

                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData.label
                    color: sel ? ccWin.fgColor : Util.alpha(ccWin.fgColor, 0.74)
                    font.family: Style.font.family
                    font.pixelSize: 10
                    font.weight: sel ? Font.DemiBold : Font.Normal
                  }
                  MouseArea {
                    id: smM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: modelData.key })
                  }
                }
              }
            }
          }

          // Collapsible Liquid Glass Studio Sub-Card
          Rectangle {
            Layout.fillWidth: true
            implicitHeight: studioCol.implicitHeight + 18
            radius: 14
            color: ccWin.moduleFill
            border.width: 1
            border.color: ccWin.studioExpanded
              ? Util.alpha(ccWin.accentColor, ccWin.darkTheme ? 0.28 : 0.22)
              : ccWin.moduleBorder
            Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }

            ColumnLayout {
              id: studioCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: 9
              spacing: 6

              // 1-Click Collapsible Studio Header
              Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 20

                MouseArea {
                  id: studioHeaderMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: ccWin.studioExpanded = !ccWin.studioExpanded
                }

                RowLayout {
                  anchors.fill: parent
                  spacing: 6

                  Text {
                    textFormat: Text.PlainText
                    text: "Liquid Glass Studio " + (ccWin.studioExpanded ? "\u25BE" : "\u25B8")
                    color: studioHeaderMouse.containsMouse
                      ? ccWin.fgColor
                      : Util.alpha(ccWin.fgColor, 0.78)
                    font.family: Style.font.family
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                  }

                  Item { Layout.fillWidth: true }

                  Rectangle {
                    visible: ccWin.studioExpanded
                    width: 46
                    height: 18
                    radius: 9
                    color: rstM.containsMouse
                      ? Util.alpha(ccWin.accentColor, 0.28)
                      : (ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.07))
                    border.width: 1
                    border.color: rstM.containsMouse ? Util.alpha(ccWin.accentColor, 0.45) : "transparent"
                    Behavior on color { ColorAnimation { duration: Style.duration(110) } }

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "Reset"
                      color: ccWin.fgColor
                      font.family: Style.font.family
                      font.pixelSize: 9
                      font.weight: Font.Medium
                    }
                    MouseArea {
                      id: rstM
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: function(mouse) {
                        mouse.accepted = true
                        if (ccWin.taskbarRoot) ccWin.taskbarRoot.resetGlassDefaults()
                      }
                    }
                  }
                }
              }

              // All 7 Live Liquid Glass Tuning Mini Capsule Sliders
              ColumnLayout {
                id: studioBody
                Layout.fillWidth: true
                visible: ccWin.studioExpanded
                spacing: 5

                GlassCapsuleSlider {
                  label: "Refraction"
                  minVal: 0.0
                  maxVal: 1.0
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassRefraction : 0.65
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassRefraction: Number(v.toFixed(2)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Dispersion"
                  minVal: 0.0
                  maxVal: 1.0
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassDispersion : 0.48
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassDispersion: Number(v.toFixed(2)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Optical Blur"
                  minVal: 0.0
                  maxVal: 16.0
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassBlur : 4.5
                  valueText: value.toFixed(1) + "px"
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassBlur: Number(v.toFixed(1)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Rim Glow"
                  minVal: 0.0
                  maxVal: 0.60
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassGlow : 0.28
                  valueText: Math.round((value / 0.60) * 100) + "%"
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassGlow: Number(v.toFixed(2)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Corner Light"
                  minVal: 0.0
                  maxVal: 1.0
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassCornerLight : 0.55
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassCornerLight: Number(v.toFixed(2)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Frost Noise"
                  minVal: 0.0
                  maxVal: 0.15
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassNoise : 0.035
                  valueText: Math.round((value / 0.15) * 100) + "%"
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassNoise: Number(v.toFixed(3)) })
                  }
                }

                GlassCapsuleSlider {
                  label: "Glass Tint"
                  minVal: 0.08
                  maxVal: 0.72
                  value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassOpacity : 0.26
                  onAdjusted: function(v) {
                    if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassOpacity: Number(v.toFixed(2)) })
                  }
                }
              }
            }
          }
        }

        // Desktop Presets Row
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 5
          Text {
            textFormat: Text.PlainText
            text: "DESKTOP PRESETS"
            color: Util.alpha(ccWin.fgColor, 0.52)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 0.9
          }
          RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
              model: [
                { key: "zen", label: "Zen" },
                { key: "win11", label: "Win 11" },
                { key: "liquid", label: "Liquid" },
                { key: "clear", label: "Clear" }
              ]
              delegate: Rectangle {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: 10
                color: prM.containsMouse ? Util.alpha(ccWin.accentColor, 0.24) : ccWin.moduleFill
                border.width: 1
                border.color: prM.containsMouse ? Util.alpha(ccWin.accentColor, 0.48) : ccWin.moduleBorder
                scale: prM.pressed ? 0.97 : 1.0
                Behavior on color { ColorAnimation { duration: Style.duration(120) } }
                Behavior on scale { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }

                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData.label
                  color: ccWin.fgColor
                  font.family: Style.font.family
                  font.pixelSize: 10
                  font.weight: Font.Medium
                }
                MouseArea {
                  id: prM
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: if (ccWin.taskbarRoot) ccWin.taskbarRoot.applyPreset(modelData.key)
                }
              }
            }
          }
        }

        // Quick System Actions Footer
        RowLayout {
          Layout.fillWidth: true
          spacing: 6
          Repeater {
            model: [
              { icon: "\u{F0100}", label: "Shot", fn: function() { ccWin.close(); if (ccWin.taskbarRoot) ccWin.taskbarRoot.run("omarchy capture screenshot") } },
              { icon: "\u{F02E9}", label: "Wall", fn: function() { ccWin.close(); if (ccWin.taskbarRoot) ccWin.taskbarRoot.openOmarchyMenu("background") } },
              { icon: "\u{F03D8}", label: "Theme", fn: function() { ccWin.close(); if (ccWin.taskbarRoot) ccWin.taskbarRoot.openOmarchyMenu("theme") } },
              { icon: "\u{F033E}", label: "Lock", fn: function() { ccWin.close(); if (ccWin.taskbarRoot) ccWin.taskbarRoot.run("omarchy system lock") } }
            ]
            delegate: Rectangle {
              required property var modelData
              Layout.fillWidth: true
              Layout.preferredHeight: 32
              radius: 10
              color: qaM.containsMouse ? ccWin.moduleHoverFill : ccWin.moduleFill
              border.width: 1
              border.color: qaM.containsMouse ? Util.alpha(ccWin.fgColor, 0.18) : ccWin.moduleBorder
              scale: qaM.pressed ? 0.97 : 1.0
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
              Behavior on scale { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }

              Row {
                anchors.centerIn: parent
                spacing: 4
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: modelData.icon
                  color: ccWin.accentColor
                  font.family: Style.font.family
                  font.pixelSize: 12
                }
                Text {
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: modelData.label
                  color: ccWin.fgColor
                  font.family: Style.font.family
                  font.pixelSize: 10
                  font.weight: Font.Medium
                }
              }
              MouseArea {
                id: qaM
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: modelData.fn()
              }
            }
          }
        }
      }
    }
  }
}
