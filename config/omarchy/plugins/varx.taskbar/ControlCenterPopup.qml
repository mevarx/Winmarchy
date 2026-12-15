import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons

// Unified Apple Liquid Glass × Windows 11 Pro Control Center Flyout.
PopupWindow {
  id: ccWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property real anchorX: 1100
  property real anchorY: 40
  property bool open: false
  property string surfaceMode: "glass"

  signal dismissed()

  property bool nightLightOn: false
  property bool stayAwakeOn: false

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

  Process {
    id: statusProc
    command: ["sh", "-c", "printf 'NL='; omarchy toggle nightlight --status 2>/dev/null || echo '{}'; printf 'ID='; omarchy toggle idle status 2>/dev/null || echo '{}'"]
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
  implicitWidth: 344
  implicitHeight: Math.ceil(ccCard.implicitHeight) + 16

  anchor {
    window: ccWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!ccWin.anchorWindow) return
      var w = ccWin.implicitWidth
      var screenW = ccWin.anchorWindow.width
      var x = Math.max(8, Math.min(screenW - w - 10, Math.round(ccWin.anchorX - w + 40)))
      ccWin.anchor.rect.x = x
      ccWin.anchor.rect.y = Math.round(ccWin.anchorY)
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
  readonly property color surfaceColor: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : 0.90)

  component GlassTile: Rectangle {
    id: gt
    property string icon: ""
    property string title: ""
    property string subtitle: ""
    property bool active: false
    signal clicked()

    Layout.fillWidth: true
    Layout.preferredHeight: 54
    radius: 12
    color: gt.active
      ? Util.alpha(ccWin.accentColor, 0.24)
      : (gtMouse.containsMouse ? Util.alpha(ccWin.fgColor, 0.11) : Util.alpha(ccWin.fgColor, 0.06))
    border.width: 1
    border.color: gt.active ? Util.alpha(ccWin.accentColor, 0.50) : Util.alpha(ccWin.fgColor, 0.10)
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }

    RowLayout {
      anchors.fill: parent
      anchors.leftMargin: 11
      anchors.rightMargin: 10
      spacing: 9

      Rectangle {
        Layout.preferredWidth: 30
        Layout.preferredHeight: 30
        radius: 15
        color: gt.active ? ccWin.accentColor : Util.alpha(ccWin.fgColor, 0.12)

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
          font.bold: true
        }
        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: gt.subtitle
          color: Util.alpha(ccWin.fgColor, 0.62)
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

  component GlassSlider: RowLayout {
    id: gs
    property string label: ""
    property real value: 0.5
    property real minVal: 0.0
    property real maxVal: 1.0
    property string valueText: Math.round(value * 100) + "%"
    signal adjusted(real nextValue)

    Layout.fillWidth: true
    spacing: 8

    Text {
      Layout.preferredWidth: 74
      textFormat: Text.PlainText
      text: gs.label
      color: Util.alpha(ccWin.fgColor, 0.78)
      font.family: Style.font.family
      font.pixelSize: 10
    }

    Item {
      id: gsTrack
      Layout.fillWidth: true
      Layout.preferredHeight: 18

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Util.alpha(ccWin.fgColor, 0.14)

        Rectangle {
          height: parent.height
          radius: 2
          width: Math.max(4, parent.width * Math.max(0, Math.min(1, (gs.value - gs.minVal) / Math.max(0.0001, gs.maxVal - gs.minVal))))
          color: ccWin.accentColor
        }
      }

      MouseArea {
        anchors.fill: parent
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
      Layout.preferredWidth: 32
      horizontalAlignment: Text.AlignRight
      textFormat: Text.PlainText
      text: gs.valueText
      color: Util.alpha(ccWin.fgColor, 0.85)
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
      width: 328
      implicitHeight: ccCol.implicitHeight + 28
      radius: 18
      color: ccWin.surfaceColor
      border.width: 1
      border.color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
      opacity: ccWin.cardOpacity
      scale: ccWin.cardScale
      transform: Translate { y: ccWin.cardSlideY }

      // MacShell Tahoe Corner-Light Liquid Glass shader on Control Center card itself!
      LiquidGlassSurface {
        anchors.fill: parent
        visible: ccWin.surfaceMode === "glass"
        cornerRadius: parent.radius
        tintColor: ccWin.bgBase
        accentColor: ccWin.accentColor
        tintAlpha: Math.max(0.78, ccWin.taskbarRoot ? ccWin.taskbarRoot.glassOpacity + 0.52 : 0.80)
        refraction: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassRefraction : 0.50
        glowWeight: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassGlow : 0.28
        noiseAmount: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassNoise : 0.030
        squirclePower: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassPower : 3.2
        cornerLight: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassCornerLight : 0.55
      }

      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: ccWin.surfaceMode !== "opaque" && ccWin.surfaceMode !== "glass"
        gradient: Gradient {
          GradientStop { position: 0.0; color: ccWin.darkTheme ? Util.alpha(Util.mix("#ffffff", ccWin.accentColor, 0.16), 0.15) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.07) }
        }
      }

      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        height: 1
        color: ccWin.darkTheme ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.65)
      }

      ColumnLayout {
        id: ccCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12

        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "CONTROL CENTER"
            color: Util.alpha(ccWin.fgColor, 0.56)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.1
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

        // 2x2 Interactive Glass Feature Tiles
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

        // Live Volume Slider Card
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 46
          radius: 12
          color: Util.alpha(ccWin.fgColor, 0.06)
          border.width: 1
          border.color: Util.alpha(ccWin.fgColor, 0.10)

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10

            Text {
              textFormat: Text.PlainText
              text: ccWin.sinkMuted ? "\u{F0581}" : "\u{F057E}"
              color: ccWin.sinkMuted ? Commons.Color.urgent : ccWin.accentColor
              font.family: Style.font.family
              font.pixelSize: 16
              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: if (ccWin.sink && ccWin.sink.audio) ccWin.sink.audio.muted = !ccWin.sink.audio.muted
              }
            }

            // Interactive Slider Track
            Item {
              id: volTrack
              Layout.fillWidth: true
              Layout.preferredHeight: 22

              Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Util.alpha(ccWin.fgColor, 0.14)

                Rectangle {
                  height: parent.height
                  radius: 3
                  width: Math.max(6, parent.width * (ccWin.sinkMuted ? 0 : ccWin.sinkVolume))
                  color: ccWin.accentColor
                }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function applyAt(mx) {
                  if (!ccWin.sink || !ccWin.sink.audio) return
                  var ratio = Math.max(0, Math.min(1, mx / volTrack.width))
                  ccWin.sink.audio.muted = false
                  ccWin.sink.audio.volume = ratio
                }
                onPressed: function(mouse) { applyAt(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) applyAt(mouse.x) }
              }
            }

            Text {
              Layout.preferredWidth: 34
              horizontalAlignment: Text.AlignRight
              textFormat: Text.PlainText
              text: ccWin.sinkMuted ? "Mute" : (Math.round(ccWin.sinkVolume * 100) + "%")
              color: Util.alpha(ccWin.fgColor, 0.85)
              font.family: Style.font.family
              font.pixelSize: 10
              font.bold: true
            }
          }
        }

        // Surface Style Segmented Picker + Live Liquid Glass Controls
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 6
          Text {
            textFormat: Text.PlainText
            text: "SURFACE MATERIAL"
            color: Util.alpha(ccWin.fgColor, 0.50)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 0.9
          }
          Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: 9
            color: Util.alpha(ccWin.fgColor, 0.06)
            border.width: 1
            border.color: Util.alpha(ccWin.fgColor, 0.10)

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
                  radius: 6
                  color: sel ? Util.alpha(ccWin.accentColor, 0.28) : (smM.containsMouse ? Util.alpha(ccWin.fgColor, 0.10) : "transparent")
                  border.width: sel ? 1 : 0
                  border.color: Util.alpha(ccWin.accentColor, 0.55)
                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: modelData.label
                    color: sel ? ccWin.fgColor : Util.alpha(ccWin.fgColor, 0.76)
                    font.family: Style.font.family
                    font.pixelSize: 10
                    font.bold: sel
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

          // Live Liquid Glass Tuning Sliders (OverShifted/LiquidGlass parameters)
          Rectangle {
            Layout.fillWidth: true
            implicitHeight: studioCol.implicitHeight + 16
            radius: 12
            color: Util.alpha(ccWin.fgColor, 0.05)
            border.width: 1
            border.color: Util.alpha(ccWin.fgColor, 0.09)

            ColumnLayout {
              id: studioCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.margins: 8
              spacing: 5

              RowLayout {
                Layout.fillWidth: true
                Text {
                  textFormat: Text.PlainText
                  text: "LIQUID GLASS TUNING"
                  color: Util.alpha(ccWin.fgColor, 0.52)
                  font.family: Style.font.family
                  font.pixelSize: 9
                  font.bold: true
                  font.letterSpacing: 0.8
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                  width: 44
                  height: 17
                  radius: 5
                  color: rstM.containsMouse ? Util.alpha(ccWin.accentColor, 0.26) : Util.alpha(ccWin.fgColor, 0.08)
                  Text {
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: "Reset"
                    color: ccWin.fgColor
                    font.family: Style.font.family
                    font.pixelSize: 9
                  }
                  MouseArea {
                    id: rstM
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: if (ccWin.taskbarRoot) ccWin.taskbarRoot.resetGlassDefaults()
                  }
                }
              }

              GlassSlider {
                label: "Refraction"
                minVal: 0.0
                maxVal: 1.0
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassRefraction : 0.65
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassRefraction: Number(v.toFixed(2)) })
                }
              }

              GlassSlider {
                label: "Dispersion"
                minVal: 0.0
                maxVal: 1.0
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassDispersion : 0.48
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassDispersion: Number(v.toFixed(2)) })
                }
              }

              GlassSlider {
                label: "Optical Blur"
                minVal: 0.0
                maxVal: 16.0
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassBlur : 4.5
                valueText: value.toFixed(1) + "px"
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassBlur: Number(v.toFixed(1)) })
                }
              }

              GlassSlider {
                label: "Rim Glow"
                minVal: 0.0
                maxVal: 0.60
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassGlow : 0.28
                valueText: Math.round((value / 0.60) * 100) + "%"
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassGlow: Number(v.toFixed(2)) })
                }
              }

              GlassSlider {
                label: "Corner Light"
                minVal: 0.0
                maxVal: 1.0
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassCornerLight : 0.55
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassCornerLight: Number(v.toFixed(2)) })
                }
              }

              GlassSlider {
                label: "Frost Noise"
                minVal: 0.0
                maxVal: 0.15
                value: ccWin.taskbarRoot ? ccWin.taskbarRoot.glassNoise : 0.035
                valueText: Math.round((value / 0.15) * 100) + "%"
                onAdjusted: function(v) {
                  if (ccWin.taskbarRoot) ccWin.taskbarRoot.updateSetting({ surfaceMode: "glass", glassNoise: Number(v.toFixed(3)) })
                }
              }

              GlassSlider {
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

        // Quick Presets Row
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 4
          Text {
            textFormat: Text.PlainText
            text: "DESKTOP PRESETS"
            color: Util.alpha(ccWin.fgColor, 0.50)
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
                Layout.preferredHeight: 28
                radius: 8
                color: prM.containsMouse ? Util.alpha(ccWin.accentColor, 0.22) : Util.alpha(ccWin.fgColor, 0.06)
                border.width: 1
                border.color: prM.containsMouse ? Util.alpha(ccWin.accentColor, 0.45) : Util.alpha(ccWin.fgColor, 0.10)
                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData.label
                  color: ccWin.fgColor
                  font.family: Style.font.family
                  font.pixelSize: 10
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
              Layout.preferredHeight: 30
              radius: 8
              color: qaM.containsMouse ? Util.alpha(ccWin.fgColor, 0.14) : Util.alpha(ccWin.fgColor, 0.06)
              Row {
                anchors.centerIn: parent
                spacing: 4
                Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: modelData.icon; color: ccWin.accentColor; font.family: Style.font.family; font.pixelSize: 12 }
                Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: modelData.label; color: ccWin.fgColor; font.family: Style.font.family; font.pixelSize: 10 }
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
