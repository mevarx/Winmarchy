import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

// Apple macOS Tahoe × Windows 11 Pro Hover Snap-Layout Picker with Real Optical Liquid Glass.
PopupWindow {
  id: snapWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property real anchorX: 120
  property real anchorY: 40
  property bool open: false
  property string surfaceMode: "glass"
  property string targetAddress: ""
  readonly property bool hovered: popupHover.hovered

  // Safely resolves taskbarRoot even if caller omits the property
  readonly property var resolvedTaskbarRoot: taskbarRoot
    ? taskbarRoot
    : ((anchorWindow && anchorWindow.taskbarRoot) ? anchorWindow.taskbarRoot : null)

  readonly property real screenW: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.width
    : (anchorWindow ? anchorWindow.width : 1280)
  readonly property real screenH: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.height
    : 720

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
  implicitWidth: 336
  implicitHeight: 208

  anchor {
    window: snapWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!snapWin.anchorWindow) return
      var w = snapWin.implicitWidth
      var sw = snapWin.anchorWindow.width
      var x = Math.max(8, Math.min(sw - w - 8, Math.round(snapWin.anchorX - 48)))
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
  readonly property color surfaceColor: {
    if (surfaceMode === "glass") return "transparent"
    if (surfaceMode === "opaque") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.98)
    if (surfaceMode === "clear") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.72)
    return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.88)
  }

  // Real-time screen-sized mipmapped wallpaper texture for optical Snell's Law refraction
  WallpaperBackdrop {
    id: snapWallpaper
    wallpaperUrl: (snapWin.surfaceMode === "glass" && snapWin.resolvedTaskbarRoot)
      ? snapWin.resolvedTaskbarRoot.wallpaperUrl
      : ""
    screenWidth: snapWin.screenW
    screenHeight: snapWin.screenH
  }

  component SnapZone: Rectangle {
    id: zRect
    property string zoneId: ""
    property string tip: ""
    radius: 6
    color: zMouse.pressed
      ? Util.alpha(snapWin.accentColor, 0.72)
      : (zMouse.containsMouse
        ? Util.alpha(snapWin.accentColor, snapWin.darkTheme ? 0.44 : 0.36)
        : (snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.085) : Qt.rgba(0, 0, 0, 0.065)))
    border.width: 1
    border.color: zMouse.containsMouse
      ? snapWin.accentColor
      : (snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12))
    scale: zMouse.pressed ? 0.96 : 1.0
    Behavior on color { ColorAnimation { duration: Style.duration(110) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(110) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic } }

    // Subtle Apple Tahoe hover accent inner sheen
    Rectangle {
      anchors.fill: parent
      anchors.margins: 1
      radius: Math.max(0, parent.radius - 1)
      opacity: zMouse.containsMouse ? 1.0 : 0.0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      gradient: Gradient {
        GradientStop { position: 0.0; color: Util.alpha("#ffffff", snapWin.darkTheme ? 0.24 : 0.40) }
        GradientStop { position: 0.6; color: "transparent" }
        GradientStop { position: 1.0; color: Util.alpha(snapWin.accentColor, 0.18) }
      }
    }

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
      id: snapCard
      anchors.fill: parent
      anchors.margins: 8
      radius: 16
      color: snapWin.surfaceColor
      border.width: 1
      border.color: snapWin.darkTheme
        ? Qt.rgba(1, 1, 1, snapWin.surfaceMode === "glass" ? 0.24 : 0.18)
        : Qt.rgba(0, 0, 0, 0.14)
      opacity: snapWin.cardOpacity
      scale: snapWin.cardScale
      transform: Translate { y: snapWin.cardSlideY }

      // Real Optical Snell's Law Liquid Glass Surface with Tahoe Corner-Light
      LiquidGlassSurface {
        anchors.fill: parent
        visible: snapWin.surfaceMode === "glass"
        backdropSource: snapWallpaper.textureSource
        backdropSize: Qt.size(snapWallpaper.screenWidth, snapWallpaper.screenHeight)
        backdropOffset: Qt.point(snapWin.anchor.rect.x + 8, snapWin.anchor.rect.y + 8)
        cornerRadius: parent.radius
        tintColor: snapWin.bgBase
        accentColor: snapWin.accentColor
        tintAlpha: snapWin.resolvedTaskbarRoot
          ? Math.min(0.66, Math.max(0.32, snapWin.resolvedTaskbarRoot.glassOpacity + 0.14))
          : 0.40
        refraction: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassRefraction : 0.65
        dispersion: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassDispersion : 0.48
        blurPx: snapWin.resolvedTaskbarRoot ? Math.max(4.5, snapWin.resolvedTaskbarRoot.glassBlur + 1.5) : 6.0
        glowWeight: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassGlow : 0.32
        noiseAmount: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassNoise : 0.025
        squirclePower: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassPower : 3.2
        cornerLight: snapWin.resolvedTaskbarRoot ? snapWin.resolvedTaskbarRoot.glassCornerLight : 0.65
      }

      // Non-glass fallback gradient sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: snapWin.surfaceMode !== "opaque" && snapWin.surfaceMode !== "glass"
        gradient: Gradient {
          GradientStop { position: 0.0; color: snapWin.darkTheme ? Util.alpha(Util.mix("#ffffff", snapWin.accentColor, 0.16), 0.14) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.06) }
        }
      }

      // Subtle Tahoe outer separation inner hairline
      Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(0, parent.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.38)
      }

      // Specular top rim highlight
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        height: 1
        color: snapWin.darkTheme ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.68)
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 9

        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "SNAP LAYOUTS"
            color: Util.alpha(snapWin.fgColor, 0.56)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
            font.letterSpacing: 1.0
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: snapWin.hoveredTip !== "" ? snapWin.hoveredTip : "Click a zone"
            color: snapWin.hoveredTip !== "" ? snapWin.accentColor : Util.alpha(snapWin.fgColor, 0.46)
            font.family: Style.font.family
            font.pixelSize: 9
            font.weight: snapWin.hoveredTip !== "" ? Font.DemiBold : Font.Normal
          }
        }

        // Uniform 3x2 Grid of Snap Layout Blueprints (equal column widths)
        GridLayout {
          Layout.fillWidth: true
          Layout.fillHeight: true
          columns: 3
          rowSpacing: 8
          columnSpacing: 8

          // 1. 50 / 50 Split
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            RowLayout {
              anchors.fill: parent
              spacing: 3
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "left50"; tip: "Left Half (50%)" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "right50"; tip: "Right Half (50%)" }
            }
          }

          // 2. 65 / 35 Focus Split
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            RowLayout {
              anchors.fill: parent
              spacing: 3
              SnapZone { Layout.fillWidth: true; Layout.preferredWidth: 65; Layout.fillHeight: true; zoneId: "left65"; tip: "Primary Left (65%)" }
              SnapZone { Layout.fillWidth: true; Layout.preferredWidth: 35; Layout.fillHeight: true; zoneId: "right35"; tip: "Side Right (35%)" }
            }
          }

          // 3. 3-Column Studio Split
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            RowLayout {
              anchors.fill: parent
              spacing: 3
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col1"; tip: "Left Third" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col2"; tip: "Center Third" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "col3"; tip: "Right Third" }
            }
          }

          // 4. Left Half + 2 Right Quarters
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            RowLayout {
              anchors.fill: parent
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
          }

          // 5. 4-Quadrant Grid
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            GridLayout {
              anchors.fill: parent
              columns: 2
              rowSpacing: 3
              columnSpacing: 3
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "tl"; tip: "Top-Left Quarter" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "tr"; tip: "Top-Right Quarter" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "bl"; tip: "Bottom-Left Quarter" }
              SnapZone { Layout.fillWidth: true; Layout.fillHeight: true; zoneId: "br"; tip: "Bottom-Right Quarter" }
            }
          }

          // 6. Full / Center Floating
          Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 92
            ColumnLayout {
              anchors.fill: parent
              spacing: 3
              SnapZone {
                Layout.fillWidth: true
                Layout.fillHeight: true
                zoneId: "max"
                tip: "Maximize Full Screen"
                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: "Full"
                  color: snapWin.fgColor
                  font.family: Style.font.family
                  font.pixelSize: 9
                  font.weight: Font.Medium
                }
              }
              SnapZone {
                Layout.fillWidth: true
                Layout.fillHeight: true
                zoneId: "center"
                tip: "Centered Window"
                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: "Center"
                  color: snapWin.fgColor
                  font.family: Style.font.family
                  font.pixelSize: 9
                  font.weight: Font.Medium
                }
              }
            }
          }
        }
      }
    }
  }
}
