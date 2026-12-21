import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "TaskbarModel.js" as Model

// Senior-grade Apple Liquid Glass × Windows 11 Fluent 2 Bottom Taskbar for Omarchy / Hyprland.
Item {
  id: root

  // ------------------------------------------------------------------ host API
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var barWidgetRegistry: fallbackBarWidgetRegistry
  property var pluginRegistry: null
  property var barConfig: ({})
  property var shell: null
  property var manifest: null

  QtObject {
    id: fallbackBarWidgetRegistry
    property var widgets: ({})
    property int revision: 0
    function metadataFor(id) { return null }
  }

  // Omarchy bar contract properties consumed by hosted widgets, popups, OSD, notifications.
  property bool barHidden: false
  readonly property bool sessionLocked: !!(root.shell && root.shell.sessionLocked)
  property string position: "bottom"
  readonly property bool vertical: false
  property string fontFamily: Style.font.family

  // Theme colors bound live to Omarchy's Color singleton.
  property color themeForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  property color barForeground: themeForeground
  property color background: Commons.Color.bar.background
  property color urgent: Commons.Color.bar.active
  readonly property color accent: Commons.Color.accent
  readonly property color muted: Commons.Color.muted
  readonly property bool darkTheme: Util.luminance(background) < 0.45
  readonly property bool transparent: root.surfaceMode === "clear"
  property bool foregroundAnimationEnabled: true

  Behavior on foreground { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on barForeground { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on background { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on urgent { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  // Fluent 2 4px/8px grid sizing
  readonly property int barThickness: root.compact ? 44 : 48
  readonly property int floatingMargin: root.floating ? 8 : 0
  readonly property int barSize: root.barThickness + root.floatingMargin
  readonly property var barSizes: ({})
  function barSizeFor(screenName) {
    return root.barSize
  }

  // Layout & popout coordination for hosted built-in widgets.
  property bool traySectionDragActive: false
  property bool traySectionPopoutOpen: false
  property var activePopout: null
  property var popoutCard: null
  property var clickTargets: []
  property var hostedWidgets: ({})
  readonly property var layoutConfig: ({
    left: [{ id: "omarchy.weather" }],
    centerBegin: [],
    center: [],
    centerEnd: [],
    tray: [],
    right: [
      { id: "omarchy.tray" },
      { id: "omarchy.indicators" },
      { id: "omarchy.agents" },
      { id: "omarchy.bluetooth" },
      { id: "omarchy.network" },
      { id: "omarchy.audio" },
      { id: "omarchy.power" },
      { id: "omarchy.clock" }
    ]
  })

  // Shared tooltip state
  property var tooltipTarget: null
  property string tooltipText: ""
  property bool tooltipShown: false

  function showTooltip(target, text) {
    var clean = Model.plainText(text, 120)
    if (!target || !clean) {
      hideTooltip(target)
      return
    }
    tooltipTarget = target
    tooltipText = clean
    tooltipShown = true
  }

  function hideTooltip(target) {
    if (target && tooltipTarget !== target) return
    tooltipShown = false
    tooltipTarget = null
    tooltipText = ""
  }

  function registerClickTarget(target) {
    if (!target || clickTargets.indexOf(target) >= 0) return
    clickTargets = clickTargets.concat([target])
  }

  function unregisterClickTarget(target) {
    var idx = clickTargets.indexOf(target)
    if (idx < 0) return
    var copy = clickTargets.slice()
    copy.splice(idx, 1)
    clickTargets = copy
  }

  function requestPopout(owner) {
    if (activePopout && activePopout !== owner && typeof activePopout.close === "function") {
      activePopout.close()
    }
    activePopout = owner
  }

  function releasePopout(owner) {
    if (!owner || activePopout === owner) {
      activePopout = null
      popoutCard = null
    }
  }

  function notePopoutCard(card) { popoutCard = card || null }
  function popoutCardFor(owner) { return null }
  function switchPanelFrom(owner, direction) { return false }

  function targetBelongsToWindow(target, win) {
    if (!target || !win) return false
    var targetWin = target.QsWindow ? target.QsWindow.window : null
    if (!targetWin) return false
    return targetWin === win || (targetWin.screen && win.screen && targetWin.screen.name === win.screen.name)
  }

  function registerHostedWidget(id, item) {
    if (!id || !item) return
    var list = hostedWidgets[id] ? hostedWidgets[id].slice() : []
    if (list.indexOf(item) < 0) list.push(item)
    var next = Object.assign({}, hostedWidgets)
    next[id] = list
    hostedWidgets = next
  }

  function unregisterHostedWidget(id, item) {
    if (!id || !hostedWidgets[id]) return
    var list = hostedWidgets[id].filter(function(w) { return w !== item })
    var next = Object.assign({}, hostedWidgets)
    next[id] = list
    hostedWidgets = next
  }

  function moduleWidgets(id) {
    return hostedWidgets[String(id || "")] || []
  }

  function panelWidgetIdAt(section, index) {
    var sec = String(section || "right")
    var list = layoutConfig[sec] || []
    var idx = parseInt(index, 10)
    if (!isFinite(idx) || idx < 1) return ""
    var seen = 0
    for (var i = 0; i < list.length; i++) {
      var id = list[i].id
      if (id === "omarchy.tray" || id === "omarchy.indicators") continue
      seen++
      if (seen === idx) return id
    }
    return ""
  }

  signal ipcToggleFinder()
  signal ipcOpenFinder()
  signal ipcCloseFinder()
  signal ipcToggleControlCenter()
  signal ipcOpenControlCenter()
  signal ipcCloseControlCenter()

  IpcHandler {
    target: "varx.taskbar"
    function toggleFinder(): void { root.ipcToggleFinder() }
    function openFinder(): void { root.ipcOpenFinder() }
    function closeFinder(): void { root.ipcCloseFinder() }
    function toggleControlCenter(): void { root.ipcToggleControlCenter() }
    function openControlCenter(): void { root.ipcOpenControlCenter() }
    function closeControlCenter(): void { root.ipcCloseControlCenter() }
  }

  function run(command) {
    var cmd = String(command || "").trim()
    if (cmd) Util.execDetached(cmd)
  }

  // ------------------------------------------------------------------ i18n
  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // ------------------------------------------------------------------ persisted settings
  readonly property string home: Quickshell.env("HOME")
  readonly property string settingsPath: home + "/.config/omarchy/varx-taskbar.json"

  property var taskbarSettings: Model.defaultSettings()
  readonly property string surfaceMode: taskbarSettings.surfaceMode
  readonly property real glassOpacity: taskbarSettings.glassOpacity
  readonly property real glassRefraction: taskbarSettings.glassRefraction
  readonly property real glassDispersion: taskbarSettings.glassDispersion
  readonly property real glassBlur: taskbarSettings.glassBlur
  readonly property real glassGlow: taskbarSettings.glassGlow
  readonly property real glassNoise: taskbarSettings.glassNoise
  readonly property real glassPower: taskbarSettings.glassPower
  readonly property real glassCornerLight: taskbarSettings.glassCornerLight

  // Live Omarchy wallpaper path watcher for real Snell's Law Liquid Glass refraction
  property string wallpaperUrl: ""
  Process {
    id: wallpaperProbe
    command: ["sh", "-c", "readlink -f \"${XDG_STATE_HOME:-$HOME/.local/state}/omarchy/current/background\" 2>/dev/null || true"]
    stdout: StdioCollector {
      onStreamFinished: {
        var p = String(text || "").trim()
        if (p && p.indexOf("/") === 0 && !/\.(mp4|mkv|webm|mov)$/i.test(p)) {
          var url = "file://" + p
          if (root.wallpaperUrl !== url) root.wallpaperUrl = url
        }
      }
    }
  }
  Timer {
    interval: 3500
    repeat: true
    running: root.surfaceMode === "glass"
    triggeredOnStart: true
    onTriggered: if (!wallpaperProbe.running) wallpaperProbe.running = true
  }
  readonly property string hideMode: taskbarSettings.hideMode
  readonly property string topBarHideMode: taskbarSettings.topBarHideMode
  readonly property string alignment: taskbarSettings.alignment
  readonly property bool floating: taskbarSettings.floating
  readonly property bool compact: taskbarSettings.compact
  readonly property bool showWorkspaces: taskbarSettings.showWorkspaces
  readonly property bool showSearch: taskbarSettings.showSearch
  readonly property bool showTopBar: taskbarSettings.showTopBar
  readonly property bool showDesktopWidgets: taskbarSettings.showDesktopWidgets
  readonly property bool showClockWidget: taskbarSettings.showClockWidget
  readonly property bool showMetricsWidget: taskbarSettings.showMetricsWidget
  readonly property bool showMediaWidget: taskbarSettings.showMediaWidget
  readonly property bool showCalendarWidget: taskbarSettings.showCalendarWidget
  readonly property bool showMetrics: taskbarSettings.showMetrics
  readonly property bool showMedia: taskbarSettings.showMedia
  readonly property bool showTimer: taskbarSettings.showTimer
  readonly property bool showNotes: taskbarSettings.showNotes
  readonly property int clockWidgetX: taskbarSettings.clockWidgetX
  readonly property int clockWidgetY: taskbarSettings.clockWidgetY
  readonly property int metricsWidgetX: taskbarSettings.metricsWidgetX
  readonly property int metricsWidgetY: taskbarSettings.metricsWidgetY
  readonly property int mediaWidgetX: taskbarSettings.mediaWidgetX
  readonly property int mediaWidgetY: taskbarSettings.mediaWidgetY
  readonly property int calWidgetX: taskbarSettings.calWidgetX
  readonly property int calWidgetY: taskbarSettings.calWidgetY
  readonly property var pinnedIds: taskbarSettings.pinned

  function resetWidgetPositions() {
    updateSetting({
      clockWidgetX: -1, clockWidgetY: -1,
      metricsWidgetX: -1, metricsWidgetY: -1,
      mediaWidgetX: -1, mediaWidgetY: -1,
      calWidgetX: -1, calWidgetY: -1
    })
  }

  function resetGlassDefaults() {
    updateSetting({
      glassOpacity: 0.22,
      glassRefraction: 0.65,
      glassDispersion: 0.48,
      glassBlur: 4.5,
      glassGlow: 0.32,
      glassNoise: 0.025,
      glassPower: 3.2,
      glassCornerLight: 0.65
    })
  }

  function applyPreset(name) {
    if (name === "zen") {
      updateSetting({ surfaceMode: "glass", hideMode: "autohide", topBarHideMode: "autohide", floating: false, showTopBar: true, showDesktopWidgets: true })
    } else if (name === "win11") {
      updateSetting({ surfaceMode: "blurred", hideMode: "locked", topBarHideMode: "autohide", floating: false, alignment: "center", showTopBar: true })
    } else if (name === "liquid") {
      updateSetting({ surfaceMode: "glass", hideMode: "autohide", topBarHideMode: "locked", floating: true, showTopBar: true, showDesktopWidgets: true })
    } else if (name === "clear") {
      updateSetting({ surfaceMode: "clear", hideMode: "autohide", topBarHideMode: "autohide", floating: false, showTopBar: true, showDesktopWidgets: true })
    }
  }

  // Shared live system metrics service for TopNavbar & Desktop Glass Widgets
  SystemMetrics {
    id: sysMetrics
    active: !root.sessionLocked && (root.showTopBar || root.showDesktopWidgets)
  }

  FileView {
    id: settingsFile
    path: root.settingsPath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      try {
        var parsed = JSON.parse(text())
        root.taskbarSettings = Model.normalizeSettings(parsed)
      } catch (e) {}
    }
    onLoadFailed: function(error) {
      root.saveSettings(root.taskbarSettings)
    }
  }

  function updateSetting(patch) {
    var merged = Object.assign({}, root.taskbarSettings, patch)
    var normalized = Model.normalizeSettings(merged)
    root.taskbarSettings = normalized
    root.saveSettings(normalized)
  }

  function saveSettings(cfg) {
    var payload = JSON.stringify(cfg, null, 2)
    var tmpPath = root.settingsPath + ".tmp"
    var cmd = "mkdir -p " + Util.shellQuote(root.home + "/.config/omarchy")
      + " && printf '%s\\n' " + Util.shellQuote(payload) + " > " + Util.shellQuote(tmpPath)
      + " && mv " + Util.shellQuote(tmpPath) + " " + Util.shellQuote(root.settingsPath)
    Util.execDetached(cmd)
  }

  // ------------------------------------------------------------------ bar-off flag watcher
  FileView {
    id: barOffFlag
    path: root.home + "/.local/state/omarchy/toggles/bar-off"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.barHidden = true
    onLoadFailed: root.barHidden = false
  }

  // ------------------------------------------------------------------ Omarchy monitor workspace blocks
  property var monitorBlocks: ({})

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/omarchy/monitors/workspaces"
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: {
      var next = {}
      var lines = String(text() || "").split("\n")
      for (var i = 0; i < lines.length; i++) {
        var fields = lines[i].split("\t")
        if (fields.length >= 3 && fields[1] !== "") next[fields[1]] = parseInt(fields[0], 10)
      }
      root.monitorBlocks = next
    }
  }

  function focusWorkspaceOnMonitor(slotId, monitorName) {
    var mon = String(monitorName || "")
    var slot = Math.max(1, Number(slotId) || 1)
    if (mon && slot <= 10) {
      Hyprland.dispatch("o.workspaces.focus(" + slot + ", \"" + mon + "\")")
    } else {
      Hyprland.dispatch("hl.dsp.focus({ workspace = \"" + slot + "\" })")
    }
  }

  // ------------------------------------------------------------------ Hyprland app model
  readonly property var terminalEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (entry.runInTerminal || String(entry.execString || "").indexOf("--app-id=") >= 0) {
        out.push({
          id: entry.id,
          execString: entry.execString,
          command: entry.command,
          runInTerminal: entry.runInTerminal
        })
      }
    }
    return out
  }

  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (String(entry.startupClass || "").indexOf("chrome-") === 0) {
        out.push({ id: entry.id, startupClass: entry.startupClass })
      }
    }
    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = Model.claimingEntryId(appId, root.terminalEntries) || Model.webAppEntryId(appId, root.webAppEntries)
    return id ? DesktopEntries.byId(id) : null
  }

  function entryForKey(key) {
    var e = DesktopEntries.byId(key)
    if (e) return e
    return DesktopEntries.heuristicLookup(key)
  }

  function appNameFor(item) {
    if (!item) return ""
    var entry = entryForKey(item.key)
    if (entry && entry.name) return Model.plainText(entry.name, 48)
    if (item.windows && item.windows.length > 0 && item.windows[0].title)
      return Model.plainText(item.windows[0].title, 48)
    return Model.plainText(item.key, 48)
  }

  function iconPathFor(item) {
    if (!item) return ""
    var entry = entryForKey(item.key)
    var candidates = Model.iconCandidates(entry ? entry.icon : "", item.key)
    for (var i = 0; i < candidates.length; i++) {
      var p = Quickshell.iconPath(candidates[i], true)
      if (p && p.length > 0) return p
    }
    return ""
  }

  readonly property var appItems: {
    var _appsRev = DesktopEntries.applications.values.length
    var pinned = root.pinnedIds.filter(function(id) {
      return !!root.entryForKey(id)
    })

    var windows = []
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var ht = toplevels[i]
      var wl = ht.wayland
      if (!wl || !wl.appId) continue
      var ws = ht.workspace
      var minimized = !!ws && Model.isMinimizedWorkspace(ws.name)
      if (wl.parent && !minimized) continue
      var entry = root.entryForAppId(wl.appId)
      var key = entry ? Model.standInKey(entry.id, entry.categories, pinned) : wl.appId
      windows.push({
        key: key,
        appId: wl.appId,
        title: Model.plainText(wl.title || (entry ? entry.name : wl.appId), 72),
        workspaceId: ws ? ws.id : -1,
        minimized: minimized,
        activated: wl.activated === true,
        address: ht.address,
        toplevel: wl
      })
    }

    return Model.buildItems(pinned, windows)
  }

  property var launchingKeys: ({})

  function markLaunching(key) {
    var next = Object.assign({}, launchingKeys)
    next[key] = Date.now()
    launchingKeys = next
    launchClearTimer.restart()
  }

  Timer {
    id: launchClearTimer
    interval: 2200
    repeat: false
    onTriggered: root.launchingKeys = ({})
  }

  function launchApp(key) {
    var entry = entryForKey(key)
    markLaunching(key)
    if (key === "omarchy-browser") { root.run("omarchy-launch-browser"); return }
    if (key === "omarchy-terminal") { root.run("omarchy-launch-terminal"); return }
    if (key === "folio") { root.run("omarchy-launch-files"); return }
    if (entry) {
      try { entry.execute(); return } catch (e) {}
    }
    root.run("uwsm-app -- gtk-launch " + Util.shellQuote(key))
  }

  function normalizeAddress(addr) {
    var a = String(addr || "").trim()
    if (!a) return ""
    if (a.indexOf("0x") !== 0) a = "0x" + a
    return /^0x[0-9a-f]+$/i.test(a) ? a : ""
  }

  function focusWindow(win) {
    if (!win) return
    var addr = normalizeAddress(win.address)
    if (!addr) {
      if (win.toplevel) win.toplevel.activate()
      return
    }
    var target = "window = \"address:" + addr + "\""
    if (win.minimized) {
      var mon = Hyprland.focusedMonitor
      var wsId = mon && mon.activeWorkspace ? mon.activeWorkspace.id : 1
      if (!(wsId >= 1)) wsId = 1
      Hyprland.dispatch("hl.dsp.window.move({ workspace = \"" + wsId + "\", " + target + " })")
    }
    Hyprland.dispatch("hl.dsp.focus({ " + target + " })")
    Hyprland.dispatch("hl.dsp.window.alter_zorder({ mode = \"top\", " + target + " })")
  }

  function minimizeWindow(win) {
    if (!win) return
    var addr = normalizeAddress(win.address)
    if (!addr) return
    root.run(root.home + "/.local/bin/varx-window-minimize " + Util.shellQuote(addr))
  }

  function activateAppItem(item) {
    if (!item) return
    var wins = item.windows || []
    if (wins.length === 0) {
      launchApp(item.key)
      return
    }
    if (wins.length === 1) {
      var single = wins[0]
      if (single.activated && !single.minimized) minimizeWindow(single)
      else focusWindow(single)
      return
    }
    for (var i = 0; i < wins.length; i++) {
      if (wins[i].activated) {
        focusWindow(wins[(i + 1) % wins.length])
        return
      }
    }
    focusWindow(wins[0])
  }

  function closeAllWindows(item) {
    if (!item || !item.windows) return
    var wins = item.windows.slice()
    for (var i = 0; i < wins.length; i++) {
      if (wins[i].toplevel) wins[i].toplevel.close()
    }
  }

  function togglePin(key) {
    var current = root.pinnedIds.slice()
    var idx = current.indexOf(key)
    if (idx >= 0) current.splice(idx, 1)
    else current.push(key)
    root.updateSetting({ pinned: current })
  }

  property var desktopMinimizedAddresses: []
  property int desktopMinimizedWorkspace: -1

  function toggleShowDesktop() {
    root.run(root.home + "/.local/bin/varx-show-desktop")
  }

  function openOmarchyMenu(route) {
    var r = String(route || "root")
    if (root.shell && typeof root.shell.toggle === "function") {
      if (root.shell.toggle("omarchy.menu", JSON.stringify({ menu: r }))) return
    }
    root.run("omarchy-menu toggle " + Util.shellQuote(r))
  }

  // ------------------------------------------------------------------ hosted built-in widget component
  component HostedWidget: Item {
    id: host

    property string widgetId: ""
    property string fixedEdge: "end"
    property var widgetSettings: ({})
    property var registeredItem: null

    readonly property var widgetComp: {
      var _rev = root.barWidgetRegistry ? root.barWidgetRegistry.revision : 0
      var w = root.barWidgetRegistry ? root.barWidgetRegistry.widgets : null
      return (w && w[widgetId]) ? w[widgetId].component : null
    }
    readonly property var loadedItem: loader.item
    readonly property bool hasContent: loadedItem !== null && loadedItem.visible && loadedItem.implicitWidth > 0 && loadedItem.implicitHeight > 0

    implicitWidth: hasContent ? Math.ceil(loadedItem.implicitWidth) : 0
    implicitHeight: hasContent ? Math.ceil(loadedItem.implicitHeight) : 0
    width: implicitWidth
    height: implicitHeight

    Loader {
      id: loader
      anchors.centerIn: parent
      width: host.width
      height: host.height
      active: host.widgetComp !== null
      sourceComponent: host.widgetComp
      onLoaded: {
        host.applyProps()
        Qt.callLater(host.applyProps)
      }
    }

    function applyProps() {
      var target = loader.item
      if (!target) return
      if ("fixedEdge" in target) target.fixedEdge = host.fixedEdge
      if ("inTraySection" in target) target.inTraySection = false
      if ("settings" in target) target.settings = host.widgetSettings
      if ("moduleName" in target) target.moduleName = host.widgetId
      if ("bar" in target) target.bar = root
      if (registeredItem && registeredItem !== target) root.unregisterHostedWidget(host.widgetId, registeredItem)
      registeredItem = target
      root.registerHostedWidget(host.widgetId, target)
    }

    Component.onDestruction: {
      if (registeredItem) {
        root.unregisterHostedWidget(host.widgetId, registeredItem)
        registeredItem = null
      }
    }
  }

  // ------------------------------------------------------------------ per-screen taskbar surfaces
  Variants {
    model: Quickshell.screens

    delegate: PanelWindow {
      id: barWindow
      required property var modelData
      screen: modelData

      readonly property var monitor: Hyprland.monitorFor(screen)
      readonly property string monitorName: monitor ? monitor.name : ""
      readonly property var activeWorkspace: monitor ? monitor.activeWorkspace : null
      readonly property int activeWorkspaceId: activeWorkspace ? activeWorkspace.id : 1

      // Per-monitor block offset (matching Omarchy's Workspaces.qml)
      readonly property int wsBlock: {
        var b = root.monitorBlocks[monitorName]
        if (b !== undefined) return b
        return activeWorkspaceId > 0 ? Math.floor((activeWorkspaceId - 1) / 10) : 0
      }
      readonly property int activeSlot: activeWorkspaceId > 0 ? ((activeWorkspaceId - 1) % 10 + 1) : 1

      readonly property var workspaceSlots: {
        var slots = [1, 2, 3, 4, 5]
        var wsList = Hyprland.workspaces.values
        for (var i = 0; i < wsList.length; i++) {
          var wid = wsList[i].id
          if (wid <= 0) continue
          if (Math.floor((wid - 1) / 10) !== wsBlock) continue
          var s = (wid - 1) % 10 + 1
          if (slots.indexOf(s) === -1) slots.push(s)
        }
        slots.sort(function(a, b) { return a - b })
        return slots
      }

      function slotOccupied(slot) {
        var targetId = wsBlock * 10 + slot
        var wsList = Hyprland.workspaces.values
        for (var i = 0; i < wsList.length; i++) {
          if (wsList[i].id === targetId) return true
        }
        return false
      }

      property real wsWheelAccum: 0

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

      readonly property bool workspaceOccupied: {
        var toplevels = Hyprland.toplevels.values
        for (var i = 0; i < toplevels.length; i++) {
          var ht = toplevels[i]
          if (ht.workspace && ht.workspace.id === activeWorkspaceId) return true
        }
        return false
      }

      // Auto-hide / Locked state
      readonly property bool isAutoHide: root.hideMode === "autohide"
        || (root.hideMode === "smarthide" && workspaceOccupied)
        || fullscreenMode === 1

      property bool edgeRevealed: false
      property bool holdOpen: false
      property string pendingPreviewKey: ""
      property real pendingPreviewX: 0
      property bool hoveredAppSlot: false
      readonly property bool contextMenuOpen: contextMenu.open || appFinder.open || windowPreview.open || taskbarControlCenter.open
      readonly property bool hasPopout: root.activePopout !== null
      readonly property bool pointerOnBar: barHover.hovered || cushionHover.hovered || edgeHover.hovered || windowPreview.hovered

      readonly property bool tucked: !root.barHidden && isAutoHide
        && !(edgeRevealed || pointerOnBar || contextMenuOpen || hasPopout || holdOpen)
      readonly property bool hiddenCompletely: root.barHidden || fullscreenMode >= 2
      readonly property bool barShown: !hiddenCompletely && !tucked

      function pulseHoldOpen(ms) {
        holdOpen = true
        holdOpenTimer.interval = ms || 1500
        holdOpenTimer.restart()
      }

      Timer {
        id: holdOpenTimer
        interval: 1500
        onTriggered: {
          barWindow.holdOpen = false
          if (barWindow.isAutoHide && !barWindow.pointerOnBar) hideGraceTimer.restart()
        }
      }

      // Calm, generous 1.25s grace delay so the user NEVER has to race the taskbar!
      Timer {
        id: hideGraceTimer
        interval: 1250
        onTriggered: {
          if (!barWindow.pointerOnBar && !barWindow.contextMenuOpen && !barWindow.hasPopout && !barWindow.holdOpen) {
            barWindow.edgeRevealed = false
          }
        }
      }

      onPointerOnBarChanged: {
        if (pointerOnBar) {
          hideGraceTimer.stop()
          edgeRevealed = true
        } else if (isAutoHide) {
          hideGraceTimer.restart()
        }
      }

      onContextMenuOpenChanged: {
        if (!contextMenuOpen && isAutoHide && !pointerOnBar) hideGraceTimer.restart()
      }

      onHasPopoutChanged: {
        if (!hasPopout && isAutoHide && !pointerOnBar) hideGraceTimer.restart()
      }

      // Layer-shell setup (includes 14px inward hover cushion when revealed so small cursor overshoots never dismiss!)
      visible: true
      color: "transparent"
      surfaceFormat.opaque: false
      WlrLayershell.namespace: "varx-taskbar"
      WlrLayershell.layer: WlrLayer.Top
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      exclusionMode: ExclusionMode.Normal
      exclusiveZone: (root.barHidden || isAutoHide) ? 0 : root.barSize

      anchors {
        bottom: true
        left: true
        right: true
      }

      readonly property int cushionPx: 14
      implicitHeight: root.barThickness + root.floatingMargin + cushionPx

      mask: Region {
        item: barWindow.barShown ? hoverEnvelope : null
        Region { item: (!barWindow.hiddenCompletely && barWindow.tucked) ? edgeTrigger : null }
      }

      // Invisible 14px buffer above barFrame (only active while bar is already shown)
      Item {
        id: hoverEnvelope
        anchors.left: barFrame.left
        anchors.right: barFrame.right
        anchors.bottom: parent.bottom
        height: barFrame.height + root.floatingMargin + (barWindow.isAutoHide ? barWindow.cushionPx : 0)

        HoverHandler { id: cushionHover }
      }

      // Bottom 6px edge trigger (only active in mask while tucked away)
      Item {
        id: edgeTrigger
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 6

        HoverHandler { id: edgeHover }

        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          acceptedButtons: Qt.NoButton
          onEntered: {
            hideGraceTimer.stop()
            barWindow.edgeRevealed = true
          }
        }
      }

      // Calm, silky auto-hide motion: snappy 210ms reveal, unhurried 420ms glide-down
      property real hideSlideY: barWindow.barShown ? 0 : (root.barThickness + root.floatingMargin + 10)
      property real hideOpacity: barWindow.barShown ? 1.0 : 0.0

      Behavior on hideSlideY {
        NumberAnimation {
          duration: Style.duration(barWindow.barShown ? 210 : 420)
          easing.type: barWindow.barShown ? Easing.Bezier : Easing.InOutCubic
          easing.bezierCurve: Style.easeOut
        }
      }

      Behavior on hideOpacity {
        NumberAnimation {
          duration: Style.duration(barWindow.barShown ? 180 : 380)
          easing.type: Easing.OutCubic
        }
      }

      // Senior UI/UX Surface Palette — ZERO double-stacked boxes!
      // - glass: luminous Apple Liquid Glass (0.26 alpha + vibrant 4-pass blur + whisper specular rim)
      // - blurred: serene Windows 11 Acrylic (0.68 alpha + 4-pass blur)
      // - clear: crystal transparent (0.0 alpha -> zero blur) + whisper atmospheric edge vignette for readability
      // - opaque: executive matte solid (1.0 alpha)
      readonly property color surfaceFillColor: {
        var bg = root.background
        if (root.surfaceMode === "clear") return Qt.rgba(bg.r, bg.g, bg.b, 0.0)
        if (root.surfaceMode === "glass") return "transparent"
        if (root.surfaceMode === "blurred") return Qt.rgba(bg.r, bg.g, bg.b, 0.68)
        return Qt.rgba(bg.r, bg.g, bg.b, 1.0)
      }

      readonly property color surfaceEdgeLine: {
        if (root.surfaceMode === "clear") return "transparent"
        if (root.surfaceMode === "glass") return root.darkTheme ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.10)
        if (root.surfaceMode === "blurred") return root.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.09)
        return root.darkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.08)
      }

      readonly property color hoverWash: root.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.07)
      readonly property color activeWash: root.darkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
      readonly property color pressedWash: root.darkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.04)
      readonly property color dividerColor: root.darkTheme ? Qt.rgba(1, 1, 1, 0.10) : Qt.rgba(0, 0, 0, 0.10)

      // ------------------------------------------------------------------ visual taskbar container
      Item {
        id: barFrame
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.floating ? 12 : 0
        anchors.rightMargin: root.floating ? 12 : 0
        anchors.bottomMargin: root.floating ? 8 : 0
        height: root.barThickness
        opacity: barWindow.hideOpacity
        transform: Translate { y: barWindow.hideSlideY }

        Behavior on anchors.leftMargin { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        Behavior on anchors.rightMargin { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

        HoverHandler { id: barHover }

        // Crisp 1px dark outer separation hairline in floating Glass mode so the glass edge stays razor-sharp over bright wallpapers
        Rectangle {
          visible: root.floating && root.surfaceMode === "glass"
          anchors.fill: surfaceRect
          anchors.margins: -1
          radius: surfaceRect.radius + 1
          color: "transparent"
          border.width: 1
          border.color: root.darkTheme ? Qt.rgba(0, 0, 0, 0.28) : Qt.rgba(0, 0, 0, 0.12)
        }

        // Main unified taskbar material surface
        Rectangle {
          id: surfaceRect
          anchors.fill: parent
          radius: root.floating ? 16 : 0
          color: barWindow.surfaceFillColor
          border.width: root.floating && root.surfaceMode !== "clear" ? 1 : 0
          border.color: barWindow.surfaceEdgeLine

          Behavior on color { ColorAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
          Behavior on radius { NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }

          // Clear mode: whisper-soft feather atmospheric vignette strictly for effortless text/icon contrast — ZERO boxes!
          Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: root.surfaceMode === "clear"
            gradient: Gradient {
              GradientStop { position: 0.0; color: "transparent" }
              GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.06) }
              GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.11) }
            }
          }

          // Real-time Translucent Apple Tahoe Liquid Glass Shader (blends live apps + wallpaper via Hyprland 4-pass blur!)
          LiquidGlassSurface {
            anchors.fill: parent
            visible: root.surfaceMode === "glass"
            cornerRadius: parent.radius
            tintColor: root.background
            accentColor: root.accent
            tintAlpha: root.glassOpacity
            refraction: root.glassRefraction
            dispersion: root.glassDispersion
            blurPx: root.glassBlur
            glowWeight: root.glassGlow
            noiseAmount: root.glassNoise
            squirclePower: root.glassPower
            cornerLight: root.floating ? root.glassCornerLight : (root.glassCornerLight * 0.45)
          }

          // Blurred mode: serene Windows 11 Acrylic sheen
          Rectangle {
            anchors.fill: parent
            radius: parent.radius
            visible: root.surfaceMode === "blurred"
            gradient: Gradient {
              GradientStop { position: 0.0; color: root.darkTheme ? Util.alpha(Util.mix("#ffffff", root.accent, 0.16), 0.05) : Qt.rgba(1, 1, 1, 0.30) }
              GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.01) }
              GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.03) }
            }
          }

          // Single crisp 1px top specular hairline (full-width mode)
          Rectangle {
            visible: !root.floating && root.surfaceMode !== "clear"
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: 1
            color: barWindow.surfaceEdgeLine
            Behavior on color { ColorAnimation { duration: Style.duration(220) } }
          }
        }

        // Empty-space right-click (menu) & double-left-click (toggle Auto-Hide <-> Locked!)
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.RightButton | Qt.LeftButton
          onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
              barWindow.openTaskbarContextMenu(mouse.x)
            }
          }
          onDoubleClicked: function(mouse) {
            if (mouse.button === Qt.LeftButton) {
              var nextMode = root.hideMode === "locked" ? "autohide" : "locked"
              root.updateSetting({ hideMode: nextMode })
              if (nextMode === "autohide") barWindow.pulseHoldOpen(1600)
              root.run("omarchy-notification-send 'Taskbar' " + Util.shellQuote(nextMode === "autohide" ? "Auto-Hide enabled (double-click to lock)" : "Locked on screen (double-click to auto-hide)"))
            }
          }
        }

        // ------------------------------------------------------------------ LEFT ZONE (Open, Boxless Workspaces + Weather)
        Row {
          id: leftZone
          visible: root.alignment === "center"
          anchors.left: parent.left
          anchors.leftMargin: 12
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8

          // Clean, boxless Workspace Switcher (Omarchy monitor-aware switching!)
          Item {
            id: wsContainer
            visible: root.showWorkspaces
            anchors.verticalCenter: parent.verticalCenter
            height: 32
            width: wsRow.implicitWidth

            WheelHandler {
              onWheel: function(event) {
                var wheel = Util.wheelSteps(barWindow.wsWheelAccum, event.angleDelta.y)
                barWindow.wsWheelAccum = wheel.remainder
                if (wheel.steps === 0) return
                var slots = barWindow.workspaceSlots
                var idx = slots.indexOf(barWindow.activeSlot)
                if (idx < 0) idx = 0
                var nextIdx = Math.max(0, Math.min(slots.length - 1, idx + (wheel.steps > 0 ? -1 : 1)))
                root.focusWorkspaceOnMonitor(slots[nextIdx], barWindow.monitorName)
                barWindow.pulseHoldOpen(1500)
              }
            }

            Row {
              id: wsRow
              anchors.centerIn: parent
              spacing: 2

              Repeater {
                model: barWindow.workspaceSlots

                delegate: Item {
                  id: wsBtn
                  required property int modelData
                  readonly property bool isActive: barWindow.activeSlot === modelData
                  readonly property bool hasWindows: barWindow.slotOccupied(modelData)

                  width: isActive ? 28 : 24
                  height: 30
                  Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

                  Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: 2
                    anchors.bottomMargin: 2
                    radius: 7
                    color: wsBtn.isActive
                      ? barWindow.activeWash
                      : (wsMouse.containsMouse ? barWindow.hoverWash : "transparent")
                    Behavior on color { ColorAnimation { duration: Style.duration(130) } }
                  }

                  Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: wsBtn.hasWindows || wsBtn.isActive ? -1 : 0
                    textFormat: Text.PlainText
                    text: String(wsBtn.modelData)
                    color: wsBtn.isActive
                      ? root.foreground
                      : (wsBtn.hasWindows ? Util.alpha(root.foreground, 0.85) : Util.alpha(root.foreground, 0.42))
                    font.family: root.fontFamily
                    font.pixelSize: Math.max(11, Style.font.caption)
                    font.weight: wsBtn.isActive ? Font.DemiBold : Font.Normal
                  }

                  // Subtle 10px active bar / 3px occupied dot under workspace number
                  Rectangle {
                    visible: wsBtn.isActive || wsBtn.hasWindows
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    width: wsBtn.isActive ? 10 : 3
                    height: 2
                    radius: 1
                    color: wsBtn.isActive ? root.accent : Util.alpha(root.foreground, 0.45)
                    Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                  }

                  MouseArea {
                    id: wsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: function(mouse) {
                      if (mouse.button === Qt.RightButton) {
                        var pt = wsBtn.mapToItem(barFrame, mouse.x, 0)
                        barWindow.openTaskbarContextMenu(pt.x)
                      } else {
                        root.focusWorkspaceOnMonitor(wsBtn.modelData, barWindow.monitorName)
                        barWindow.pulseHoldOpen(1500)
                      }
                    }
                  }
                }
              }
            }
          }

          Rectangle {
            visible: root.showWorkspaces && weatherHost.hasContent
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: barWindow.dividerColor
          }

          // Clean boxless Weather widget (hover wash only — never bind parent visible to child visible!)
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: 32
            width: weatherHost.hasContent ? weatherHost.implicitWidth + 10 : 0
            opacity: weatherHost.hasContent ? 1 : 0
            radius: 8
            color: weatherHover.hovered ? barWindow.hoverWash : "transparent"
            Behavior on color { ColorAnimation { duration: Style.duration(140) } }

            HoverHandler { id: weatherHover }

            HostedWidget {
              id: weatherHost
              anchors.centerIn: parent
              widgetId: "omarchy.weather"
              fixedEdge: "start"
            }
          }
        }

        // ------------------------------------------------------------------ CENTER / MAIN TASKBAR STRIP (Fluent 2 Spec)
        Item {
          id: mainCluster
          anchors.verticalCenter: parent.verticalCenter
          height: root.barThickness - 8
          readonly property real minSafeX: leftZone.visible ? (leftZone.x + leftZone.width + 12) : 12
          readonly property real maxSafeWidth: Math.max(120, rightZone.x - minSafeX - 12)
          width: Math.min(maxSafeWidth, mainRow.implicitWidth)
          x: {
            if (root.alignment === "left") return 12
            var centered = Math.round((barFrame.width - width) / 2)
            var maxX = rightZone.x - width - 12
            if (maxX < minSafeX) return minSafeX
            return Math.max(minSafeX, Math.min(maxX, centered))
          }
          Behavior on x {
            NumberAnimation { duration: Style.duration(200); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
          }

          Flickable {
            id: mainScroll
            anchors.fill: parent
            clip: true
            contentWidth: mainRow.implicitWidth
            contentHeight: height
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds

            WheelHandler {
              enabled: mainScroll.contentWidth > mainScroll.width
              onWheel: function(event) {
                var nextX = mainScroll.contentX - (event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x) * 0.6
                mainScroll.contentX = Math.max(0, Math.min(mainScroll.contentWidth - mainScroll.width, nextX))
              }
            }

            Row {
              id: mainRow
              anchors.verticalCenter: parent.verticalCenter
              spacing: 4

              // --- START BUTTON (Refined Windows 11 4-Pane Emblem — clean, zero clutter) ---
              Item {
                id: startButton
                width: root.compact ? 36 : 40
                height: mainCluster.height

                Rectangle {
                  anchors.fill: parent
                  radius: root.floating ? 10 : 7
                  color: startMouse.pressed
                    ? barWindow.pressedWash
                    : (startMouse.containsMouse ? barWindow.hoverWash : "transparent")
                  Behavior on color { ColorAnimation { duration: Style.duration(130) } }
                }

                Grid {
                  anchors.centerIn: parent
                  columns: 2
                  rowSpacing: 2
                  columnSpacing: 2
                  scale: startMouse.pressed ? 0.92 : (startMouse.containsMouse ? 1.05 : 1.0)
                  Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

                  Repeater {
                    model: 4
                    Rectangle {
                      required property int index
                      width: root.compact ? 7 : 8
                      height: root.compact ? 7 : 8
                      radius: 1.5
                      color: startMouse.containsMouse
                        ? root.accent
                        : (index === 0 ? Util.mix(root.foreground, root.accent, 0.35) : (index === 3 ? Util.alpha(root.foreground, 0.78) : root.foreground))
                      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
                    }
                  }
                }

                MouseArea {
                  id: startMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  onEntered: root.showTooltip(startButton, strings.t("start.tooltip"))
                  onExited: root.hideTooltip(startButton)
                  onClicked: function(mouse) {
                    root.hideTooltip(startButton)
                    barWindow.pulseHoldOpen(1500)
                    if (mouse.button === Qt.RightButton) {
                      var pt = startButton.mapToItem(barFrame, startButton.width / 2, 0)
                      barWindow.openPowerUserMenu(pt.x)
                    } else {
                      root.openOmarchyMenu("root")
                    }
                  }
                }
              }

              // --- APP FINDER BUTTON ---
              Item {
                id: searchButton
                visible: root.showSearch
                width: root.compact ? 34 : 38
                height: mainCluster.height

                Rectangle {
                  anchors.fill: parent
                  radius: root.floating ? 10 : 7
                  color: searchMouse.pressed
                    ? barWindow.pressedWash
                    : (appFinder.open
                      ? barWindow.activeWash
                      : (searchMouse.containsMouse ? barWindow.hoverWash : "transparent"))
                  Behavior on color { ColorAnimation { duration: Style.duration(130) } }
                }

                UiIcon {
                  anchors.centerIn: parent
                  name: "search"
                  width: root.compact ? 15 : 16
                  height: root.compact ? 15 : 16
                  color: (searchMouse.containsMouse || appFinder.open) ? root.accent : Util.alpha(root.foreground, 0.88)
                  scale: searchMouse.pressed ? 0.92 : (searchMouse.containsMouse ? 1.08 : 1.0)
                  Behavior on scale { NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
                }

                MouseArea {
                  id: searchMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  acceptedButtons: Qt.LeftButton | Qt.RightButton
                  onEntered: root.showTooltip(searchButton, strings.t("search.tooltip"))
                  onExited: root.hideTooltip(searchButton)
                  onClicked: function(mouse) {
                    root.hideTooltip(searchButton)
                    barWindow.pulseHoldOpen(1500)
                    if (mouse.button === Qt.RightButton) {
                      var pt = searchButton.mapToItem(barFrame, searchButton.width / 2, 0)
                      barWindow.openTaskbarContextMenu(pt.x)
                    } else {
                      if (appFinder.open) appFinder.closeFinder()
                      else appFinder.showFinder()
                    }
                  }
                }
              }

              // Subtle hairline divider between launcher and apps
              Rectangle {
                visible: root.appItems.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 16
                color: barWindow.dividerColor
              }

              // --- PINNED & RUNNING APPS (Pure Fluent 2 Craftsmanship — ZERO Ugly Glowing Borders!) ---
              Repeater {
                model: root.appItems

                delegate: Item {
                  id: appSlot
                  required property var modelData
                  required property int index

                  readonly property bool isRunning: modelData.windows.length > 0
                  readonly property bool isActive: modelData.hasActive === true
                  readonly property bool isMinimized: modelData.allMinimized === true
                  readonly property int windowCount: modelData.windows.length
                  readonly property bool isLaunching: root.launchingKeys[modelData.key] !== undefined
                  readonly property string appName: root.appNameFor(modelData)
                  readonly property string iconSource: root.iconPathFor(modelData)

                  width: root.compact ? 38 : 40
                  height: mainCluster.height

                  // Quiet Fluent 2 tile wash — NO boxy glowing outline!
                  Rectangle {
                    id: tileBg
                    anchors.fill: parent
                    radius: root.floating ? 10 : 7
                    color: appMouse.pressed
                      ? barWindow.pressedWash
                      : (appSlot.isActive
                        ? barWindow.activeWash
                        : (appMouse.containsMouse ? barWindow.hoverWash : "transparent"))
                    Behavior on color { ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }
                  }

                  // Crisp 24x24 app icon with authentic macOS Tahoe Dock spring hover lift
                  Item {
                    id: iconBox
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: appMouse.containsMouse ? -4 : -2
                    width: root.compact ? 22 : 24
                    height: root.compact ? 22 : 24
                    scale: appMouse.pressed ? 0.90 : (appMouse.containsMouse ? 1.14 : 1.0)
                    opacity: appSlot.isMinimized ? 0.58 : 1.0

                    Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                    Behavior on scale { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Style.duration(150) } }

                    transform: Translate { id: launchBounce; y: 0 }

                    SequentialAnimation {
                      running: appSlot.isLaunching
                      loops: Animation.Infinite
                      onRunningChanged: if (!running) launchBounce.y = 0
                      NumberAnimation { target: launchBounce; property: "y"; to: -4; duration: Style.duration(260); easing.type: Easing.OutCubic }
                      NumberAnimation { target: launchBounce; property: "y"; to: 0; duration: Style.duration(260); easing.type: Easing.InOutCubic }
                    }

                    Image {
                      id: appIconImg
                      anchors.fill: parent
                      source: appSlot.iconSource
                      sourceSize.width: 64
                      sourceSize.height: 64
                      smooth: true
                      mipmap: true
                      visible: status === Image.Ready
                    }

                    Rectangle {
                      anchors.fill: parent
                      radius: 6
                      visible: appIconImg.status !== Image.Ready
                      color: Util.alpha(root.accent, 0.22)

                      Text {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: Model.monogram(appSlot.appName, appSlot.modelData.key)
                        color: root.foreground
                        font.family: root.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                      }
                    }
                  }

                  // Subtle stacked-window count dot
                  Rectangle {
                    visible: appSlot.windowCount > 1
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 3
                    anchors.rightMargin: 3
                    width: 13
                    height: 13
                    radius: 6.5
                    color: appSlot.isActive ? root.accent : Util.alpha(root.background, 0.82)

                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(Math.min(9, appSlot.windowCount))
                      color: appSlot.isActive ? Commons.Color.background : root.foreground
                      font.family: root.fontFamily
                      font.pixelSize: 8
                      font.bold: true
                    }
                  }

                  // Razor-crisp Windows 11 Indicator Pill (ZERO muddy glow box!)
                  Rectangle {
                    id: indicatorPill
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 3
                    height: 2.5
                    radius: 1.25
                    width: !appSlot.isRunning ? 0
                      : (appSlot.isActive ? 16 : (appSlot.isMinimized ? 4 : 6))
                    opacity: appSlot.isRunning ? (appSlot.isMinimized ? 0.50 : 1.0) : 0.0
                    color: appSlot.isActive ? root.accent : Util.alpha(root.foreground, 0.55)

                    Behavior on width { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
                    Behavior on opacity { NumberAnimation { duration: Style.duration(150) } }
                    Behavior on color { ColorAnimation { duration: Style.duration(150) } }
                  }

                  WheelHandler {
                    enabled: appSlot.windowCount > 1
                    onWheel: function(event) {
                      var wins = appSlot.modelData.windows || []
                      if (wins.length < 2) return
                      var cur = -1
                      for (var i = 0; i < wins.length; i++) {
                        if (wins[i].activated) { cur = i; break }
                      }
                      var delta = event.angleDelta.y > 0 ? -1 : 1
                      var next = (cur < 0) ? 0 : (cur + delta + wins.length) % wins.length
                      root.focusWindow(wins[next])
                    }
                  }

                  MouseArea {
                    id: appMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onEntered: {
                      if (appSlot.isRunning && !contextMenu.open && !appFinder.open) {
                        root.hideTooltip(appSlot)
                        barWindow.hoveredAppSlot = true
                        previewCloseTimer.stop()
                        var pt = appSlot.mapToItem(barFrame, appSlot.width / 2, 0)
                        barWindow.pendingPreviewKey = appSlot.modelData.key
                        barWindow.pendingPreviewX = pt.x + barFrame.x
                        if (windowPreview.open) {
                          previewOpenTimer.stop()
                          windowPreview.showFor(barWindow.pendingPreviewKey, barWindow.pendingPreviewX, barFrame.y - 4)
                        } else {
                          previewOpenTimer.restart()
                        }
                      } else {
                        previewOpenTimer.stop()
                        if (windowPreview.open) previewCloseTimer.restart()
                        root.showTooltip(appSlot, appSlot.appName)
                      }
                    }
                    onExited: {
                      root.hideTooltip(appSlot)
                      barWindow.hoveredAppSlot = false
                      previewOpenTimer.stop()
                      if (windowPreview.open) previewCloseTimer.restart()
                    }
                    onClicked: function(mouse) {
                      root.hideTooltip(appSlot)
                      previewOpenTimer.stop()
                      windowPreview.close()
                      barWindow.pulseHoldOpen(1500)
                      if (mouse.button === Qt.RightButton) {
                        var pt = appSlot.mapToItem(barFrame, appSlot.width / 2, 0)
                        barWindow.openAppContextMenu(appSlot.modelData, pt.x)
                      } else if (mouse.button === Qt.MiddleButton || (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ShiftModifier))) {
                        root.launchApp(appSlot.modelData.key)
                      } else {
                        root.activateAppItem(appSlot.modelData)
                      }
                    }
                  }
                }
              }

              // Inline Workspaces when Left-aligned (also monitor-aware & boxless!)
              Rectangle {
                visible: root.alignment === "left" && root.showWorkspaces
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 16
                color: barWindow.dividerColor
              }

              Row {
                visible: root.alignment === "left" && root.showWorkspaces
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2

                Repeater {
                  model: barWindow.workspaceSlots
                  delegate: Item {
                    required property int modelData
                    readonly property bool isAct: barWindow.activeSlot === modelData
                    width: isAct ? 24 : 20
                    height: 28
                    Behavior on width { NumberAnimation { duration: Style.duration(150) } }

                    Rectangle {
                      anchors.fill: parent
                      radius: 6
                      color: isAct ? barWindow.activeWash : (ilMouse.containsMouse ? barWindow.hoverWash : "transparent")
                    }
                    Text {
                      anchors.centerIn: parent
                      textFormat: Text.PlainText
                      text: String(modelData)
                      color: isAct ? root.foreground : Util.alpha(root.foreground, 0.55)
                      font.family: root.fontFamily
                      font.pixelSize: 10
                      font.bold: isAct
                    }
                    MouseArea {
                      id: ilMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.focusWorkspaceOnMonitor(modelData, barWindow.monitorName)
                        barWindow.pulseHoldOpen(1500)
                      }
                    }
                  }
                }
              }
            }
          }
        }

        // ------------------------------------------------------------------ RIGHT ZONE (Clean Boxless Tray, Quick Settings, Clock, Show Desktop)
        Row {
          id: rightZone
          anchors.right: parent.right
          anchors.rightMargin: 8
          anchors.verticalCenter: parent.verticalCenter
          spacing: 6

          Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            HostedWidget {
              anchors.verticalCenter: parent.verticalCenter
              widgetId: "omarchy.tray"
              fixedEdge: "end"
            }

            HostedWidget {
              anchors.verticalCenter: parent.verticalCenter
              widgetId: "omarchy.indicators"
              fixedEdge: "end"
            }

            HostedWidget {
              anchors.verticalCenter: parent.verticalCenter
              widgetId: "omarchy.agents"
              fixedEdge: "end"
            }
          }

          // Quick Settings cluster (transparent at rest, soft wash on hover — ZERO double-glass box!)
          // Left-clicking Bluetooth, Network, Sound, or Battery opens Winmarchy's custom glass Control Center.
          Rectangle {
            id: quickSettingsPill
            anchors.verticalCenter: parent.verticalCenter
            height: 34
            width: quickSettingsRow.implicitWidth > 0 ? quickSettingsRow.implicitWidth + 10 : 0
            opacity: quickSettingsRow.implicitWidth > 0 ? 1 : 0
            radius: 8
            color: (qsHover.hovered || taskbarControlCenter.open) ? barWindow.hoverWash : "transparent"
            Behavior on color { ColorAnimation { duration: Style.duration(140) } }

            HoverHandler { id: qsHover }

            Row {
              id: quickSettingsRow
              anchors.centerIn: parent
              spacing: 2

              HostedWidget { anchors.verticalCenter: parent.verticalCenter; widgetId: "omarchy.bluetooth"; fixedEdge: "end" }
              HostedWidget { anchors.verticalCenter: parent.verticalCenter; widgetId: "omarchy.network"; fixedEdge: "end" }
              HostedWidget { anchors.verticalCenter: parent.verticalCenter; widgetId: "omarchy.audio"; fixedEdge: "end" }
              HostedWidget { anchors.verticalCenter: parent.verticalCenter; widgetId: "omarchy.power"; fixedEdge: "end" }
            }

            MouseArea {
              anchors.fill: parent
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              cursorShape: Qt.PointingHandCursor
              onClicked: function(mouse) {
                if (mouse.button === Qt.RightButton) {
                  var rpt = quickSettingsPill.mapToItem(barFrame, 0, 0)
                  barWindow.openTaskbarContextMenu(rpt.x)
                  return
                }
                barWindow.toggleTaskbarControlCenter()
              }
            }
          }

          Rectangle {
            visible: quickSettingsRow.implicitWidth > 0 && clockHost.hasContent
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 14
            color: barWindow.dividerColor
          }

          // Clean Clock trigger (transparent at rest, soft wash on hover — opens full Calendar!)
          Rectangle {
            id: clockPill
            anchors.verticalCenter: parent.verticalCenter
            height: 34
            width: clockHost.hasContent ? clockHost.implicitWidth + 10 : 0
            opacity: clockHost.hasContent ? 1 : 0
            radius: 8
            color: clockHover.hovered ? barWindow.hoverWash : "transparent"
            Behavior on color { ColorAnimation { duration: Style.duration(140) } }

            HoverHandler { id: clockHover }

            HostedWidget {
              id: clockHost
              anchors.centerIn: parent
              widgetId: "omarchy.clock"
              fixedEdge: "end"
              widgetSettings: ({
                id: "omarchy.clock",
                format: "HH:mm  ddd d MMM",
                formatAlt: "h:mm AP  dd/MM/yyyy"
              })
            }
          }

          // Classic Windows Show Desktop far-right edge sliver
          Item {
            id: desktopSliver
            anchors.verticalCenter: parent.verticalCenter
            width: 10
            height: 30

            Rectangle {
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              width: 1
              height: 14
              color: desktopMouse.containsMouse ? root.accent : barWindow.dividerColor
              Behavior on color { ColorAnimation { duration: Style.duration(140) } }
            }

            Rectangle {
              anchors.fill: parent
              anchors.leftMargin: 3
              radius: 4
              color: desktopMouse.pressed
                ? barWindow.pressedWash
                : (desktopMouse.containsMouse ? barWindow.hoverWash : "transparent")
              Behavior on color { ColorAnimation { duration: Style.duration(120) } }
            }

            MouseArea {
              id: desktopMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              acceptedButtons: Qt.LeftButton | Qt.RightButton
              onEntered: root.showTooltip(desktopSliver, strings.t("desktop.tooltip"))
              onExited: root.hideTooltip(desktopSliver)
              onClicked: function(mouse) {
                root.hideTooltip(desktopSliver)
                if (mouse.button === Qt.RightButton) {
                  var pt = desktopSliver.mapToItem(barFrame, 0, 0)
                  barWindow.openTaskbarContextMenu(pt.x)
                } else {
                  root.toggleShowDesktop()
                }
              }
            }
          }
        }
      }

      // ------------------------------------------------------------------ Context Menu Builders
      function openTaskbarContextMenu(localX) {
        previewOpenTimer.stop()
        windowPreview.close()
        if (root.activePopout && typeof root.activePopout.close === "function") root.activePopout.close()
        contextMenu.present(localX + barFrame.x, barFrame.y - 6, 276, [
          { kind: "header", label: "APPEARANCE" },
          {
            kind: "segmented",
            options: [
              { label: "Glass", selected: root.surfaceMode === "glass", onTriggered: function() { root.updateSetting({ surfaceMode: "glass" }); barWindow.openTaskbarContextMenu(localX) } },
              { label: "Blur", selected: root.surfaceMode === "blurred", onTriggered: function() { root.updateSetting({ surfaceMode: "blurred" }); barWindow.openTaskbarContextMenu(localX) } },
              { label: "Clear", selected: root.surfaceMode === "clear", onTriggered: function() { root.updateSetting({ surfaceMode: "clear" }); barWindow.openTaskbarContextMenu(localX) } },
              { label: "Solid", selected: root.surfaceMode === "opaque", onTriggered: function() { root.updateSetting({ surfaceMode: "opaque" }); barWindow.openTaskbarContextMenu(localX) } }
            ]
          },
          { kind: "header", label: strings.t("menu.visibility") },
          {
            kind: "segmented",
            options: [
              { label: "Locked", selected: root.hideMode === "locked", onTriggered: function() { root.updateSetting({ hideMode: "locked" }); barWindow.openTaskbarContextMenu(localX) } },
              { label: "Auto-Hide", selected: root.hideMode === "autohide", onTriggered: function() { root.updateSetting({ hideMode: "autohide" }); barWindow.pulseHoldOpen(1800); barWindow.openTaskbarContextMenu(localX) } },
              { label: "Smart", selected: root.hideMode === "smarthide", onTriggered: function() { root.updateSetting({ hideMode: "smarthide" }); barWindow.pulseHoldOpen(1800); barWindow.openTaskbarContextMenu(localX) } }
            ]
          },
          { kind: "separator" },
          { kind: "header", label: strings.t("menu.layout") },
          { kind: "toggle", icon: "\u{F0260}", label: strings.t("menu.layout.center"), checked: root.alignment === "center", keepOpen: true, onTriggered: function() { root.updateSetting({ alignment: root.alignment === "center" ? "left" : "center" }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "toggle", icon: "\u{F018D}", label: strings.t("menu.layout.floating"), checked: root.floating, keepOpen: true, onTriggered: function() { root.updateSetting({ floating: !root.floating }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "toggle", icon: "\u{F0046}", label: strings.t("menu.layout.compact"), checked: root.compact, keepOpen: true, onTriggered: function() { root.updateSetting({ compact: !root.compact }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "toggle", icon: "\u{F056E}", label: strings.t("menu.layout.workspaces"), checked: root.showWorkspaces, keepOpen: true, onTriggered: function() { root.updateSetting({ showWorkspaces: !root.showWorkspaces }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "toggle", icon: "\u{F04C5}", label: strings.t("menu.layout.topbar"), checked: root.showTopBar, keepOpen: true, onTriggered: function() { root.updateSetting({ showTopBar: !root.showTopBar }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "toggle", icon: "\u{F056E}", label: strings.t("menu.layout.desktopWidgets"), checked: root.showDesktopWidgets, keepOpen: true, onTriggered: function() { root.updateSetting({ showDesktopWidgets: !root.showDesktopWidgets }); barWindow.openTaskbarContextMenu(localX) } },
          { kind: "separator" },
          { kind: "header", label: strings.t("menu.actions") },
          { kind: "action", icon: "\u{F04C5}", label: strings.t("menu.action.taskmgr"), onTriggered: function() { root.run("omarchy-launch-or-focus-tui btop") } },
          { kind: "action", icon: "\u{F0379}", label: strings.t("menu.action.desktop"), onTriggered: function() { root.toggleShowDesktop() } },
          { kind: "action", icon: "\u{F02E9}", label: strings.t("menu.action.wallpaper"), onTriggered: function() { root.openOmarchyMenu("background") } },
          { kind: "action", icon: "\u{F03D8}", label: strings.t("menu.action.theme"), onTriggered: function() { root.openOmarchyMenu("theme") } },
          { kind: "action", icon: "\u{F0493}", label: strings.t("menu.action.settings"), onTriggered: function() { root.openOmarchyMenu("root") } },
          { kind: "action", icon: "\u{F0450}", label: strings.t("menu.action.reload"), onTriggered: function() { root.run("hyprctl reload") } }
        ], true)
      }

      function openDesktopContextMenu(screenX, screenY) {
        previewOpenTimer.stop()
        windowPreview.close()
        if (root.activePopout && typeof root.activePopout.close === "function") root.activePopout.close()
        var screenH = barWindow.screen ? barWindow.screen.height : 720
        var relY = screenY - (screenH - barWindow.height)
        contextMenu.present(screenX, relY, 266, [
          { kind: "header", label: strings.t("desktop.title") },
          { kind: "action", icon: "\u{F0349}", label: strings.t("desktop.finder"), onTriggered: function() { barWindow.pulseHoldOpen(1800); appFinder.showFinder() } },
          { kind: "action", icon: "\u{F018D}", label: strings.t("desktop.terminal"), onTriggered: function() { root.run("omarchy-launch-terminal") } },
          { kind: "action", icon: "\u{F024B}", label: strings.t("desktop.files"), onTriggered: function() { root.run("omarchy-launch-files") } },
          { kind: "separator" },
          { kind: "header", label: "APPEARANCE" },
          {
            kind: "segmented",
            options: [
              { label: "Glass", selected: root.surfaceMode === "glass", onTriggered: function() { root.updateSetting({ surfaceMode: "glass" }); barWindow.openDesktopContextMenu(screenX, screenY) } },
              { label: "Blur", selected: root.surfaceMode === "blurred", onTriggered: function() { root.updateSetting({ surfaceMode: "blurred" }); barWindow.openDesktopContextMenu(screenX, screenY) } },
              { label: "Clear", selected: root.surfaceMode === "clear", onTriggered: function() { root.updateSetting({ surfaceMode: "clear" }); barWindow.openDesktopContextMenu(screenX, screenY) } },
              { label: "Solid", selected: root.surfaceMode === "opaque", onTriggered: function() { root.updateSetting({ surfaceMode: "opaque" }); barWindow.openDesktopContextMenu(screenX, screenY) } }
            ]
          },
          { kind: "toggle", icon: "\u{F056E}", label: strings.t("desktop.widgets"), checked: root.showDesktopWidgets, keepOpen: true, onTriggered: function() { root.updateSetting({ showDesktopWidgets: !root.showDesktopWidgets }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "toggle", icon: "\u{F0954}", label: "Clock Widget", checked: root.showClockWidget, keepOpen: true, onTriggered: function() { root.updateSetting({ showClockWidget: !root.showClockWidget }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "toggle", icon: "\u{F035B}", label: "System Monitor Widget", checked: root.showMetricsWidget, keepOpen: true, onTriggered: function() { root.updateSetting({ showMetricsWidget: !root.showMetricsWidget }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "toggle", icon: "\u{F03E4}", label: "Now Playing Widget", checked: root.showMediaWidget, keepOpen: true, onTriggered: function() { root.updateSetting({ showMediaWidget: !root.showMediaWidget }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "toggle", icon: "\u{F00ED}", label: "Calendar Widget", checked: root.showCalendarWidget, keepOpen: true, onTriggered: function() { root.updateSetting({ showCalendarWidget: !root.showCalendarWidget }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "action", icon: "\u{F0450}", label: "Reset Widget Positions", onTriggered: function() { root.resetWidgetPositions() } },
          { kind: "toggle", icon: "\u{F04C5}", label: strings.t("desktop.topbar"), checked: root.showTopBar, keepOpen: true, onTriggered: function() { root.updateSetting({ showTopBar: !root.showTopBar }); barWindow.openDesktopContextMenu(screenX, screenY) } },
          { kind: "separator" },
          { kind: "action", icon: "\u{F02E9}", label: strings.t("desktop.personalize"), onTriggered: function() { root.openOmarchyMenu("background") } },
          { kind: "action", icon: "\u{F03D8}", label: strings.t("desktop.theme"), onTriggered: function() { root.openOmarchyMenu("theme") } },
          { kind: "action", icon: "\u{F04C5}", label: strings.t("desktop.taskmgr"), onTriggered: function() { root.run("omarchy-launch-or-focus-tui btop") } },
          { kind: "action", icon: "\u{F0379}", label: strings.t("desktop.showDesktop"), onTriggered: function() { root.toggleShowDesktop() } },
          { kind: "action", icon: "\u{F0450}", label: strings.t("desktop.refresh"), onTriggered: function() { root.run("hyprctl reload") } }
        ], false)
      }

      function openPowerUserMenu(localX) {
        previewOpenTimer.stop()
        windowPreview.close()
        if (root.activePopout && typeof root.activePopout.close === "function") root.activePopout.close()
        contextMenu.present(localX + barFrame.x, barFrame.y - 6, 236, [
          { kind: "header", label: strings.t("power.title") },
          { kind: "action", icon: "\u{F018D}", label: strings.t("power.terminal"), onTriggered: function() { root.run("omarchy-launch-terminal") } },
          { kind: "action", icon: "\u{F024B}", label: strings.t("power.files"), onTriggered: function() { root.run("omarchy-launch-files") } },
          { kind: "action", icon: "\u{F059F}", label: strings.t("power.browser"), onTriggered: function() { root.run("omarchy-launch-browser") } },
          { kind: "action", icon: "\u{F04C5}", label: strings.t("power.taskmgr"), onTriggered: function() { root.run("omarchy-launch-or-focus-tui btop") } },
          { kind: "separator" },
          { kind: "action", icon: "\u{F014C}", label: strings.t("power.clipboard"), onTriggered: function() { root.run("omarchy-menu-clipboard") } },
          { kind: "action", icon: "\u{F01F5}", label: strings.t("power.emojis"), onTriggered: function() { root.run("omarchy-menu-emoji") } },
          { kind: "action", icon: "\u{F03D8}", label: strings.t("power.theme"), onTriggered: function() { root.openOmarchyMenu("theme") } },
          { kind: "action", icon: "\u{F02E9}", label: strings.t("power.wallpaper"), onTriggered: function() { root.openOmarchyMenu("background") } },
          { kind: "separator" },
          { kind: "action", icon: "\u{F033E}", label: strings.t("power.lock"), onTriggered: function() { root.run("omarchy-lock-screen") } },
          { kind: "action", icon: "\u{F0425}", label: strings.t("power.system"), danger: true, onTriggered: function() { root.openOmarchyMenu("system") } }
        ], true)
      }

      function openAppContextMenu(appItem, localX) {
        if (!appItem) return
        previewOpenTimer.stop()
        windowPreview.close()
        if (root.activePopout && typeof root.activePopout.close === "function") root.activePopout.close()

        var list = []
        var appTitle = root.appNameFor(appItem).toUpperCase()
        list.push({ kind: "header", label: appTitle })

        var wins = appItem.windows || []
        if (wins.length > 0) {
          for (var i = 0; i < Math.min(wins.length, 6); i++) {
            (function(w) {
              list.push({
                kind: "action",
                icon: w.minimized ? "\u{F05B0}" : (w.activated ? "\u{F012C}" : "\u{F05AF}"),
                label: w.title || root.appNameFor(appItem),
                checked: w.activated,
                onTriggered: function() { root.focusWindow(w) }
              })
            })(wins[i])
          }
          list.push({ kind: "separator" })
        }

        list.push({ kind: "action", icon: "\u{F0415}", label: strings.t("app.newWindow"), onTriggered: function() { root.launchApp(appItem.key) } })

        var isPinned = root.pinnedIds.indexOf(appItem.key) >= 0
        list.push({ kind: "action", icon: isPinned ? "\u{F0404}" : "\u{F0403}", label: isPinned ? strings.t("app.unpin") : strings.t("app.pin"), onTriggered: function() { root.togglePin(appItem.key) } })

        if (wins.length === 1) {
          var singleWin = wins[0]
          list.push({
            kind: "action",
            icon: singleWin.minimized ? "\u{F05B2}" : "\u{F05B0}",
            label: singleWin.minimized ? strings.t("app.restore") : strings.t("app.minimize"),
            onTriggered: function() {
              if (singleWin.minimized) root.focusWindow(singleWin)
              else root.minimizeWindow(singleWin)
            }
          })
        }

        if (wins.length > 0) {
          list.push({ kind: "separator" })
          list.push({ kind: "action", icon: "\u{F0156}", label: wins.length > 1 ? strings.t("app.closeAll") : strings.t("app.close"), danger: true, onTriggered: function() { root.closeAllWindows(appItem) } })
        }

        contextMenu.present(localX + barFrame.x, barFrame.y - 6, 248, list, true)
      }

      Timer {
        id: previewOpenTimer
        interval: 220
        repeat: false
        onTriggered: {
          if (!barWindow.hoveredAppSlot || contextMenu.open || appFinder.open) return
          if (barWindow.pendingPreviewKey !== "") {
            windowPreview.showFor(barWindow.pendingPreviewKey, barWindow.pendingPreviewX, barFrame.y - 4)
          }
        }
      }

      Timer {
        id: previewCloseTimer
        interval: 260
        repeat: false
        onTriggered: {
          if (!barWindow.hoveredAppSlot && !windowPreview.hovered) windowPreview.close()
        }
      }

      WindowPreviewPopup {
        id: windowPreview
        anchorWindow: barWindow
        taskbarRoot: root
        surfaceMode: root.surfaceMode
        onHoveredChanged: {
          if (hovered) {
            previewCloseTimer.stop()
            hideGraceTimer.stop()
          } else if (open && !barWindow.hoveredAppSlot) {
            previewCloseTimer.restart()
          }
        }
      }

      ContextMenuPopup {
        id: contextMenu
        anchorWindow: barWindow
        taskbarRoot: root
        surfaceMode: root.surfaceMode
      }

      function toggleTaskbarControlCenter() {
        if (taskbarControlCenter.open) {
          taskbarControlCenter.close()
          return
        }
        barWindow.openTaskbarControlCenter()
      }

      function openTaskbarControlCenter() {
        previewOpenTimer.stop()
        windowPreview.close()
        appFinder.closeFinder()
        contextMenu.close()
        if (root.activePopout && typeof root.activePopout.close === "function") root.activePopout.close()
        barWindow.pulseHoldOpen(1800)
        var pt = quickSettingsPill.mapToItem(barWindow.contentItem, quickSettingsPill.width / 2, 0)
        taskbarControlCenter.showCenter(pt.x, barFrame.y - 6)
      }

      AppFinderPopup {
        id: appFinder
        anchorWindow: barWindow
        taskbarRoot: root
        surfaceMode: root.surfaceMode
      }

      ControlCenterPopup {
        id: taskbarControlCenter
        anchorWindow: barWindow
        taskbarRoot: root
        surfaceMode: root.surfaceMode
        openUpward: true
      }

      function isActiveIpcScreen() {
        var mon = Hyprland.focusedMonitor
        return !mon || !barWindow.screen || String(mon.name || "") === String(barWindow.screen.name || "")
      }

      Connections {
        target: root
        function onIpcToggleFinder() {
          if (!barWindow.isActiveIpcScreen()) return
          if (appFinder.open) appFinder.closeFinder()
          else {
            taskbarControlCenter.close()
            barWindow.pulseHoldOpen(1800)
            appFinder.showFinder()
          }
        }
        function onIpcOpenFinder() {
          if (!barWindow.isActiveIpcScreen()) return
          taskbarControlCenter.close()
          barWindow.pulseHoldOpen(1800)
          appFinder.showFinder()
        }
        function onIpcCloseFinder() {
          appFinder.closeFinder()
        }
        function onIpcToggleControlCenter() {
          if (!barWindow.isActiveIpcScreen()) return
          barWindow.toggleTaskbarControlCenter()
        }
        function onIpcOpenControlCenter() {
          if (!barWindow.isActiveIpcScreen()) return
          barWindow.openTaskbarControlCenter()
        }
        function onIpcCloseControlCenter() {
          taskbarControlCenter.close()
        }
      }

      TopNavbar {
        screen: barWindow.screen
        taskbarRoot: root
        metrics: sysMetrics
      }

      DesktopLayer {
        screen: barWindow.screen
        taskbarRoot: root
        metrics: sysMetrics
        openDesktopMenuFn: function(sx, sy) {
          barWindow.openDesktopContextMenu(sx, sy)
        }
      }

      Connections {
        target: root
        function onTooltipTargetChanged() {
          if (tooltipPopup.visible) Qt.callLater(function() { tooltipPopup.anchor.updateAnchor() })
        }
        function onTooltipTextChanged() {
          if (tooltipPopup.visible) Qt.callLater(function() { tooltipPopup.anchor.updateAnchor() })
        }
      }

      // ------------------------------------------------------------------ Floating Tooltip Popup
      PopupWindow {
        id: tooltipPopup
        visible: root.tooltipShown && root.tooltipTarget !== null && root.tooltipText !== "" && root.targetBelongsToWindow(root.tooltipTarget, barWindow)
        color: "transparent"
        implicitWidth: Math.ceil(tooltipBg.implicitWidth) + 8
        implicitHeight: Math.ceil(tooltipBg.implicitHeight) + 8

        anchor {
          window: barWindow
          adjustment: PopupAdjustment.Slide
          edges: Edges.Top | Edges.Left
          gravity: Edges.Bottom | Edges.Right
          onAnchoring: {
            if (!root.tooltipTarget) return
            var pt = barWindow.contentItem.mapFromItem(root.tooltipTarget, root.tooltipTarget.width / 2, 0)
            var x = Math.round(pt.x - tooltipPopup.implicitWidth / 2)
            x = Math.max(6, Math.min(barWindow.width - tooltipPopup.implicitWidth - 6, x))
            tooltipPopup.anchor.rect.x = x
            tooltipPopup.anchor.rect.y = Math.round(barFrame.y - tooltipPopup.implicitHeight - 4)
          }
        }

        Rectangle {
          id: tooltipBg
          anchors.centerIn: parent
          implicitWidth: tipLabel.implicitWidth + 18
          implicitHeight: tipLabel.implicitHeight + 10
          radius: 8
          color: Util.alpha(Commons.Color.tooltip.background, 0.92)
          border.width: 1
          border.color: Util.alpha(Commons.Color.tooltip.text, 0.14)

          Text {
            id: tipLabel
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: root.tooltipText
            color: Commons.Color.tooltip.text
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }
        }
      }
    }
  }
}
