import QtQuick
import QtQml
import Quickshell
import Quickshell.Io
import qs.Commons as Commons

// Singleton service for ferllon.lock-keys.
// Tracks Caps Lock and Num Lock across all keyboards by reading Linux sysfs
// LED brightness files directly (zero subprocesses during steady state), with
// an automatic hyprctl fallback for keyboards/VMs without sysfs LEDs.
// Emits Omarchy's native OSD when either lock key changes state.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool capsLock: false
  property bool numLock: false
  property bool ready: false

  // Settings mirrored from this widget's entry in shell.json.
  property bool showOsd: true
  property int osdDuration: 1200
  property bool showCaps: true
  property bool showNum: true

  property var capsLedPaths: []
  property var numLedPaths: []
  property bool usingHyprctlFallback: false
  property bool discoveryDone: false

  readonly property int discoverTimeoutMs: 2500
  readonly property int hyprTimeoutMs: 2500
  readonly property int maxDiscoverBytes: 16384
  readonly property int maxDiscoverEntries: 64
  readonly property int maxHyprBytes: 262144

  property string discoverBuffer: ""
  property int discoverBytes: 0
  property bool discoverAborted: false
  property int rediscoverFailures: 0

  property string hyprBuffer: ""
  property int hyprBytes: 0
  property bool hyprAborted: false

  readonly property string pluginId: root.manifest && root.manifest.id ? String(root.manifest.id) : "ferllon.lock-keys"
  readonly property string shellJsonPath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/omarchy/shell.json"

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function clampDuration(value) {
    var n = Number(value)
    if (!isFinite(n)) return 1200
    return Math.max(400, Math.min(4000, Math.round(n)))
  }

  function parseSettings(raw) {
    if (!raw) return
    try {
      var config = JSON.parse(raw)
      var layout = config && config.bar && config.bar.layout ? config.bar.layout : {}
      var entry = null
      for (var section in layout) {
        var list = Array.isArray(layout[section]) ? layout[section] : []
        for (var i = 0; i < list.length; i++) {
          if (list[i] && list[i].id === root.pluginId) {
            entry = list[i]
            break
          }
        }
        if (entry) break
      }
      if (!entry) return
      root.showOsd = entry.showOsd === undefined ? true : entry.showOsd === true
      root.osdDuration = clampDuration(entry.osdDuration === undefined ? 1200 : entry.osdDuration)
      root.showCaps = entry.showCaps === undefined ? true : entry.showCaps === true
      root.showNum = entry.showNum === undefined ? true : entry.showNum === true
    } catch (e) {
      // Ignore transient partial writes while shell.json is being updated.
    }
  }

  function discoverLeds() {
    if (discoverProc.running) return
    discoverBuffer = ""
    discoverBytes = 0
    discoverAborted = false
    discoverWatchdog.restart()
    discoverProc.running = true
  }

  function scheduleRediscover(isFailure) {
    if (isFailure === true) {
      rediscoverFailures = Math.min(6, rediscoverFailures + 1)
      rediscoverTimer.interval = Math.min(60000, 1500 * Math.pow(2, rediscoverFailures - 1))
    } else {
      rediscoverTimer.interval = 1500
    }
    if (!rediscoverTimer.running) rediscoverTimer.start()
  }

  function applyState(nextCaps, nextNum) {
    var prevCaps = root.capsLock
    var prevNum = root.numLock
    var wasReady = root.ready

    root.capsLock = nextCaps
    root.numLock = nextNum
    root.ready = true

    if (!wasReady || !root.showOsd) return

    if (nextCaps !== prevCaps && root.showCaps) {
      showOsdAlert("󰪛", nextCaps ? strings.t("osd.capsOn") : strings.t("osd.capsOff"))
    } else if (nextNum !== prevNum && root.showNum) {
      showOsdAlert("󰎠", nextNum ? strings.t("osd.numOn") : strings.t("osd.numOff"))
    }
  }

  function showOsdAlert(icon, message) {
    if (!message) return
    if (osdProc.running) osdProc.running = false
    osdProc.command = [
      "omarchy-osd",
      "-i", String(icon),
      "-m", String(message),
      "-d", String(root.osdDuration)
    ]
    osdProc.running = true
  }

  function sampleSysfsLeds() {
    var capsOn = false
    for (var i = 0; i < capsReaders.count; i++) {
      var cItem = capsReaders.objectAt(i)
      if (!cItem) continue
      cItem.reload()
      if (Number(cItem.text().trim()) > 0) capsOn = true
    }

    var numOn = false
    for (var j = 0; j < numReaders.count; j++) {
      var nItem = numReaders.objectAt(j)
      if (!nItem) continue
      nItem.reload()
      if (Number(nItem.text().trim()) > 0) numOn = true
    }

    applyState(capsOn, numOn)
  }

  function sampleHyprctl() {
    if (hyprDevicesProc.running) return
    hyprBuffer = ""
    hyprBytes = 0
    hyprAborted = false
    hyprWatchdog.restart()
    hyprDevicesProc.running = true
  }

  FileView {
    id: settingsFile
    path: root.shellJsonPath
    watchChanges: true
    blockLoading: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.parseSettings(text())
  }

  Instantiator {
    id: capsReaders
    model: root.capsLedPaths
    delegate: FileView {
      required property string modelData
      path: modelData
      blockAllReads: true
      printErrors: false
      onLoadFailed: root.scheduleRediscover()
    }
  }

  Instantiator {
    id: numReaders
    model: root.numLedPaths
    delegate: FileView {
      required property string modelData
      path: modelData
      blockAllReads: true
      printErrors: false
      onLoadFailed: root.scheduleRediscover()
    }
  }

  Process {
    id: discoverProc
    command: ["timeout", "-k", "1s", "2s", "find", "/sys/class/leds", "-maxdepth", "1", "(", "-name", "*::capslock", "-o", "-name", "*::numlock", ")"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        if (root.discoverAborted) return
        var text = String(chunk || "")
        root.discoverBytes += text.length
        if (root.discoverBytes > root.maxDiscoverBytes) {
          root.discoverAborted = true
          root.discoverBuffer = ""
          discoverProc.running = false
          return
        }
        root.discoverBuffer += text
      }
    }
    onExited: function(exitCode) {
      discoverWatchdog.stop()
      var aborted = root.discoverAborted
      var raw = root.discoverBuffer
      root.discoverBuffer = ""
      root.discoverBytes = 0
      root.discoverAborted = false

      if (aborted || exitCode !== 0) {
        if (!root.discoveryDone) {
          root.usingHyprctlFallback = (root.capsLedPaths.length === 0 && root.numLedPaths.length === 0)
          root.discoveryDone = true
          if (root.usingHyprctlFallback) root.sampleHyprctl()
        }
        root.scheduleRediscover(true)
        return
      }

      root.rediscoverFailures = 0
      var lines = raw.split("\n")
      var caps = []
      var nums = []
      for (var i = 0; i < lines.length && (caps.length + nums.length) < root.maxDiscoverEntries; i++) {
        var line = lines[i].trim()
        if (!line) continue
        if (line.indexOf("/sys/class/leds/") !== 0) continue
        if (line.endsWith("::capslock")) caps.push(line + "/brightness")
        else if (line.endsWith("::numlock")) nums.push(line + "/brightness")
      }
      caps.sort()
      nums.sort()
      root.capsLedPaths = caps
      root.numLedPaths = nums
      root.usingHyprctlFallback = (caps.length === 0 && nums.length === 0)
      root.discoveryDone = true
      if (root.usingHyprctlFallback) root.sampleHyprctl()
      else root.sampleSysfsLeds()
    }
  }

  Timer {
    id: discoverWatchdog
    interval: root.discoverTimeoutMs
    repeat: false
    onTriggered: {
      if (!discoverProc.running) return
      root.discoverAborted = true
      root.discoverBuffer = ""
      discoverProc.running = false
    }
  }

  Process {
    id: hyprDevicesProc
    command: ["timeout", "-k", "1s", "2s", "hyprctl", "devices", "-j"]
    stdout: SplitParser {
      splitMarker: ""
      onRead: function(chunk) {
        if (root.hyprAborted) return
        var text = String(chunk || "")
        root.hyprBytes += text.length
        if (root.hyprBytes > root.maxHyprBytes) {
          root.hyprAborted = true
          root.hyprBuffer = ""
          hyprDevicesProc.running = false
          return
        }
        root.hyprBuffer += text
      }
    }
    onExited: function(exitCode) {
      hyprWatchdog.stop()
      var aborted = root.hyprAborted
      var raw = root.hyprBuffer
      root.hyprBuffer = ""
      root.hyprBytes = 0
      root.hyprAborted = false

      if (aborted || exitCode !== 0 || !raw) return
      try {
        var data = JSON.parse(raw)
        var keyboards = data && Array.isArray(data.keyboards) ? data.keyboards : []
        var capsOn = false
        var numOn = false
        for (var i = 0; i < keyboards.length; i++) {
          var kb = keyboards[i]
          if (!kb) continue
          if (kb.capsLock === true) capsOn = true
          if (kb.numLock === true) numOn = true
        }
        root.applyState(capsOn, numOn)
      } catch (e) {
        // Ignore malformed/partial hyprctl output.
      }
    }
  }

  Timer {
    id: hyprWatchdog
    interval: root.hyprTimeoutMs
    repeat: false
    onTriggered: {
      if (!hyprDevicesProc.running) return
      root.hyprAborted = true
      root.hyprBuffer = ""
      hyprDevicesProc.running = false
    }
  }

  Process {
    id: osdProc
  }

  Timer {
    id: pollTimer
    interval: root.usingHyprctlFallback ? 400 : 200
    running: root.discoveryDone
    repeat: true
    onTriggered: {
      if (root.usingHyprctlFallback) root.sampleHyprctl()
      else root.sampleSysfsLeds()
    }
  }

  Timer {
    id: rediscoverTimer
    interval: 1500
    repeat: false
    onTriggered: root.discoverLeds()
  }

  Component.onCompleted: {
    parseSettings(settingsFile.text())
    discoverLeds()
  }
}
