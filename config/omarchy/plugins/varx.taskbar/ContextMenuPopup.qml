import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons

// Unified Apple Liquid Glass × Windows 11 Pro Context Menu Popup.
// Supports: header, separator, segmented (compact tactile pill selector), radio, toggle, action.
// Never overflows viewport height (auto-caps with Flickable) and updates anchor cleanly on reposition.
PopupWindow {
  id: menuWin

  property var anchorWindow: null
  property real anchorX: 0
  property real anchorY: 0
  property bool anchorAbove: true
  property var items: []
  property bool open: false
  property int menuWidth: 268
  property string surfaceMode: "glass"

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

  readonly property int maxAllowedHeight: {
    var sh = anchorWindow && anchorWindow.screen ? anchorWindow.screen.height : 720
    return Math.max(200, Math.round(sh - 96))
  }
  readonly property int desiredCardHeight: Math.min(maxAllowedHeight, Math.ceil(menuColumn.implicitHeight) + 18)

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
      var screenW = menuWin.anchorWindow.width
      var screenH = menuWin.anchorWindow.screen ? menuWin.anchorWindow.screen.height : 720
      var x = Math.round(menuWin.anchorX - w / 2)
      x = Math.max(8, Math.min(screenW - w - 8, x))
      var y = menuWin.anchorAbove ? Math.round(menuWin.anchorY - h) : Math.round(menuWin.anchorY)
      if (!menuWin.anchorAbove && y + h > screenH - 12) {
        y = Math.max(8, Math.round(menuWin.anchorY - h))
      }
      menuWin.anchor.rect.x = x
      menuWin.anchor.rect.y = y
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
  readonly property color surfaceColor: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : 0.88)
  readonly property color rimColor: darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
  readonly property color highlightColor: darkTheme ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, 0.65)

  Item {
    anchors.fill: parent
    focus: menuWin.open
    Keys.onEscapePressed: menuWin.close()

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: menuWin.menuWidth
      height: menuWin.desiredCardHeight
      radius: 15
      color: menuWin.surfaceColor
      border.width: 1
      border.color: menuWin.rimColor
      opacity: menuWin.cardOpacity
      scale: menuWin.cardScale
      transform: Translate { y: menuWin.cardSlideY }

      // Apple Liquid Glass curved sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: menuWin.surfaceMode !== "opaque"
        gradient: Gradient {
          GradientStop { position: 0.0; color: menuWin.darkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.35) }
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
        anchors.margins: 9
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
              width: menuColumn.width
              height: kind === "separator" ? 9
                : (kind === "header" ? 20
                : (kind === "segmented" ? 32 : 30))

              // Separator
              Rectangle {
                visible: rowItem.kind === "separator"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                height: 1
                color: Util.alpha(menuWin.fgColor, 0.10)
              }

              // Header
              Text {
                visible: rowItem.kind === "header"
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: 8
                textFormat: Text.PlainText
                text: String(rowItem.modelData.label || "")
                color: Util.alpha(menuWin.fgColor, 0.50)
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.caption - 1)
                font.bold: true
                font.letterSpacing: 0.9
              }

              // Segmented Liquid Glass Picker Row (e.g. Glass | Blur | Clear | Solid)
              Rectangle {
                visible: rowItem.kind === "segmented"
                anchors.fill: parent
                anchors.topMargin: 2
                anchors.bottomMargin: 2
                radius: 9
                color: Util.alpha(menuWin.fgColor, 0.06)
                border.width: 1
                border.color: Util.alpha(menuWin.fgColor, 0.10)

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
                      radius: 6
                      color: selected
                        ? Util.alpha(menuWin.accentColor, 0.28)
                        : (segMouse.containsMouse ? Util.alpha(menuWin.fgColor, 0.10) : "transparent")
                      border.width: selected ? 1 : 0
                      border.color: Util.alpha(menuWin.accentColor, 0.55)
                      Behavior on color { ColorAnimation { duration: Style.duration(130) } }

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: String(modelData.label || "")
                        color: selected ? menuWin.fgColor : Util.alpha(menuWin.fgColor, 0.76)
                        font.family: Style.font.family
                        font.pixelSize: Math.max(10, Style.font.caption)
                        font.bold: selected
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

              // Standard Action / Radio / Toggle Row
              Rectangle {
                id: rowBg
                visible: rowItem.kind !== "separator" && rowItem.kind !== "header" && rowItem.kind !== "segmented"
                anchors.fill: parent
                radius: 8
                color: rowMouse.pressed
                  ? Util.alpha(menuWin.accentColor, 0.24)
                  : (rowMouse.containsMouse
                    ? Util.alpha(menuWin.fgColor, 0.10)
                    : (rowItem.modelData.checked === true && rowItem.kind === "radio"
                      ? Util.alpha(menuWin.accentColor, 0.12)
                      : "transparent"))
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
                    color: rowItem.modelData.danger === true
                      ? Commons.Color.urgent
                      : (rowItem.modelData.checked === true ? menuWin.accentColor : Util.alpha(menuWin.fgColor, 0.85))
                    font.family: Style.font.family
                    font.pixelSize: Math.max(13, Style.font.body)
                  }

                  Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: String(rowItem.modelData.label || "")
                    color: rowItem.modelData.danger === true
                      ? Commons.Color.urgent
                      : (rowItem.modelData.checked === true ? menuWin.fgColor : Util.alpha(menuWin.fgColor, 0.92))
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption + 1
                    font.weight: rowItem.modelData.checked === true ? Font.DemiBold : Font.Normal
                  }

                  Item {
                    visible: rowItem.kind === "radio" || rowItem.kind === "toggle"
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 15

                    Text {
                      visible: rowItem.kind === "radio" && rowItem.modelData.checked === true
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "\u{F012C}"
                      color: menuWin.accentColor
                      font.family: Style.font.family
                      font.pixelSize: 13
                    }

                    Rectangle {
                      visible: rowItem.kind === "toggle"
                      anchors.centerIn: parent
                      width: 26
                      height: 14
                      radius: 7
                      color: rowItem.modelData.checked === true
                        ? menuWin.accentColor
                        : Util.alpha(menuWin.fgColor, 0.22)
                      Behavior on color { ColorAnimation { duration: Style.duration(140) } }

                      Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        anchors.verticalCenter: parent.verticalCenter
                        x: rowItem.modelData.checked === true ? parent.width - width - 2 : 2
                        color: rowItem.modelData.checked === true ? Commons.Color.background : menuWin.fgColor
                        Behavior on x { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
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
