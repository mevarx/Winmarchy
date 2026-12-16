.pragma library

var SURFACE_MODES = ["glass", "blurred", "clear", "opaque"]
var HIDE_MODES = ["locked", "autohide", "smarthide"]
var ALIGNMENTS = ["center", "left"]
var MINIMIZED_WORKSPACE = "special:minimized"

var STAND_INS = [
  { id: "omarchy-terminal", category: "TerminalEmulator" },
  { id: "omarchy-browser", category: "WebBrowser" }
]

function defaultSettings() {
  return {
    surfaceMode: "glass",
    glassOpacity: 0.22,
    glassRefraction: 0.65,
    glassDispersion: 0.48,
    glassBlur: 4.5,
    glassGlow: 0.32,
    glassNoise: 0.025,
    glassPower: 3.2,
    glassCornerLight: 0.65,
    hideMode: "autohide",
    topBarHideMode: "autohide",
    alignment: "center",
    floating: false,
    compact: false,
    showWorkspaces: true,
    showSearch: true,
    showTopBar: true,
    showDesktopWidgets: true,
    showClockWidget: true,
    showMetricsWidget: true,
    showMediaWidget: true,
    showCalendarWidget: true,
    showMetrics: true,
    showMedia: true,
    showTimer: true,
    showNotes: true,
    clockWidgetX: -1,
    clockWidgetY: -1,
    metricsWidgetX: -1,
    metricsWidgetY: -1,
    mediaWidgetX: -1,
    mediaWidgetY: -1,
    calWidgetX: -1,
    calWidgetY: -1,
    pinned: [
      "folio",
      "firefox",
      "omarchy-terminal",
      "plain",
      "btop"
    ]
  }
}

function normalizeCoord(v) {
  var n = Number(v)
  return (isFinite(n) && n >= 0) ? Math.round(n) : -1
}

function clampFloat(v, lo, hi, fallback) {
  var n = Number(v)
  if (!isFinite(n)) return fallback
  return Math.max(lo, Math.min(hi, n))
}

function normalizeSettings(raw) {
  var def = defaultSettings()
  if (!raw || typeof raw !== "object") return def

  var surface = String(raw.surfaceMode || def.surfaceMode).toLowerCase()
  if (SURFACE_MODES.indexOf(surface) === -1) surface = def.surfaceMode

  var hide = String(raw.hideMode || def.hideMode).toLowerCase()
  if (HIDE_MODES.indexOf(hide) === -1) hide = def.hideMode

  var topHide = String(raw.topBarHideMode || def.topBarHideMode).toLowerCase()
  if (topHide !== "locked" && topHide !== "autohide") topHide = def.topBarHideMode

  var align = String(raw.alignment || def.alignment).toLowerCase()
  if (ALIGNMENTS.indexOf(align) === -1) align = def.alignment

  var pinned = []
  var srcPinned = Array.isArray(raw.pinned) ? raw.pinned : def.pinned
  for (var i = 0; i < srcPinned.length; i++) {
    var id = normalizeId(srcPinned[i])
    if (id && pinned.indexOf(id) === -1) pinned.push(id)
  }

  return {
    surfaceMode: surface,
    glassOpacity: clampFloat(raw.glassOpacity, 0.05, 0.72, def.glassOpacity),
    glassRefraction: clampFloat(raw.glassRefraction, 0.0, 1.0, def.glassRefraction),
    glassDispersion: clampFloat(raw.glassDispersion, 0.0, 1.0, def.glassDispersion),
    glassBlur: clampFloat(raw.glassBlur, 0.0, 16.0, def.glassBlur),
    glassGlow: clampFloat(raw.glassGlow, 0.0, 0.60, def.glassGlow),
    glassNoise: clampFloat(raw.glassNoise, 0.0, 0.15, def.glassNoise),
    glassPower: clampFloat(raw.glassPower, 2.0, 5.0, def.glassPower),
    glassCornerLight: clampFloat(raw.glassCornerLight, 0.0, 1.0, def.glassCornerLight),
    hideMode: hide,
    topBarHideMode: topHide,
    alignment: align,
    floating: raw.floating === true,
    compact: raw.compact === true,
    showWorkspaces: raw.showWorkspaces !== false,
    showSearch: raw.showSearch !== false,
    showTopBar: raw.showTopBar !== false,
    showDesktopWidgets: raw.showDesktopWidgets !== false,
    showClockWidget: raw.showClockWidget !== false,
    showMetricsWidget: raw.showMetricsWidget !== false,
    showMediaWidget: raw.showMediaWidget !== false,
    showCalendarWidget: raw.showCalendarWidget !== false,
    showMetrics: raw.showMetrics !== false,
    showMedia: raw.showMedia !== false,
    showTimer: raw.showTimer !== false,
    showNotes: raw.showNotes !== false,
    clockWidgetX: normalizeCoord(raw.clockWidgetX),
    clockWidgetY: normalizeCoord(raw.clockWidgetY),
    metricsWidgetX: normalizeCoord(raw.metricsWidgetX),
    metricsWidgetY: normalizeCoord(raw.metricsWidgetY),
    mediaWidgetX: normalizeCoord(raw.mediaWidgetX),
    mediaWidgetY: normalizeCoord(raw.mediaWidgetY),
    calWidgetX: normalizeCoord(raw.calWidgetX),
    calWidgetY: normalizeCoord(raw.calWidgetY),
    pinned: pinned
  }
}

