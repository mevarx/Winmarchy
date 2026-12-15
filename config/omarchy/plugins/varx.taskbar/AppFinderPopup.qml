import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import "TaskbarModel.js" as Model

// Premium Apple Liquid Glass × Windows 11 Spotlight App Finder.
// Built on PanelWindow + WlrKeyboardFocus.Exclusive->OnDemand prime (matching Omarchy's
// KeyboardPanel) so typing into the search input works immediately on every Wayland open!
PanelWindow {
  id: finderWin

  property var anchorWindow: null
  property var taskbarRoot: null
  property bool open: false
  property string surfaceMode: "glass"
  property string searchQuery: ""
  property string activeCategory: "all"
  property int selectedIndex: 0
  property string statusToast: ""
  property bool focusPrimed: false

  signal dismissed()

  function beginFocusPrime() {
    focusPrimed = false
    if (open) {
      focusPrimeTimer.restart()
      Qt.callLater(function() { searchInput.forceActiveFocus() })
    } else {
      focusPrimeTimer.stop()
    }
  }

  Timer {
    id: focusPrimeTimer
    interval: 60
    repeat: false
    onTriggered: {
      finderWin.focusPrimed = true
      if (finderWin.open) searchInput.forceActiveFocus()
    }
  }

  function showFinder() {
    searchQuery = ""
    searchInput.text = ""
    activeCategory = "all"
    selectedIndex = 0
    statusToast = ""
    open = true
    beginFocusPrime()
  }

  function closeFinder() {
    if (!open) return
    open = false
    focusPrimeTimer.stop()
    focusPrimed = false
    dismissed()
  }

  function showPinToast(msg) {
    statusToast = msg
    toastClearTimer.restart()
  }

  Timer {
    id: toastClearTimer
    interval: 1600
    onTriggered: finderWin.statusToast = ""
  }

  screen: anchorWindow ? anchorWindow.screen : null
  readonly property int screenH: screen ? screen.height : 720
  readonly property int popupH: Math.min(520, Math.max(340, Math.round(screenH - 120)))
  readonly property int barReserve: taskbarRoot ? taskbarRoot.barSize : 56

  visible: open || cardOpacity > 0.01
  color: "transparent"
  surfaceFormat.opaque: false
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.namespace: "varx-app-finder"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: open
    ? (focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
    : WlrKeyboardFocus.None

  onBackingWindowVisibleChanged: if (open) beginFocusPrime()

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  property real cardOpacity: open ? 1.0 : 0.0
  property real cardScale: open ? 1.0 : 0.96
  property real cardSlideY: open ? 0 : 14

  Behavior on cardOpacity { NumberAnimation { duration: Style.duration(finderWin.open ? 190 : 130); easing.type: Easing.OutCubic } }
  Behavior on cardScale { NumberAnimation { duration: Style.duration(finderWin.open ? 210 : 130); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on cardSlideY { NumberAnimation { duration: Style.duration(finderWin.open ? 210 : 130); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

  readonly property color bgBase: Commons.Color.popups.background
  readonly property color fgColor: Commons.Color.popups.text
  readonly property color accentColor: Commons.Color.accent
  readonly property bool darkTheme: Util.luminance(bgBase) < 0.45
  readonly property color surfaceColor: Qt.rgba(bgBase.r, bgBase.g, bgBase.b, surfaceMode === "opaque" ? 0.98 : 0.90)

  readonly property var categories: [
    { key: "all", label: "All Apps" },
    { key: "pinned", label: "Pinned" },
    { key: "internet", label: "Internet" },
    { key: "dev", label: "Dev" },
    { key: "media", label: "Media" },
    { key: "system", label: "System" },
    { key: "tools", label: "Tools" }
  ]

  // Cached app + icon catalog (rebuilds only when installed desktop entries change, never per keystroke!)
  readonly property var cachedApps: {
    var raw = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < raw.length; i++) {
      var e = raw[i]
      if (!e || e.noDisplay) continue
      var id = String(e.id || "")
      var name = Model.plainText(e.name || id, 40)
      if (!name) continue

      var iconPath = ""
      var cands = Model.iconCandidates(e.icon, id)
      for (var c = 0; c < cands.length; c++) {
        var p = Quickshell.iconPath(cands[c], true)
        if (p && p.length > 0) { iconPath = p; break }
      }

      out.push({
        id: id,
        name: name,
        hay: (name + " " + id + " " + String(e.genericName || "") + " " + String(e.comment || "")).toLowerCase(),
        categories: e.categories || [],
        iconPath: iconPath
      })
    }
    out.sort(function(a, b) { return a.name.toLowerCase().localeCompare(b.name.toLowerCase()) })
    return out
  }

  readonly property var filteredApps: {
    var pins = taskbarRoot ? taskbarRoot.pinnedIds : []
    var q = String(searchQuery || "").trim().toLowerCase()
    var cat = activeCategory
    var list = cachedApps
    var out = []

    for (var i = 0; i < list.length; i++) {
      var a = list[i]
      var isPinned = pins.indexOf(a.id) >= 0
      if (cat === "pinned" && !isPinned) continue
      if (cat !== "pinned" && !Model.matchesCategory(a.categories, cat)) continue
      if (q.length > 0 && a.hay.indexOf(q) < 0) continue
      out.push({
        id: a.id,
        name: a.name,
        iconPath: a.iconPath,
        pinned: isPinned
      })
    }

    if (cat === "all" && q === "") {
      out.sort(function(a, b) {
        if (a.pinned !== b.pinned) return a.pinned ? -1 : 1
        return a.name.toLowerCase().localeCompare(b.name.toLowerCase())
      })
    }
    return out
  }

  onFilteredAppsChanged: {
    if (selectedIndex >= filteredApps.length) selectedIndex = Math.max(0, filteredApps.length - 1)
  }

  onSelectedIndexChanged: {
    if (selectedIndex >= 0 && selectedIndex < appGrid.count) {
      appGrid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }
  }

  function launchSelected() {
    if (filteredApps.length === 0) return
    var idx = Math.max(0, Math.min(filteredApps.length - 1, selectedIndex))
    var app = filteredApps[idx]
    closeFinder()
    if (taskbarRoot) taskbarRoot.launchApp(app.id)
  }

  Item {
    anchors.fill: parent
    Keys.onEscapePressed: finderWin.closeFinder()

    // Outside-click dismissal
    MouseArea {
      anchors.fill: parent
      enabled: finderWin.open
      onClicked: finderWin.closeFinder()
    }

    Rectangle {
      id: card
      width: Math.min(652, Math.max(360, finderWin.width - 28))
      height: finderWin.popupH - 16
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: finderWin.barReserve + 12
      radius: 18
      color: finderWin.surfaceColor
      border.width: 1
      border.color: finderWin.darkTheme ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(0, 0, 0, 0.14)
      opacity: finderWin.cardOpacity
      scale: finderWin.cardScale
      transform: Translate { y: finderWin.cardSlideY }

      // Absorb clicks inside the card so outside-click MouseArea doesn't dismiss it
      MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
      }

      // Liquid Glass shader sheen
      LiquidGlassSurface {
        anchors.fill: parent
        visible: finderWin.surfaceMode === "glass"
        cornerRadius: parent.radius
        tintColor: finderWin.bgBase
        accentColor: finderWin.accentColor
        tintAlpha: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassOpacity : 0.26
        refraction: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassRefraction : 0.48
        glowWeight: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassGlow : 0.26
        noiseAmount: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassNoise : 0.030
        squirclePower: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassPower : 3.2
        cornerLight: finderWin.taskbarRoot ? finderWin.taskbarRoot.glassCornerLight : 0.55
      }

      // Blurred mode sheen
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        visible: finderWin.surfaceMode !== "opaque" && finderWin.surfaceMode !== "glass"
        gradient: Gradient {
          GradientStop { position: 0.0; color: finderWin.darkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.35) }
          GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.02) }
          GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.08) }
        }
      }

      // Luminous top specular rim
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 22
        anchors.rightMargin: 22
        height: 1
        color: finderWin.darkTheme ? Qt.rgba(1, 1, 1, 0.32) : Qt.rgba(1, 1, 1, 0.65)
      }

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 12

        // --- Spotlight Search Bar ---
        Rectangle {
          Layout.fillWidth: true
          Layout.preferredHeight: 42
          radius: 12
          color: Util.alpha(finderWin.fgColor, 0.07)
          border.width: 1
          border.color: searchInput.activeFocus
            ? Util.alpha(finderWin.accentColor, 0.65)
            : Util.alpha(finderWin.fgColor, 0.14)
          Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }

          RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 14
            anchors.rightMargin: 12
            spacing: 10

            Text {
              textFormat: Text.PlainText
              text: "\u{F0349}"
              color: finderWin.accentColor
              font.family: Style.font.family
              font.pixelSize: 16
            }

            Item {
              Layout.fillWidth: true
              Layout.fillHeight: true

              Text {
                visible: searchInput.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: "Search apps, tools, and utilities..."
                color: Util.alpha(finderWin.fgColor, 0.45)
                font.family: Style.font.family
                font.pixelSize: Style.font.body + 1
              }

              TextInput {
                id: searchInput
                anchors.fill: parent
                verticalAlignment: TextInput.AlignVCenter
                color: finderWin.fgColor
                selectionColor: Util.alpha(finderWin.accentColor, 0.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.body + 1
                clip: true
                onTextChanged: {
                  finderWin.searchQuery = text
                  finderWin.selectedIndex = 0
                }
                Keys.onEscapePressed: finderWin.closeFinder()
                Keys.onReturnPressed: finderWin.launchSelected()
                Keys.onEnterPressed: finderWin.launchSelected()
                Keys.onDownPressed: {
                  if (finderWin.filteredApps.length > 0)
                    finderWin.selectedIndex = Math.min(finderWin.filteredApps.length - 1, finderWin.selectedIndex + 5)
                }
                Keys.onUpPressed: {
                  if (finderWin.filteredApps.length > 0)
                    finderWin.selectedIndex = Math.max(0, finderWin.selectedIndex - 5)
                }
                // Only hijack Left/Right for grid navigation when search box is empty
                Keys.onRightPressed: function(event) {
                  if (text.length === 0 && finderWin.filteredApps.length > 0) {
                    finderWin.selectedIndex = Math.min(finderWin.filteredApps.length - 1, finderWin.selectedIndex + 1)
                    event.accepted = true
                  } else {
                    event.accepted = false
                  }
                }
                Keys.onLeftPressed: function(event) {
                  if (text.length === 0 && finderWin.filteredApps.length > 0) {
                    finderWin.selectedIndex = Math.max(0, finderWin.selectedIndex - 1)
                    event.accepted = true
                  } else {
                    event.accepted = false
                  }
                }
              }
            }

            // Clear button (clears searchInput.text directly without breaking any binding)
            Item {
              visible: searchInput.text.length > 0
              Layout.preferredWidth: 22
              Layout.preferredHeight: 22

              Rectangle {
                anchors.fill: parent
                radius: 11
                color: clearMouse.containsMouse ? Util.alpha(finderWin.fgColor, 0.16) : "transparent"
              }
              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: "\u{F0156}"
                color: Util.alpha(finderWin.fgColor, 0.72)
                font.family: Style.font.family
                font.pixelSize: 12
              }
              MouseArea {
                id: clearMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  searchInput.text = ""
                  searchInput.forceActiveFocus()
                }
              }
            }
          }
        }

        // --- Category Filter Pills ---
        Row {
          Layout.fillWidth: true
          spacing: 6

          Repeater {
            model: finderWin.categories

            delegate: Rectangle {
              required property var modelData
              readonly property bool selected: finderWin.activeCategory === modelData.key

              height: 28
              width: catText.implicitWidth + 20
              radius: 14
              color: selected
                ? Util.alpha(finderWin.accentColor, 0.24)
                : (catMouse.containsMouse ? Util.alpha(finderWin.fgColor, 0.10) : Util.alpha(finderWin.fgColor, 0.05))
              border.width: 1
              border.color: selected ? Util.alpha(finderWin.accentColor, 0.55) : Util.alpha(finderWin.fgColor, 0.10)
              Behavior on color { ColorAnimation { duration: Style.duration(130) } }

              Text {
                id: catText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData.label
                color: selected ? finderWin.fgColor : Util.alpha(finderWin.fgColor, 0.78)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: selected
              }

              MouseArea {
                id: catMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  finderWin.activeCategory = modelData.key
                  finderWin.selectedIndex = 0
                  searchInput.forceActiveFocus()
                }
              }
            }
          }
        }

        // --- App Icon Grid ---
        Item {
          Layout.fillWidth: true
          Layout.fillHeight: true

          GridView {
            id: appGrid
            anchors.fill: parent
            clip: true
            cellWidth: Math.floor(width / 5)
            cellHeight: 94
            boundsBehavior: Flickable.StopAtBounds
            model: finderWin.filteredApps

            delegate: Item {
              id: tile
              required property var modelData
              required property int index
              readonly property bool isSelected: index === finderWin.selectedIndex

              width: appGrid.cellWidth
              height: appGrid.cellHeight

              Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 12
                color: tileMouse.pressed
                  ? Util.alpha(finderWin.accentColor, 0.25)
                  : (tileMouse.containsMouse || tile.isSelected
                    ? Util.alpha(finderWin.fgColor, 0.10)
                    : "transparent")
                border.width: (tileMouse.containsMouse || tile.isSelected) ? 1 : 0
                border.color: tile.isSelected
                  ? Util.alpha(finderWin.accentColor, 0.48)
                  : Util.alpha(finderWin.fgColor, 0.14)
                Behavior on color { ColorAnimation { duration: Style.duration(120) } }

                Rectangle {
                  visible: tile.modelData.pinned
                  anchors.top: parent.top
                  anchors.right: parent.right
                  anchors.margins: 7
                  width: 6
                  height: 6
                  radius: 3
                  color: finderWin.accentColor
                }

                Column {
                  anchors.centerIn: parent
                  spacing: 6
                  width: parent.width - 12

                  Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 42
                    height: 42
                    scale: tileMouse.pressed ? 0.90 : (tileMouse.containsMouse ? 1.08 : 1.0)
                    Behavior on scale { NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic } }

                    Image {
                      id: gridIcon
                      anchors.fill: parent
                      source: tile.modelData.iconPath
                      sourceSize.width: 96
                      sourceSize.height: 96
                      smooth: true
                      mipmap: true
                      visible: status === Image.Ready
                    }

                    Rectangle {
                      anchors.fill: parent
                      radius: 11
                      visible: gridIcon.status !== Image.Ready
                      color: Util.alpha(finderWin.accentColor, 0.22)
                      border.width: 1
                      border.color: Util.alpha(finderWin.accentColor, 0.45)

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: Model.monogram(tile.modelData.name, tile.modelData.id)
                        color: finderWin.fgColor
                        font.family: Style.font.family
                        font.pixelSize: 16
                        font.bold: true
                      }
                    }
                  }

                  Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: tile.modelData.name
                    color: Util.alpha(finderWin.fgColor, 0.92)
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                  }
                }

                MouseArea {
                  id: tileMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  onEntered: finderWin.selectedIndex = tile.index
                  onClicked: function(mouse) {
                    if (mouse.button === Qt.RightButton) {
                      if (finderWin.taskbarRoot) {
                        var willPin = !tile.modelData.pinned
                        finderWin.taskbarRoot.togglePin(tile.modelData.id)
                        finderWin.showPinToast(willPin ? ("Pinned " + tile.modelData.name) : ("Unpinned " + tile.modelData.name))
                      }
                    } else {
                      finderWin.closeFinder()
                      if (finderWin.taskbarRoot) finderWin.taskbarRoot.launchApp(tile.modelData.id)
                    }
                  }
                }
              }
            }
          }

          // Subtle custom scrollbar indicator
          Rectangle {
            visible: appGrid.contentHeight > appGrid.height
            anchors.right: parent.right
            width: 3
            radius: 1.5
            y: appGrid.visibleArea.yPosition * appGrid.height
            height: Math.max(24, appGrid.visibleArea.heightRatio * appGrid.height)
            color: Util.alpha(finderWin.fgColor, 0.22)
          }

          Text {
            visible: finderWin.filteredApps.length === 0
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: "No matching apps found"
            color: Util.alpha(finderWin.fgColor, 0.50)
            font.family: Style.font.family
            font.pixelSize: Style.font.body + 1
          }
        }

        // --- Footer Hint Strip (RowLayout — zero magic spacers) ---
        RowLayout {
          Layout.fillWidth: true
          Layout.preferredHeight: 20

          Text {
            textFormat: Text.PlainText
            text: finderWin.statusToast !== "" ? finderWin.statusToast : (finderWin.filteredApps.length + " apps")
            color: finderWin.statusToast !== "" ? finderWin.accentColor : Util.alpha(finderWin.fgColor, 0.55)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption - 1
            font.bold: finderWin.statusToast !== ""
          }

          Item { Layout.fillWidth: true }

          Text {
            textFormat: Text.PlainText
            text: "Enter: Launch   •   Right-Click: Pin / Unpin   •   Esc: Close"
            color: Util.alpha(finderWin.fgColor, 0.48)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption - 1
          }
        }
      }
    }
  }
}
