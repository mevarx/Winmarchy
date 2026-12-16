import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "TaskbarModel.js" as Model

// Windows-style Desktop Layer (WlrLayer.Bottom):
// 1. Right-click empty wallpaper -> opens Top-Layer Windows Desktop Context Menu
// 2. Freely Draggable Apple Liquid Glass Desktop Widgets (Clock, System Monitor, Now Playing)
//    with persisted screen positions and clean drag-vs-click handling.
PanelWindow {
  id: desktopWin

  property var taskbarRoot: null
  property var metrics: null
  property var openDesktopMenuFn: null

  property date nowDate: new Date()

  readonly property string surfaceMode: taskbarRoot ? taskbarRoot.surfaceMode : "glass"
  readonly property bool widgetsShown: taskbarRoot ? taskbarRoot.showDesktopWidgets : true
  readonly property color bgBase: Commons.Color.background
  readonly property color fgColor: Commons.Color.foreground
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property int topSafeY: (taskbarRoot && taskbarRoot.showTopBar) ? 54 : 20

  // Keep Clear mode strictly under Hyprland's ignore_alpha (0.12) so Clear has ZERO blur!
  readonly property color glassCardFill: {
    if (surfaceMode === "clear") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.0)
    if (surfaceMode === "opaque") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.94)
    if (surfaceMode === "blurred") return Qt.rgba(bgBase.r, bgBase.g, bgBase.b, 0.56)
    return "transparent"
  }

  readonly property color cardBorder: surfaceMode === "clear"
    ? "transparent"
    : (darkTheme ? Qt.rgba(1, 1, 1, surfaceMode === "glass" ? 0.20 : 0.12) : Qt.rgba(0, 0, 0, 0.12))
  readonly property color topSpecular: darkTheme ? Qt.rgba(1, 1, 1, 0.26) : Qt.rgba(1, 1, 1, 0.65)

  readonly property var activePlayer: {
    var players = Mpris.players ? Mpris.players.values : []
    if (!players || players.length === 0) return null
    for (var i = 0; i < players.length; i++) {
      if (players[i] && players[i].isPlaying) return players[i]
    }
    return players[0] || null
  }

  // 1-second timer keeps desktop clock locked in step with the taskbar clock.
  Timer {
    interval: 1000
    repeat: true
    running: desktopWin.widgetsShown
    triggeredOnStart: true
    onTriggered: desktopWin.nowDate = new Date()
  }

  function greetingText(d) {
    var h = d.getHours()
    if (h < 12) return "Good Morning"
    if (h < 17) return "Good Afternoon"
    return "Good Evening"
  }

  function clampX(val, w) {
    return Math.max(12, Math.min(Math.max(12, desktopWin.width - w - 12), Math.round(val)))
  }

  function clampY(val, h) {
    return Math.max(12, Math.min(Math.max(12, desktopWin.height - h - 16), Math.round(val)))
  }

  visible: true
  color: "transparent"
  surfaceFormat.opaque: false
  WlrLayershell.namespace: "varx-desktop-widgets"
  WlrLayershell.layer: WlrLayer.Bottom
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  exclusiveZone: 0

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  WallpaperBackdrop {
    id: desktopWallpaper
    wallpaperUrl: (desktopWin.surfaceMode === "glass" && desktopWin.taskbarRoot) ? desktopWin.taskbarRoot.wallpaperUrl : ""
    screenWidth: desktopWin.width > 0 ? desktopWin.width : 1280
    screenHeight: desktopWin.height > 0 ? desktopWin.height : 720
  }

  // Wallpaper Right-Click Catcher (Top-Layer Windows Desktop Context Menu)
  // + Double-Left-Click anywhere on empty desktop -> minimize mini windows / Show Desktop toggle!
  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.RightButton | Qt.LeftButton
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton && typeof desktopWin.openDesktopMenuFn === "function") {
        desktopWin.openDesktopMenuFn(mouse.x, mouse.y)
      }
    }
    onDoubleClicked: function(mouse) {
      if (mouse.button === Qt.LeftButton && desktopWin.taskbarRoot) {
        desktopWin.taskbarRoot.toggleShowDesktop()
      }
    }
  }

  // ------------------------------------------------------------------ REUSABLE DRAGGABLE GLASS WIDGET WRAPPER
  component DraggableCard: Rectangle {
    id: dragCard

    property string xKey: ""
    property string yKey: ""
    property real savedX: -1
    property real savedY: -1
    property real defaultX: 0
    property real defaultY: 0
    property bool dragging: false
    property bool interactiveClick: false

    signal clickedCard()

    function syncPosition() {
      if (dragging) return
      var tx = savedX >= 0 ? savedX : defaultX
      var ty = savedY >= 0 ? savedY : defaultY
      x = desktopWin.clampX(tx, width)
      y = desktopWin.clampY(ty, height)
    }

    onSavedXChanged: syncPosition()
    onSavedYChanged: syncPosition()
    onDefaultXChanged: syncPosition()
    onDefaultYChanged: syncPosition()
    Component.onCompleted: syncPosition()

    radius: 20
    color: desktopWin.glassCardFill
    border.width: dragging ? 1 : (desktopWin.surfaceMode === "clear" ? 0 : 1)
    border.color: dragging
      ? Util.alpha(desktopWin.accentColor, 0.55)
      : (dragArea.containsMouse ? Util.alpha(desktopWin.fgColor, 0.24) : desktopWin.cardBorder)
    scale: dragging ? 1.025 : (dragArea.containsMouse && interactiveClick ? 1.01 : 1.0)
    z: dragging ? 10 : 1

    Behavior on color { ColorAnimation { duration: Style.duration(220) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(150) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

    // Real-time True Optical Liquid Glass Shader: refracts & magnifies the actual wallpaper
    // underneath this card live as you drag it across the desktop!
    LiquidGlassSurface {
      visible: desktopWin.surfaceMode === "glass"
      anchors.fill: parent
      backdropSource: desktopWallpaper.textureSource
      backdropSize: Qt.size(desktopWallpaper.screenWidth, desktopWallpaper.screenHeight)
      backdropOffset: Qt.point(dragCard.x, dragCard.y)
      cornerRadius: parent.radius
      tintColor: desktopWin.bgBase
      accentColor: desktopWin.accentColor
      tintAlpha: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassOpacity : 0.22
      refraction: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassRefraction : 0.65
      dispersion: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassDispersion : 0.48
      blurPx: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassBlur : 4.5
      glowWeight: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassGlow : 0.32
      noiseAmount: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassNoise : 0.025
      squirclePower: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassPower : 3.2
      cornerLight: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.glassCornerLight : 0.65
    }

    // Blurred mode: soft acrylic sheen
    Rectangle {
      visible: desktopWin.surfaceMode === "blurred"
      anchors.fill: parent
      radius: parent.radius
      gradient: Gradient {
        GradientStop { position: 0.0; color: desktopWin.darkTheme ? Util.alpha(Util.mix("#ffffff", desktopWin.accentColor, 0.16), 0.10) : Qt.rgba(1, 1, 1, 0.30) }
        GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.02) }
        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.05) }
      }
    }

    // Specular top rim
    Rectangle {
      visible: desktopWin.surfaceMode === "glass" || dragCard.dragging
      anchors.top: parent.top
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: 22
      anchors.rightMargin: 22
      height: 1
      color: desktopWin.topSpecular
    }

    // Subtle grab pill indicator on hover
    Rectangle {
      anchors.top: parent.top
      anchors.topMargin: 6
      anchors.horizontalCenter: parent.horizontalCenter
      width: 28
      height: 3
      radius: 1.5
      color: Util.alpha(desktopWin.fgColor, dragArea.containsMouse || dragCard.dragging ? 0.26 : 0.0)
      Behavior on color { ColorAnimation { duration: Style.duration(150) } }
    }

    MouseArea {
      id: dragArea
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: dragCard.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

      property real pressGlobalX: 0
      property real pressGlobalY: 0
      property real startCardX: 0
      property real startCardY: 0
      property bool moved: false

      onPressed: function(mouse) {
        if (mouse.button === Qt.RightButton) {
          if (typeof desktopWin.openDesktopMenuFn === "function") {
            var pt = mapToItem(desktopWin.contentItem, mouse.x, mouse.y)
            desktopWin.openDesktopMenuFn(pt.x, pt.y)
          }
          return
        }
        var g = mapToItem(desktopWin.contentItem, mouse.x, mouse.y)
        pressGlobalX = g.x
        pressGlobalY = g.y
        startCardX = dragCard.x
        startCardY = dragCard.y
        moved = false
      }

      onPositionChanged: function(mouse) {
        if (!(mouse.buttons & Qt.LeftButton)) return
        var g = mapToItem(desktopWin.contentItem, mouse.x, mouse.y)
        var dx = g.x - pressGlobalX
        var dy = g.y - pressGlobalY
        if (!moved && (Math.abs(dx) > 5 || Math.abs(dy) > 5)) {
          moved = true
          dragCard.dragging = true
        }
        if (moved) {
          dragCard.x = desktopWin.clampX(startCardX + dx, dragCard.width)
          dragCard.y = desktopWin.clampY(startCardY + dy, dragCard.height)
        }
      }

      onReleased: function(mouse) {
        if (mouse.button !== Qt.LeftButton) return
        if (moved) {
          dragCard.dragging = false
          if (desktopWin.taskbarRoot && dragCard.xKey && dragCard.yKey) {
            var patch = {}
            patch[dragCard.xKey] = Math.round(dragCard.x)
            patch[dragCard.yKey] = Math.round(dragCard.y)
            desktopWin.taskbarRoot.updateSetting(patch)
          }
        } else if (dragCard.interactiveClick) {
          dragCard.clickedCard()
        }
      }
    }
  }

  // ------------------------------------------------------------------ 1. DRAGGABLE CLOCK & GREETING WIDGET
  DraggableCard {
    id: clockCard
    visible: desktopWin.widgetsShown && (desktopWin.taskbarRoot ? desktopWin.taskbarRoot.showClockWidget : true)
    width: 254
    height: 120
    xKey: "clockWidgetX"
    yKey: "clockWidgetY"
    savedX: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.clockWidgetX : -1
    savedY: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.clockWidgetY : -1
    defaultX: desktopWin.width - width - 24
    defaultY: desktopWin.topSafeY

    Column {
      anchors.centerIn: parent
      spacing: 2

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: desktopWin.greetingText(desktopWin.nowDate).toUpperCase()
        color: desktopWin.accentColor
        font.family: Style.font.family
        font.pixelSize: 10
        font.bold: true
        font.letterSpacing: 1.4
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Qt.formatTime(desktopWin.nowDate, "HH:mm")
        color: desktopWin.fgColor
        font.family: Style.font.family
        font.pixelSize: 44
        font.bold: true
      }

      Text {
        anchors.horizontalCenter: parent.horizontalCenter
        textFormat: Text.PlainText
        text: Qt.formatDate(desktopWin.nowDate, "dddd, d MMMM")
        color: Util.alpha(desktopWin.fgColor, 0.78)
        font.family: Style.font.family
        font.pixelSize: 12
      }
    }
  }

  // ------------------------------------------------------------------ 2. DRAGGABLE SYSTEM MONITOR WIDGET
  DraggableCard {
    id: sysCard
    visible: desktopWin.widgetsShown && (desktopWin.taskbarRoot ? desktopWin.taskbarRoot.showMetricsWidget : true)
    width: 254
    height: 134
    xKey: "metricsWidgetX"
    yKey: "metricsWidgetY"
    savedX: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.metricsWidgetX : -1
    savedY: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.metricsWidgetY : -1
    defaultX: desktopWin.width - width - 24
    defaultY: desktopWin.topSafeY + 134
    interactiveClick: true
    onClickedCard: {
      if (desktopWin.taskbarRoot) desktopWin.taskbarRoot.run("omarchy-launch-or-focus-tui btop")
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.margins: 15
      spacing: 8

      RowLayout {
        Layout.fillWidth: true
        Text {
          textFormat: Text.PlainText
          text: "SYSTEM MONITOR"
          color: Util.alpha(desktopWin.fgColor, 0.56)
          font.family: Style.font.family
          font.pixelSize: 9
          font.bold: true
          font.letterSpacing: 1.1
        }
        Item { Layout.fillWidth: true }
        Text {
          textFormat: Text.PlainText
          text: (desktopWin.metrics && desktopWin.metrics.tempCelsius > 0) ? (desktopWin.metrics.tempCelsius + "°C") : ""
          color: "#FBBF24"
          font.family: Style.font.family
          font.pixelSize: 10
          font.bold: true
        }
      }

      // CPU Hairline
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "CPU"
            color: Util.alpha(desktopWin.fgColor, 0.80)
            font.family: Style.font.family
            font.pixelSize: 11
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: (desktopWin.metrics ? desktopWin.metrics.cpuPercent : 0) + "%"
            color: desktopWin.accentColor
            font.family: Style.font.family
            font.pixelSize: 11
            font.bold: true
          }
        }
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 3
          radius: 1.5
          color: Util.alpha(desktopWin.fgColor, 0.14)
          Rectangle {
            height: parent.height
            radius: 1.5
            width: Math.max(3, parent.width * ((desktopWin.metrics ? desktopWin.metrics.cpuPercent : 0) / 100.0))
            color: desktopWin.accentColor
            Behavior on width { NumberAnimation { duration: Style.duration(280); easing.type: Easing.OutCubic } }
          }
        }
      }

      // RAM Hairline
      ColumnLayout {
        Layout.fillWidth: true
        spacing: 4
        RowLayout {
          Layout.fillWidth: true
          Text {
            textFormat: Text.PlainText
            text: "RAM"
            color: Util.alpha(desktopWin.fgColor, 0.80)
            font.family: Style.font.family
            font.pixelSize: 11
          }
          Item { Layout.fillWidth: true }
          Text {
            textFormat: Text.PlainText
            text: desktopWin.metrics ? (desktopWin.metrics.ramUsedText + " (" + desktopWin.metrics.ramPercent + "%)") : "0%"
            color: "#34D399"
            font.family: Style.font.family
            font.pixelSize: 11
            font.bold: true
          }
        }
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 3
          radius: 1.5
          color: Util.alpha(desktopWin.fgColor, 0.14)
          Rectangle {
            height: parent.height
            radius: 1.5
            width: Math.max(3, parent.width * ((desktopWin.metrics ? desktopWin.metrics.ramPercent : 0) / 100.0))
            color: "#34D399"
            Behavior on width { NumberAnimation { duration: Style.duration(280); easing.type: Easing.OutCubic } }
          }
        }
      }

      RowLayout {
        Layout.fillWidth: true
        Text {
          textFormat: Text.PlainText
          text: "NET  ↓" + (desktopWin.metrics ? desktopWin.metrics.rxText : "0K") + "   ↑" + (desktopWin.metrics ? desktopWin.metrics.txText : "0K")
          color: Util.alpha(desktopWin.fgColor, 0.70)
          font.family: Style.font.family
          font.pixelSize: 10
        }
        Item { Layout.fillWidth: true }
        Text {
          textFormat: Text.PlainText
          text: "btop →"
          color: Util.alpha(desktopWin.fgColor, 0.45)
          font.family: Style.font.family
          font.pixelSize: 9
        }
      }
    }
  }

  // ------------------------------------------------------------------ 3. DRAGGABLE NOW-PLAYING ALBUM-ART GLASS WIDGET
  DraggableCard {
    id: mediaCard
    visible: desktopWin.widgetsShown && (desktopWin.taskbarRoot ? desktopWin.taskbarRoot.showMediaWidget : true) && desktopWin.activePlayer !== null
    width: 254
    height: 92
    xKey: "mediaWidgetX"
    yKey: "mediaWidgetY"
    savedX: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.mediaWidgetX : -1
    savedY: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.mediaWidgetY : -1
    defaultX: desktopWin.width - width - 24
    defaultY: desktopWin.topSafeY + 282

    RowLayout {
      anchors.fill: parent
      anchors.margins: 12
      spacing: 12

      // Album cover squircle (with vinyl glyph fallback)
      Rectangle {
        Layout.preferredWidth: 64
        Layout.preferredHeight: 64
        radius: 12
        color: Util.alpha(desktopWin.accentColor, 0.18)
        clip: true

        Image {
          id: artImg
          anchors.fill: parent
          fillMode: Image.PreserveAspectCrop
          source: desktopWin.activePlayer ? String(desktopWin.activePlayer.trackArtUrl || "") : ""
          visible: status === Image.Ready
          smooth: true
        }

        Text {
          visible: artImg.status !== Image.Ready
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: "\u{F0387}"
          color: desktopWin.accentColor
          font.family: Style.font.family
          font.pixelSize: 26
        }
      }

      ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 2

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: desktopWin.activePlayer ? Model.plainText(desktopWin.activePlayer.trackTitle || "Now Playing", 28) : ""
          color: desktopWin.fgColor
          font.family: Style.font.family
          font.pixelSize: 12
          font.bold: true
        }

        Text {
          Layout.fillWidth: true
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: desktopWin.activePlayer ? Model.plainText(desktopWin.activePlayer.trackArtist || "Media Player", 28) : ""
          color: Util.alpha(desktopWin.fgColor, 0.65)
          font.family: Style.font.family
          font.pixelSize: 10
        }

        Item { Layout.fillHeight: true }

        // Transport controls (Prev / Play-Pause / Next)
        Row {
          spacing: 8

          Rectangle {
            width: 24
            height: 22
            radius: 7
            color: prevM.containsMouse ? Util.alpha(desktopWin.fgColor, 0.14) : "transparent"
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "\u{F04AE}"
              color: Util.alpha(desktopWin.fgColor, 0.82)
              font.family: Style.font.family
              font.pixelSize: 13
            }
            MouseArea {
              id: prevM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (desktopWin.activePlayer) desktopWin.activePlayer.previous()
            }
          }

          Rectangle {
            width: 28
            height: 22
            radius: 7
            color: playM.containsMouse ? Util.alpha(desktopWin.accentColor, 0.30) : Util.alpha(desktopWin.accentColor, 0.18)
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: (desktopWin.activePlayer && desktopWin.activePlayer.isPlaying) ? "\u{F03E4}" : "\u{F040A}"
              color: desktopWin.accentColor
              font.family: Style.font.family
              font.pixelSize: 13
            }
            MouseArea {
              id: playM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (desktopWin.activePlayer) desktopWin.activePlayer.togglePlaying()
            }
          }

          Rectangle {
            width: 24
            height: 22
            radius: 7
            color: nextM.containsMouse ? Util.alpha(desktopWin.fgColor, 0.14) : "transparent"
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: "\u{F04AD}"
              color: Util.alpha(desktopWin.fgColor, 0.82)
              font.family: Style.font.family
              font.pixelSize: 13
            }
            MouseArea {
              id: nextM
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (desktopWin.activePlayer) desktopWin.activePlayer.next()
            }
          }
        }
      }
    }
  }

  // ------------------------------------------------------------------ 4. DRAGGABLE MINIMAL MONTHLY CALENDAR WIDGET
  DraggableCard {
    id: calCard
    visible: desktopWin.widgetsShown && (desktopWin.taskbarRoot ? desktopWin.taskbarRoot.showCalendarWidget : true)
    width: 254
    height: 204
    xKey: "calWidgetX"
    yKey: "calWidgetY"
    savedX: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.calWidgetX : -1
    savedY: desktopWin.taskbarRoot ? desktopWin.taskbarRoot.calWidgetY : -1
    defaultX: 24
    defaultY: desktopWin.topSafeY

    property int monthOffset: 0

    readonly property date displayDate: {
      var d = desktopWin.nowDate
      return new Date(d.getFullYear(), d.getMonth() + monthOffset, 1)
    }

    readonly property var calendarCells: {
      var y = displayDate.getFullYear()
      var m = displayDate.getMonth()
      var today = desktopWin.nowDate
      var ty = today.getFullYear()
      var tm = today.getMonth()
      var td = today.getDate()

      // Monday-first offset (Mon=0 .. Sun=6)
      var firstDow = (new Date(y, m, 1).getDay() + 6) % 7
      var daysInMonth = new Date(y, m + 1, 0).getDate()
      var daysInPrev = new Date(y, m, 0).getDate()

      var out = []
      for (var i = 0; i < 42; i++) {
        var dayNum = i - firstDow + 1
        var inMonth = true
        var cellY = y
        var cellM = m
        if (dayNum <= 0) {
          dayNum = daysInPrev + dayNum
          inMonth = false
          cellM = m - 1
        } else if (dayNum > daysInMonth) {
          dayNum = dayNum - daysInMonth
          inMonth = false
          cellM = m + 1
        }
        var isToday = inMonth && cellY === ty && cellM === tm && dayNum === td
        out.push({ day: dayNum, inMonth: inMonth, isToday: isToday })
      }
      return out
    }

    ColumnLayout {
      anchors.fill: parent
      anchors.leftMargin: 14
      anchors.rightMargin: 14
      anchors.topMargin: 14
      anchors.bottomMargin: 12
      spacing: 6

      // Month Header + Prev / Next navigation
      RowLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
          textFormat: Text.PlainText
          text: Qt.formatDate(calCard.displayDate, "MMMM yyyy").toUpperCase()
          color: calCard.monthOffset === 0 ? desktopWin.accentColor : desktopWin.fgColor
          font.family: Style.font.family
          font.pixelSize: 10
          font.bold: true
          font.letterSpacing: 1.0

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: calCard.monthOffset = 0
          }
        }

        Item { Layout.fillWidth: true }

        Rectangle {
          width: 20
          height: 20
          radius: 6
          color: calPrevM.containsMouse ? Util.alpha(desktopWin.fgColor, 0.14) : "transparent"
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "\u2039"
            color: Util.alpha(desktopWin.fgColor, 0.80)
            font.family: Style.font.family
            font.pixelSize: 14
          }
          MouseArea {
            id: calPrevM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: calCard.monthOffset--
          }
        }

        Rectangle {
          width: 20
          height: 20
          radius: 6
          color: calNextM.containsMouse ? Util.alpha(desktopWin.fgColor, 0.14) : "transparent"
          Text {
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "\u203A"
            color: Util.alpha(desktopWin.fgColor, 0.80)
            font.family: Style.font.family
            font.pixelSize: 14
          }
          MouseArea {
            id: calNextM
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: calCard.monthOffset++
          }
        }
      }

      // Weekday labels
      GridLayout {
        Layout.fillWidth: true
        columns: 7
        columnSpacing: 0
        Repeater {
          model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
          delegate: Text {
            required property string modelData
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: modelData
            color: Util.alpha(desktopWin.fgColor, 0.44)
            font.family: Style.font.family
            font.pixelSize: 9
            font.bold: true
          }
        }
      }

      // 6x7 Day Cells
      GridLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        columns: 7
        rowSpacing: 1
        columnSpacing: 0

        Repeater {
          model: calCard.calendarCells
          delegate: Item {
            required property var modelData
            Layout.fillWidth: true
            Layout.fillHeight: true

            Rectangle {
              anchors.centerIn: parent
              width: 22
              height: 22
              radius: 11
              color: modelData.isToday ? desktopWin.accentColor : "transparent"

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: String(modelData.day)
                color: modelData.isToday
                  ? Commons.Color.background
                  : (modelData.inMonth ? Util.alpha(desktopWin.fgColor, 0.88) : Util.alpha(desktopWin.fgColor, 0.24))
                font.family: Style.font.family
                font.pixelSize: 10
                font.bold: modelData.isToday
              }
            }
          }
        }
      }
    }
  }
}
