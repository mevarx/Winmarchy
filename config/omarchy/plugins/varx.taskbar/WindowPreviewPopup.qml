import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "TaskbarModel.js" as Model

// Windows 11 Live Taskbar Hover Preview Strip (Apple Liquid Glass edition).
// Supports 1 window or 2+ side-by-side windows, live ScreencopyView capture,
// cached snapshot fallback for minimized windows, and direct per-window Close (×).
PopupWindow {
  id: previewWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property real anchorX: 640
  property real anchorY: 660
  property bool open: false
  property string surfaceMode: "glass"
  property string appKey: ""
  property int previewRev: 0

  readonly property bool hovered: popupHover.hovered

  // Reactively tracks live windows for the hovered app (auto-updates if user closes a card!)
  readonly property var currentItem: {
    if (!taskbarRoot || !appKey) return null
    var items = taskbarRoot.appItems || []
    for (var i = 0; i < items.length; i++) {
      if (items[i].key === appKey) return items[i]
    }
    return null
  }
  readonly property var windowList: (currentItem && currentItem.windows) ? currentItem.windows : []
  readonly property int winCount: windowList.length
  readonly property string appName: (taskbarRoot && currentItem) ? taskbarRoot.appNameFor(currentItem) : ""
  readonly property string appIcon: (taskbarRoot && currentItem) ? taskbarRoot.iconPathFor(currentItem) : ""

  onWinCountChanged: {
    if (open && winCount === 0) close()
    else if (open) Qt.callLater(function() { previewWin.anchor.updateAnchor() })
  }

  signal dismissed()

  function showFor(key, xPos, yPos) {
    if (!key) return
    appKey = key
    anchorX = xPos
    anchorY = yPos
    previewRev++
    open = true
    Qt.callLater(function() { previewWin.anchor.updateAnchor() })
  }

  function close() {
    if (!open) return
    open = false
    dismissed()
  }

  readonly property int cardW: 236
  readonly property int cardH: 164
  readonly property int cardGap: 8
  readonly property int maxVisibleCards: 4
  readonly property int shownCards: Math.max(1, Math.min(maxVisibleCards, winCount))
  readonly property int stripInnerW: shownCards * cardW + Math.max(0, shownCards - 1) * cardGap

  visible: (open && winCount > 0) || cardOpacity > 0.01
  color: "transparent"
  implicitWidth: stripInnerW + 32
  implicitHeight: cardH + 34

  anchor {
    window: previewWin.anchorWindow
    adjustment: PopupAdjustment.Slide
    edges: Edges.Top | Edges.Left
    gravity: Edges.Bottom | Edges.Right
    onAnchoring: {
      if (!previewWin.anchorWindow) return
      var w = previewWin.implicitWidth
      var h = previewWin.implicitHeight
      var screenW = previewWin.anchorWindow.width
      var x = Math.max(8, Math.min(screenW - w - 8, Math.round(previewWin.anchorX - w / 2)))
      var y = Math.round(previewWin.anchorY - h)
      previewWin.anchor.rect.x = x
      previewWin.anchor.rect.y = y
    }
  }

  property real cardOpacity: (open && winCount > 0) ? 1.0 : 0.0
  property real cardScale: (open && winCount > 0) ? 1.0 : 0.96
  property real cardSlideY: (open && winCount > 0) ? 0 : 8

  Behavior on cardOpacity { NumberAnimation { duration: Style.duration(previewWin.open ? 160 : 120); easing.type: Easing.OutCubic } }
  Behavior on cardScale { NumberAnimation { duration: Style.duration(previewWin.open ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on cardSlideY { NumberAnimation { duration: Style.duration(previewWin.open ? 180 : 120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

  readonly property color bgBase: Commons.Color.popups.background
  readonly property color fgColor: Commons.Color.popups.text
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property color surfaceColor: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : 0.90)

  Item {
    anchors.fill: parent
    HoverHandler { id: popupHover }

    Rectangle {
      id: trayFrame
      anchors.fill: parent
      anchors.margins: 8
      radius: 16
      color: previewWin.surfaceColor
      border.width: 1
      border.color: previewWin.darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
      opacity: previewWin.cardOpacity
      scale: previewWin.cardScale
      transform: Translate { y: previewWin.cardSlideY }

      // Apple Liquid Glass curved refraction sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: previewWin.surfaceMode !== "opaque"
        gradient: Gradient {
          GradientStop { position: 0.0; color: previewWin.darkTheme ? Util.alpha(Util.mix("#ffffff", previewWin.accentColor, 0.16), 0.14) : Qt.rgba(1, 1, 1, 0.36) }
          GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.07) }
        }
      }

      // Specular top rim
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        height: 1
        color: previewWin.darkTheme ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.65)
      }

      Flickable {
        id: stripFlick
        anchors.fill: parent
        anchors.margins: 8
        clip: true
        contentWidth: cardRow.implicitWidth
        contentHeight: height
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
          enabled: stripFlick.contentWidth > stripFlick.width
          onWheel: function(event) {
            var nextX = stripFlick.contentX - (event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x) * 0.6
            stripFlick.contentX = Math.max(0, Math.min(stripFlick.contentWidth - stripFlick.width, nextX))
          }
        }

        Row {
          id: cardRow
          anchors.verticalCenter: parent.verticalCenter
          spacing: previewWin.cardGap

          Repeater {
            model: previewWin.windowList

            delegate: Rectangle {
              id: winCard
              required property var modelData
              readonly property string normAddr: {
                var a = String(modelData.address || "").trim().toLowerCase()
                if (!a) return ""
                return a.indexOf("0x") === 0 ? a : ("0x" + a)
              }
              readonly property bool isMin: modelData.minimized === true
              readonly property bool isAct: modelData.activated === true

              width: previewWin.cardW
              height: previewWin.cardH
              radius: 11
              color: cardMouse.containsMouse
                ? Util.alpha(previewWin.fgColor, 0.11)
                : (isAct ? Util.alpha(previewWin.accentColor, 0.10) : Util.alpha(previewWin.fgColor, 0.04))
              border.width: 1
              border.color: cardMouse.containsMouse
                ? Util.alpha(previewWin.accentColor, 0.65)
                : (isAct ? Util.alpha(previewWin.accentColor, 0.36) : Util.alpha(previewWin.fgColor, 0.10))
              Behavior on color { ColorAnimation { duration: Style.duration(130) } }
              Behavior on border.color { ColorAnimation { duration: Style.duration(130) } }

              MouseArea {
                id: cardMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  if (previewWin.taskbarRoot) previewWin.taskbarRoot.focusWindow(winCard.modelData)
                  previewWin.close()
                }
              }

              ColumnLayout {
                anchors.fill: parent
                anchors.margins: 7
                spacing: 6

                // Card Title Header + Windows 11 Red Hover Close Button
                RowLayout {
                  Layout.fillWidth: true
                  Layout.preferredHeight: 20
                  spacing: 6

                  Item {
                    Layout.preferredWidth: 14
                    Layout.preferredHeight: 14
                    Image {
                      id: miniIcon
                      anchors.fill: parent
                      source: previewWin.appIcon
                      sourceSize.width: 28
                      sourceSize.height: 28
                      smooth: true
                      mipmap: true
                      visible: status === Image.Ready
                    }
                    Rectangle {
                      visible: miniIcon.status !== Image.Ready
                      anchors.fill: parent
                      radius: 4
                      color: Util.alpha(previewWin.accentColor, 0.30)
                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: Model.monogram(previewWin.appName, previewWin.appKey)
                        color: previewWin.fgColor
                        font.family: Style.font.family
                        font.pixelSize: 8
                        font.bold: true
                      }
                    }
                  }

                  Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: Model.plainText(winCard.modelData.title || previewWin.appName, 36)
                    color: previewWin.fgColor
                    font.family: Style.font.family
                    font.pixelSize: 10
                    font.weight: winCard.isAct ? Font.DemiBold : Font.Normal
                  }

                  // Subtle "Min" badge for minimized windows
                  Rectangle {
                    visible: winCard.isMin
                    Layout.preferredWidth: minLbl.implicitWidth + 8
                    Layout.preferredHeight: 15
                    radius: 4
                    color: Util.alpha(previewWin.fgColor, 0.12)
                    Text {
                      id: minLbl
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "Min"
                      color: Util.alpha(previewWin.fgColor, 0.72)
                      font.family: Style.font.family
                      font.pixelSize: 8
                    }
                  }

                  // Direct Windows 11 Close (×) button on preview card
                  Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 18
                    radius: 5
                    color: closeCardMouse.pressed
                      ? "#BE123C"
                      : (closeCardMouse.containsMouse ? "#E11D48" : "transparent")
                    opacity: (cardMouse.containsMouse || closeCardMouse.containsMouse) ? 1.0 : 0.55
                    Behavior on color { ColorAnimation { duration: Style.duration(110) } }
                    Behavior on opacity { NumberAnimation { duration: Style.duration(110) } }

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: "\u00D7"
                      color: closeCardMouse.containsMouse ? "#FFFFFF" : Util.alpha(previewWin.fgColor, 0.80)
                      font.family: Style.font.family
                      font.pixelSize: 12
                    }

                    MouseArea {
                      id: closeCardMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: function(mouse) {
                        mouse.accepted = true
                        if (winCard.modelData && winCard.modelData.toplevel) {
                          winCard.modelData.toplevel.close()
                        }
                      }
                    }
                  }
                }

                // 16:9 Window Thumbnail Stage (Live ScreencopyView + Cached Minimized Snapshot + Clean Fallback)
                Rectangle {
                  Layout.fillWidth: true
                  Layout.fillHeight: true
                  radius: 8
                  clip: true
                  color: previewWin.darkTheme ? Qt.rgba(0.06, 0.07, 0.09, 0.85) : Qt.rgba(0.88, 0.90, 0.94, 0.85)
                  border.width: 1
                  border.color: Util.alpha(previewWin.fgColor, 0.10)

                  // Layer 1: Branded fallback (shown only if neither live frame nor cached snapshot is ready)
                  Column {
                    anchors.centerIn: parent
                    spacing: 6
                    visible: !liveThumb.hasContent && snapThumb.status !== Image.Ready

                    Image {
                      anchors.horizontalCenter: parent.horizontalCenter
                      width: 34
                      height: 34
                      source: previewWin.appIcon
                      sourceSize.width: 64
                      sourceSize.height: 64
                      smooth: true
                      mipmap: true
                      visible: status === Image.Ready
                    }

                    Text {
                      anchors.horizontalCenter: parent.horizontalCenter
                      textFormat: Text.PlainText
                      text: winCard.isMin ? "Minimized Window" : previewWin.appName
                      color: Util.alpha(previewWin.fgColor, 0.58)
                      font.family: Style.font.family
                      font.pixelSize: 9
                    }
                  }

                  // Layer 2: Cached snapshot thumbnail captured right before minimizing
                  Image {
                    id: snapThumb
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    cache: false
                    asynchronous: true
                    // Re-evaluates when previewRev increments so re-minimized windows always refresh
                    source: (previewWin.open && winCard.normAddr !== "" && previewWin.previewRev >= 0)
                      ? ("file:///tmp/varx-previews/" + winCard.normAddr + ".jpg")
                      : ""
                    visible: status === Image.Ready && !liveThumb.hasContent
                  }

                  // Layer 3: Live GPU window frame via Quickshell ScreencopyView (hyprland_toplevel_export)
                  ScreencopyView {
                    id: liveThumb
                    anchors.fill: parent
                    captureSource: (previewWin.open && winCard.modelData && winCard.modelData.toplevel)
                      ? winCard.modelData.toplevel
                      : null
                    live: previewWin.open && !winCard.isMin
                    paintCursor: false
                    visible: hasContent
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
