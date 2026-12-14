import QtQuick
import Quickshell
import Quickshell.Io
import "TaskbarModel.js" as Model

// Lightweight shared telemetry service reading Linux /proc & /sys stats every 2s.
// Heavy disk/process queries only run when `expanded` is true (telemetry popup open).
Item {
  id: metrics

  property bool active: true
  property bool expanded: false

  property int cpuPercent: 0
  property int ramPercent: 0
  property string ramUsedText: "0.0G"
  property string ramTotalText: "0.0G"
  property int tempCelsius: 0
  property real rxBytesPerSec: 0
  property real txBytesPerSec: 0
  property string rxText: "0K"
  property string txText: "0K"
  property int diskPercent: 0
  property string diskUsedText: "0.0G"
  property string diskTotalText: "0.0G"
  property string uptimeText: "0m"
  property var cpuHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  property var ramHistory: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
  property var topProcesses: []

  property real _prevCpuTotal: 0
  property real _prevCpuIdle: 0
  property real _prevRxBytes: -1
  property real _prevTxBytes: -1
  property real _prevNetTime: 0

  function pushHistory(arr, val) {
    var next = arr.slice(1)
    next.push(Math.max(0, Math.min(100, val)))
    return next
  }

  function refresh() {
    if (!active || pollProc.running) return
    pollProc.running = true
  }

  onExpandedChanged: {
    if (expanded) refresh()
  }

  Timer {
    interval: 2000
    repeat: true
    running: metrics.active
    triggeredOnStart: true
    onTriggered: metrics.refresh()
  }

  Process {
    id: pollProc
    running: false
    command: [
      "bash", "-c",
      "head -n 1 /proc/stat; "
      + "echo '---MEM---'; awk '/MemTotal|MemAvailable/{print $1,$2}' /proc/meminfo; "
      + "echo '---NET---'; awk 'NR>2 && $1 !~ /^lo:/ {rx+=$2; tx+=$10} END {print rx, tx}' /proc/net/dev; "
      + "echo '---TEMP---'; "
      + "t=''; for f in /sys/class/hwmon/hwmon*/temp1_input /sys/class/thermal/thermal_zone*/temp; do "
      + "[ -r \"$f\" ] && v=$(cat \"$f\" 2>/dev/null) && [ \"$v\" -gt 10000 ] 2>/dev/null && t=$v && break; done; echo \"${t:-0}\"; "
      + (metrics.expanded
        ? ("echo '---DISK---'; df -B1 / | awk 'NR==2{print $2,$3}'; "
          + "echo '---UP---'; awk '{print int($1)}' /proc/uptime; "
          + "echo '---PS---'; ps -eo %cpu=,%mem=,comm= --sort=-%cpu | head -n 5")
        : "")
    ]

    stdout: StdioCollector {
      onStreamFinished: metrics.parseOutput(this.text)
    }
  }

  function parseOutput(raw) {
    if (!raw) return
    var lines = String(raw).split("\n")
    var section = "CPU"
    var memTotalKb = 0
    var memAvailKb = 0
    var procs = []
    var sawProcs = false

    for (var i = 0; i < lines.length; i++) {
      var line = lines[i].trim()
      if (!line) continue
      if (line === "---MEM---") { section = "MEM"; continue }
      if (line === "---NET---") { section = "NET"; continue }
      if (line === "---TEMP---") { section = "TEMP"; continue }
      if (line === "---DISK---") { section = "DISK"; continue }
      if (line === "---UP---") { section = "UP"; continue }
      if (line === "---PS---") { section = "PS"; sawProcs = true; continue }

      if (section === "CPU" && line.indexOf("cpu ") === 0) {
        var parts = line.split(/\s+/)
        var total = 0
        for (var c = 1; c < parts.length; c++) total += Number(parts[c]) || 0
        var idle = (Number(parts[4]) || 0) + (Number(parts[5]) || 0)
        if (_prevCpuTotal > 0 && total > _prevCpuTotal) {
          var dTotal = total - _prevCpuTotal
          var dIdle = idle - _prevCpuIdle
          var pct = Math.round(Math.max(0, Math.min(100, ((dTotal - dIdle) / dTotal) * 100)))
          cpuPercent = pct
          cpuHistory = pushHistory(cpuHistory, pct)
        }
        _prevCpuTotal = total
        _prevCpuIdle = idle
      } else if (section === "MEM") {
        var mp = line.split(/\s+/)
        if (mp[0] === "MemTotal:") memTotalKb = Number(mp[1]) || 0
        else if (mp[0] === "MemAvailable:") memAvailKb = Number(mp[1]) || 0
      } else if (section === "NET") {
        var np = line.split(/\s+/)
        var rx = Number(np[0]) || 0
        var tx = Number(np[1]) || 0
        var now = Date.now()
        if (_prevRxBytes >= 0 && now > _prevNetTime) {
          var dt = (now - _prevNetTime) / 1000.0
          rxBytesPerSec = Math.max(0, (rx - _prevRxBytes) / dt)
          txBytesPerSec = Math.max(0, (tx - _prevTxBytes) / dt)
          rxText = Model.formatRate(rxBytesPerSec)
          txText = Model.formatRate(txBytesPerSec)
        }
        _prevRxBytes = rx
        _prevTxBytes = tx
        _prevNetTime = now
      } else if (section === "TEMP") {
        var tv = Number(line) || 0
        tempCelsius = tv > 1000 ? Math.round(tv / 1000) : Math.round(tv)
      } else if (section === "DISK") {
        var dp = line.split(/\s+/)
        var dTotalB = Number(dp[0]) || 0
        var dUsedB = Number(dp[1]) || 0
        if (dTotalB > 0) {
          diskTotalText = Model.formatGiB(dTotalB)
          diskUsedText = Model.formatGiB(dUsedB)
          diskPercent = Math.round((dUsedB / dTotalB) * 100)
        }
      } else if (section === "UP") {
        var secs = Number(line) || 0
        var hrs = Math.floor(secs / 3600)
        var mins = Math.floor((secs % 3600) / 60)
        uptimeText = hrs > 0 ? (hrs + "h " + mins + "m") : (mins + "m")
      } else if (section === "PS") {
        // Numeric columns come first: %cpu %mem comm (comm may contain spaces)
        var m = line.match(/^([0-9.]+)\s+([0-9.]+)\s+(.+)$/)
        if (m) {
          procs.push({
            cpu: m[1],
            mem: m[2],
            name: Model.plainText(m[3], 22)
          })
        }
      }
    }

    if (memTotalKb > 0) {
      var usedKb = Math.max(0, memTotalKb - memAvailKb)
      ramPercent = Math.round((usedKb / memTotalKb) * 100)
      ramUsedText = Model.formatGiB(usedKb * 1024)
      ramTotalText = Model.formatGiB(memTotalKb * 1024)
      ramHistory = pushHistory(ramHistory, ramPercent)
    }
    if (sawProcs) topProcesses = procs
  }
}