function normalizeId(value) {
  var id = String(value || "").trim()
  if (id.slice(-8) === ".desktop") id = id.slice(0, -8)
  return id
}

function isMinimizedWorkspace(name) {
  return String(name || "") === MINIMIZED_WORKSPACE
}

function claimingEntryId(appId, entries) {
  var id = String(appId || "")
  if (!id) return ""
  var list = entries || []
  var flag = "--app-id=" + id
  for (var i = 0; i < list.length; i++) {
    var words = String(list[i].execString || "").split(/\s+/)
    if (words.indexOf(flag) >= 0) return list[i].id
  }
  if (id.indexOf("org.omarchy.") !== 0) return ""
  var command = id.slice("org.omarchy.".length)
  for (var j = 0; j < list.length; j++) {
    var program = String((list[j].command || [])[0] || "")
    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command)
      return list[j].id
  }
  return ""
}

function webAppEntryId(appId, entries) {
  var id = String(appId || "")
  var end = id.indexOf("__")
  if (id.indexOf("chrome-") !== 0 || end <= "chrome-".length) return ""
  var host = id.slice(0, end + 2)
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].startupClass || "").indexOf(host) === 0) return list[i].id
  }
  return ""
}

function standInKey(key, categories, pinned) {
  var pins = pinned || []
  if (pins.indexOf(key) >= 0) return key
  for (var i = 0; i < STAND_INS.length; i++) {
    var standIn = STAND_INS[i]
    if (key !== standIn.id && pins.indexOf(standIn.id) >= 0 && (categories || []).indexOf(standIn.category) >= 0)
      return standIn.id
  }
  return key
}

function iconCandidates(entryIcon, key) {
  var out = []
  var icon = String(entryIcon || "").trim()
  if (icon) out.push(icon)
  var id = String(key || "").trim()
  if (id) {
    if (out.indexOf(id) === -1) out.push(id)
    var lower = id.toLowerCase()
    if (out.indexOf(lower) === -1) out.push(lower)
    if (id.indexOf("org.omarchy.") === 0) {
      var suffix = id.slice("org.omarchy.".length)
      if (suffix && out.indexOf(suffix) === -1) out.push(suffix)
      if (out.indexOf("omarchy") === -1) out.push("omarchy")
    }
  }
  return out
}

function buildItems(pinned, windows) {
  var items = []
  var byKey = {}

  for (var i = 0; i < pinned.length; i++) {
    var pk = pinned[i]
    var pinnedItem = {
      key: pk,
      pinned: true,
      windows: [],
      hasActive: false,
      allMinimized: false
    }
    items.push(pinnedItem)
    byKey[pk] = pinnedItem
  }

  for (var j = 0; j < windows.length; j++) {
    var w = windows[j]
    if (!w || !w.key) continue
    if (!w.minimized && !(w.workspaceId >= 1)) continue
    var item = byKey[w.key]
    if (!item) {
      item = {
        key: w.key,
        pinned: false,
        windows: [],
        hasActive: false,
        allMinimized: false
      }
      items.push(item)
      byKey[w.key] = item
    }
    item.windows.push(w)
    if (w.activated) item.hasActive = true
  }

  for (var k = 0; k < items.length; k++) {
    var it = items[k]
    if (it.windows.length > 0) {
      var anyVisible = false
      for (var m = 0; m < it.windows.length; m++) {
        if (!it.windows[m].minimized) {
          anyVisible = true
          break
        }
      }
      it.allMinimized = !anyVisible
    }
  }

  return items
}

function plainText(value, maxLen) {
  var s = String(value || "").replace(/[\r\n\t]+/g, " ").trim()
  if (maxLen && s.length > maxLen) s = s.slice(0, maxLen - 1) + "…"
  return s
}

function monogram(name, fallback) {
  var s = String(name || fallback || "?").trim()
  return s.length > 0 ? s.charAt(0).toUpperCase() : "?"
}

function formatRate(bytesPerSec) {
  var v = Number(bytesPerSec) || 0
  if (v < 1024) return "0K"
  if (v < 1024 * 1024) return Math.round(v / 1024) + "K"
  return (v / (1024 * 1024)).toFixed(1) + "M"
}

function formatGiB(bytes) {
  var v = Number(bytes) || 0
  return (v / (1024 * 1024 * 1024)).toFixed(1) + "G"
}

function matchesCategory(categories, filterKey) {
  if (!filterKey || filterKey === "all") return true
  var cats = Array.isArray(categories) ? categories : []
  var joined = cats.join(" ").toLowerCase()
  if (filterKey === "internet") return joined.indexOf("network") >= 0 || joined.indexOf("webbrowser") >= 0
  if (filterKey === "dev") return joined.indexOf("development") >= 0 || joined.indexOf("terminal") >= 0 || joined.indexOf("ide") >= 0 || joined.indexOf("texteditor") >= 0
  if (filterKey === "media") return joined.indexOf("audiovideo") >= 0 || joined.indexOf("audio") >= 0 || joined.indexOf("video") >= 0 || joined.indexOf("graphics") >= 0
  if (filterKey === "system") return joined.indexOf("system") >= 0 || joined.indexOf("settings") >= 0 || joined.indexOf("monitor") >= 0
  if (filterKey === "tools") return joined.indexOf("utility") >= 0 || joined.indexOf("office") >= 0 || joined.indexOf("accessories") >= 0
  return true
}
