import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

// Apple macOS Tahoe Liquid Glass Context Menu Popup.
// Supports: header, separator, segmented (tactile pill selector), radio, toggle, action.
// Renders real optical Snell's Law wallpaper refraction in glass mode and never overflows viewport height.
PopupWindow {
  id: menuWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property real anchorX: 0
  property real anchorY: 0
  property bool anchorAbove: true
  property var items: []
  property bool open: false
  property int menuWidth: 268
  property string surfaceMode: "glass"

  property real anchoredX: 0
  property real anchoredY: 0

  signal dismissed()

  function present(xPos, yPos, widthPx, itemList, above) {
    anchorX = xPos
    anchorY = yPos
    menuWidth = widthPx || 268
    anchorAbove = above !== false
    items = itemList || []
    open = true
    Qt.callLater(function() { menuWin.anchor.updateAnchor() })
  }

  function close() {
    if (!open) return
    open = false
    dismissed()
  }

  readonly property int screenW: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.width
    : (anchorWindow ? anchorWindow.width : 1280)
  readonly property int screenH: (anchorWindow && anchorWindow.screen)
    ? anchorWindow.screen.height
    : 720
  readonly property int maxAllowedHeight: Math.max(200, Math.round(screenH - 96))
  readonly property int desiredCardHeight: Math.min(maxAllowedHeight, Math.ceil(menuColumn.implicitHeight) + 16)

  readonly property real backdropScreenX: anchoredX + 8
  readonly property real backdropScreenY: (anchorAbove
    ? (screenH - (anchorWindow ? anchorWindow.height : 0))
    : 0) + anchoredY + 8

  visible: open || cardOpacity > 0.01
  color: "transparent"
  implicitWidth: menuWidth + 16
  implicitHeight: desiredCardHeight + 16

  anchor {
    window: menuWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!menuWin.anchorWindow) return
      var w = menuWin.implicitWidth
      var h = menuWin.implicitHeight
      var sw = menuWin.anchorWindow.width
      var sh = menuWin.screenH
      var x = Math.round(menuWin.anchorX - w / 2)
      x = Math.max(8, Math.min(sw - w - 8, x))
      var y = menuWin.anchorAbove ? Math.round(menuWin.anchorY - h) : Math.round(menuWin.anchorY)
      if (!menuWin.anchorAbove && y + h > sh - 12) {
        y = Math.max(8, Math.round(menuWin.anchorY - h))
      }
      menuWin.anchor.rect.x = x
      menuWin.anchor.rect.y = y
      menuWin.anchoredX = x
      menuWin.anchoredY = y
    }
  }

  HyprlandFocusGrab {
    active: menuWin.open
    windows: menuWin.anchorWindow ? [menuWin, menuWin.anchorWindow] : [menuWin]
    onCleared: menuWin.close()
  }

  property real cardOpacity: open ? 1.0 : 0.0
  property real cardScale: open ? 1.0 : 0.96
  property real cardSlideY: open ? 0 : (anchorAbove ? 8 : -8)

  Behavior on cardOpacity {
    NumberAnimation { duration: Style.duration(menuWin.open ? 170 : 115); easing.type: Easing.OutCubic }
  }
  Behavior on cardScale {
    NumberAnimation { duration: Style.duration(menuWin.open ? 185 : 115); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }
  Behavior on cardSlideY {
    NumberAnimation { duration: Style.duration(menuWin.open ? 185 : 115); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
  }

  readonly property color bgBase: Commons.Color.popups.background
  readonly property color fgColor: Commons.Color.popups.text
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property color surfaceColor: (surfaceMode === "glass" && menuBackdrop.ready)
    ? "transparent"
    : Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : (surfaceMode === "glass" ? 0.80 : 0.88))
  readonly property color rimColor: darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.55)
  readonly property color highlightColor: darkTheme ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.72)

  // Screen-sized mipmapped wallpaper texture for real Snell's Law refraction
  WallpaperBackdrop {
    id: menuBackdrop
    wallpaperUrl: (menuWin.surfaceMode === "glass" && menuWin.taskbarRoot) ? menuWin.taskbarRoot.wallpaperUrl : ""
    screenWidth: menuWin.screenW
    screenHeight: menuWin.screenH
  }

  Item {
    anchors.fill: parent
    focus: menuWin.open
    Keys.onEscapePressed: menuWin.close()

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: menuWin.menuWidth
      height: menuWin.desiredCardHeight
      radius: 14
      color: menuWin.surfaceColor
      border.width: 1
      border.color: menuWin.rimColor
      opacity: menuWin.cardOpacity
      scale: menuWin.cardScale
      transform: Translate { y: menuWin.cardSlideY }

      // Subtle 1px outer separation hairline for crisp definition over bright wallpapers
      Rectangle {
        anchors.fill: parent
        anchors.margins: -1
        z: -1
        radius: parent.radius + 1
        color: "transparent"
        border.width: 1
        border.color: menuWin.darkTheme ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.12)
      }

      // Real optical Snell's Law Liquid Glass surface
      LiquidGlassSurface {
        anchors.fill: parent
        visible: menuWin.surfaceMode === "glass"
        backdropSource: menuBackdrop.textureSource
        backdropSize: Qt.size(menuBackdrop.width, menuBackdrop.height)
        backdropOffset: Qt.point(menuWin.backdropScreenX, menuWin.backdropScreenY)
        cornerRadius: parent.radius
        tintColor: menuWin.bgBase
        accentColor: menuWin.accentColor
        tintAlpha: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassOpacity : 0.26
        refraction: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassRefraction : 0.55
        glowWeight: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassGlow : 0.28
        noiseAmount: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassNoise : 0.028
        squirclePower: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassPower : 3.2
        cornerLight: menuWin.taskbarRoot ? menuWin.taskbarRoot.glassCornerLight : 0.65
      }

      // Non-glass translucent sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: menuWin.surfaceMode !== "opaque" && menuWin.surfaceMode !== "glass"
        gradient: Gradient {
          GradientStop { position: 0.0; color: menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.08) }
        }
      }

      // Luminous top specular rim
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        height: 1
        color: menuWin.highlightColor
      }

      Flickable {
        id: menuScroll
        anchors.fill: parent
        anchors.margins: 8
        clip: true
        contentWidth: width
        contentHeight: menuColumn.implicitHeight
        boundsBehavior: Flickable.StopAtBounds

        Column {
          id: menuColumn
          width: menuScroll.width
          spacing: 2

          Repeater {
            model: menuWin.items

            delegate: Item {
              id: rowItem
              required property var modelData
              required property int index

              readonly property string kind: String(modelData.kind || "action")
              readonly property bool isDanger: modelData.danger === true
              width: menuColumn.width
              height: kind === "separator" ? 9
                : (kind === "header" ? 20
                : (kind === "segmented" ? 34 : 30))

              // Separator
              Rectangle {
                visible: rowItem.kind === "separator"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                height: 1
                color: Util.alpha(menuWin.fgColor, 0.11)
              }

              // Header
              Text {
                visible: rowItem.kind === "header"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 9
                textFormat: Text.PlainText
                text: String(rowItem.modelData.label || "")
                color: Util.alpha(menuWin.fgColor, 0.50)
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                font.bold: true
                font.letterSpacing: 0.85
              }

              // Refined Apple Segmented Control Row
              Rectangle {
                visible: rowItem.kind === "segmented"
                anchors.fill: parent
                anchors.topMargin: 2
                anchors.bottomMargin: 2
                radius: 10
                color: menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
                border.width: 1
                border.color: menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.08)

                RowLayout {
                  anchors.fill: parent
                  anchors.margins: 3
                  spacing: 3

                  Repeater {
                    model: rowItem.modelData.options || []
                    delegate: Rectangle {
                      required property var modelData
                      readonly property bool selected: modelData.selected === true
                      Layout.fillWidth: true
                      Layout.fillHeight: true
                      radius: 8
                      color: selected
                        ? (menuWin.darkTheme ? Util.alpha(menuWin.accentColor, 0.30) : Qt.rgba(1, 1, 1, 0.80))
                        : (segMouse.containsMouse ? Util.alpha(menuWin.fgColor, 0.09) : "transparent")
                      border.width: selected ? 1 : 0
                      border.color: selected
                        ? (menuWin.darkTheme ? Util.alpha(menuWin.accentColor, 0.58) : Qt.rgba(0, 0, 0, 0.10))
                        : "transparent"
                      Behavior on color { ColorAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: String(modelData.label || "")
                        color: selected ? menuWin.fgColor : Util.alpha(menuWin.fgColor, 0.74)
                        font.family: Style.font.family
                        font.pixelSize: Math.max(10, Style.font.caption)
                        font.weight: selected ? Font.DemiBold : Font.Normal
                      }

                      MouseArea {
                        id: segMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                          if (typeof modelData.onTriggered === "function") modelData.onTriggered()
                        }
                      }
                    }
                  }
                }
              }

              // Standard Action / Radio / Toggle Row with authentic macOS hover selection pill
              Rectangle {
                id: rowBg
                visible: rowItem.kind !== "separator" && rowItem.kind !== "header" && rowItem.kind !== "segmented"
                anchors.fill: parent
                radius: 8
                color: rowItem.isDanger
                  ? (rowMouse.pressed
                    ? Util.alpha(Commons.Color.urgent, 0.34)
                    : (rowMouse.containsMouse ? Util.alpha(Commons.Color.urgent, 0.24) : "transparent"))
                  : (rowMouse.pressed
                    ? Util.alpha(menuWin.accentColor, 0.38)
                    : (rowMouse.containsMouse
                      ? Util.alpha(menuWin.accentColor, 0.28)
                      : (rowItem.modelData.checked === true && rowItem.kind === "radio"
                        ? Util.alpha(menuWin.accentColor, 0.12)
                        : "transparent")))
                Behavior on color { ColorAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic } }

                Rectangle {
                  visible: rowItem.kind === "radio" && rowItem.modelData.checked === true
                  anchors.left: parent.left
                  anchors.leftMargin: 3
                  anchors.verticalCenter: parent.verticalCenter
                  width: 3
                  height: 14
                  radius: 1.5
                  color: menuWin.accentColor
                }

                RowLayout {
                  anchors.fill: parent
                  anchors.leftMargin: 10
                  anchors.rightMargin: 10
                  spacing: 9

                  Text {
                    visible: String(rowItem.modelData.icon || "") !== ""
                    Layout.preferredWidth: 16
                    horizontalAlignment: Text.AlignHCenter
                    textFormat: Text.PlainText
                    text: String(rowItem.modelData.icon || "")
                    color: rowItem.isDanger
                      ? Commons.Color.urgent
                      : (rowMouse.containsMouse
                        ? menuWin.fgColor
                        : (rowItem.modelData.checked === true ? menuWin.accentColor : Util.alpha(menuWin.fgColor, 0.84)))
                    font.family: Style.font.family
                    font.pixelSize: Math.max(13, Style.font.body)
                  }

                  Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: String(rowItem.modelData.label || "")
                    color: rowItem.isDanger
                      ? Commons.Color.urgent
                      : ((rowMouse.containsMouse || rowItem.modelData.checked === true)
                        ? menuWin.fgColor
                        : Util.alpha(menuWin.fgColor, 0.92))
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption + 1
                    font.weight: rowItem.modelData.checked === true ? Font.DemiBold : Font.Normal
                  }

                  // Radio check / Apple-style Toggle Switch (30x17)
                  Item {
                    visible: rowItem.kind === "radio" || rowItem.kind === "toggle"
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 17

                    Text {
                      visible: rowItem.kind === "radio" && rowItem.modelData.checked === true
                      anchors.verticalCenter: parent.verticalCenter
                      anchors.right: parent.right
                      anchors.rightMargin: 2
                      textFormat: Text.PlainText
                      text: "\u{F012C}"
                      color: rowMouse.containsMouse ? menuWin.fgColor : menuWin.accentColor
                      font.family: Style.font.family
                      font.pixelSize: 13
                    }

                    Rectangle {
                      visible: rowItem.kind === "toggle"
                      anchors.centerIn: parent
                      width: 30
                      height: 17
                      radius: 8.5
                      color: rowItem.modelData.checked === true
                        ? menuWin.accentColor
                        : (menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.20))
                      border.width: 1
                      border.color: rowItem.modelData.checked === true
                        ? Util.alpha(menuWin.accentColor, 0.65)
                        : (menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12))
                      Behavior on color { ColorAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }

                      Rectangle {
                        width: 13
                        height: 13
                        radius: 6.5
                        anchors.verticalCenter: parent.verticalCenter
                        x: rowItem.modelData.checked === true ? parent.width - width - 2 : 2
                        color: "#ffffff"
                        border.width: 0.5
                        border.color: Qt.rgba(0, 0, 0, 0.16)
                        Behavior on x { NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }
                      }
                    }
                  }
                }

                MouseArea {
                  id: rowMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    var fn = rowItem.modelData.onTriggered
                    var keepOpen = rowItem.modelData.keepOpen === true
                    if (typeof fn === "function") fn()
                    if (!keepOpen) menuWin.close()
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
