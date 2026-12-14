import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

// Windows 11 Pro Hover Snap-Layout Picker (anchored under TopNavbar Maximize button).
PopupWindow {
  id: snapWin

  property var anchorWindow: null
  property real anchorX: 120
  property real anchorY: 40
  property bool open: false
  property string surfaceMode: "glass"
  property string targetAddress: ""
  readonly property bool hovered: popupHover.hovered

  signal zoneChosen(string zone)
  signal dismissed()

  function showAt(xPos, yPos, addr) {
    anchorX = xPos
    anchorY = yPos
    targetAddress = String(addr || "")
    hoveredTip = ""
    open = true
    Qt.callLater(function() { snapWin.anchor.updateAnchor() })
  }

  function close() {
    if (!open) return
    open = false
    dismissed()
  }

  visible: open || cardOpacity > 0.01
  color: "transparent"
  implicitWidth: 328
  implicitHeight: 204

  anchor {
    window: snapWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!snapWin.anchorWindow) return
      var w = snapWin.implicitWidth
      var screenW = snapWin.anchorWindow.width
      var x = Math.max(8, Math.min(screenW - w - 8, Math.round(snapWin.anchorX - 48)))
      snapWin.anchor.rect.x = x
      snapWin.anchor.rect.y = Math.round(snapWin.anchorY)
    }
  }

  property real cardOpacity: open ? 1.0 : 0.0
  property real cardScale: open ? 1.0 : 0.96
  property real cardSlideY: open ? 0 : -6

  Behavior on cardOpacity { NumberAnimation { duration: Style.duration(snapWin.open ? 160 : 120); easing.type: Easing.OutCubic } }
  Behavior on cardScale { NumberAnimation { duration: Style.duration(snapWin.open ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on cardSlideY { NumberAnimation { duration: Style.duration(snapWin.open ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

  readonly property color bgBase: Commons.Color.popups.background
  readonly property color fgColor: Commons.Color.popups.text
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property color surfaceColor: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : 0.90)

  component SnapZone: Rectangle {
    id: zRect
    property string zoneId: ""
    property string tip: ""
    radius: 5
    color: zMouse.pressed
      ? Util.alpha(snapWin.accentColor, 0.72)
      : (zMouse.containsMouse ? Util.alpha(snapWin.accentColor, 0.46) : Util.alpha(snapWin.fgColor, 0.10))
    border.width: 1
    border.color: zMouse.containsMouse ? snapWin.accentColor : Util.alpha(snapWin.fgColor, 0.16)
    Behavior on color { ColorAnimation { duration: Style.duration(110) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(110) } }

    MouseArea {
      id: zMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: snapWin.hoveredTip = zRect.tip
      onExited: if (snapWin.hoveredTip === zRect.tip) snapWin.hoveredTip = ""
      onClicked: {
        snapWin.zoneChosen(zRect.zoneId)
        snapWin.close()
      }
    }
  }

  property string hoveredTip: ""

  Item {
    anchors.fill: parent
    HoverHandler { id: popupHover }

    Rectangle {
      anchors.fill: parent
      anchors.margins: 8
      radius: 15
      color: snapWin.surfaceColor
      border.width: 1
      border.color: snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
      opacity: snapWin.cardOpacity
      scale: snapWin.cardScale
      transform: Translate { y: snapWin.cardSlideY }

      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: snapWin.surfaceMode !== "opaque"
        gradient: Gradient {
          GradientStop { position: 0.0; color: snapWin.darkTheme ? Util.alpha(Util.mix("#ffffff", snapWin.accentColor, 0.16), 0.14) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.06) }
        }
      }

      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        color: snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.65)
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "SNAP LAYOUTS"
            color: Util.alpha(snapWin.fgColor, 0.55)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.0
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: snapWin.hoveredTip !== "" ? snapWin.hoveredTip : "Click a zone"
            color: snapWin.hoveredTip !== "" ? snapWin.accentColor : Util.alpha(snapWin.fgColor, 0.45)
            font.family: Style.font.family
            font.pixelSize: 9
          }
        }

        // 3x2 Grid of Windows 11 Snap Layout Blueprints
        GridLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          columns: 3
          rowSpacing: 8
          columnSpacing: 8

          // 1. 50 / 50 Split
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "left50"; tip: "Left Half (50%)" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "right50"; tip: "Right Half (50%)" }
          }

          // 2. 65 / 35 Focus Split
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            SnapZone { Layout.fillWidth: true; Layout.preferredWidth: 65; Layout.fillHeight: true; zoneId: "left65"; tip: "Primary Left (65%)" }
            SnapZone { Layout.fillWidth: true; Layout.preferredWidth: 35; Layout.fillHeight: true; zoneId: "right35"; tip: "Side Right (35%)" }
          }

          // 3. 3-Column Studio Split
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col1"; tip: "Left Third" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col2"; tip: "Center Third" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col3"; tip: "Right Third" }
          }

          // 4. Left Half + 2 Right Quarters
          RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "left50"; tip: "Left Half (50%)" }
            ColumnLayout {
              Layout.fillWidth: true
              Layout.fillHeight: true
              spacing: 3
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "tr"; tip: "Top-Right Quarter" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "br"; tip: "Bottom-Right Quarter" }
            }
          }

          // 5. 4-Quadrant Grid
          GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 2
            rowSpacing: 3
            columnSpacing: 3
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "tl"; tip: "Top-Left Quarter" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "tr"; tip: "Top-Right Quarter" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "bl"; tip: "Bottom-Left Quarter" }
            SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "br"; tip: "Bottom-Right Quarter" }
          }

          // 6. Full / Center Floating
          ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 3
            SnapZone {
              Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "max"; tip: "Maximize Full Screen"
              Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "Full"; color: snapWin.fgColor; font.family: Style.font.family; font.pixelSize: 9 }
            }
            SnapZone {
              Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "center"; tip: "Centered Window"
              Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "Center"; color: snapWin.fgColor; font.family: Style.font.family; font.pixelSize: 9 }
            }
          }
        }
      }
    }
  }
}
