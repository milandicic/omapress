import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons

// Headless bridge between Omarchy's live semantic design tokens and the
// Fcitx Classic UI theme used by the caret-anchored candidate panel.
Item {
  id: root

  property var shell: null
  property var manifest: null

  readonly property string ctlPath: String(
    Qt.resolvedUrl("../bin/omapressctl")).replace(/^file:\/\//, "")

  readonly property color popupBackground: Color.popups.background
  readonly property color popupForeground: Color.popups.text
  readonly property color popupBorder: Color.popups.border
  readonly property color accent: Color.accent
  readonly property int cornerRadius: Style.cornerRadius
  readonly property string fontFamily: Style.font.family
  readonly property int fontSize: Style.font.body
  readonly property int popupPadding: Style.spacing.controlPaddingY

  property bool syncPending: false
  property string lastError: ""

  function hexByte(value) {
    var result = Math.max(0, Math.min(255, Math.round(value * 255)))
      .toString(16)
    return result.length < 2 ? "0" + result : result
  }

  function colorHex(value) {
    return "#" + hexByte(value.r) + hexByte(value.g) + hexByte(value.b)
  }

  function scheduleSync() {
    syncPending = true
    syncTimer.restart()
  }

  function runSync() {
    if (syncProcess.running) {
      syncPending = true
      return
    }

    syncPending = false
    lastError = ""
    syncProcess.command = [
      ctlPath, "sync-theme",
      "--background", colorHex(popupBackground),
      "--foreground", colorHex(popupForeground),
      "--accent", colorHex(accent),
      "--border", colorHex(popupBorder),
      "--radius", String(cornerRadius),
      "--font", fontFamily,
      "--font-size", String(fontSize),
      "--padding", String(popupPadding)
    ]
    syncProcess.running = true
  }

  onPopupBackgroundChanged: scheduleSync()
  onPopupForegroundChanged: scheduleSync()
  onPopupBorderChanged: scheduleSync()
  onAccentChanged: scheduleSync()
  onCornerRadiusChanged: scheduleSync()
  onFontFamilyChanged: scheduleSync()
  onFontSizeChanged: scheduleSync()
  onPopupPaddingChanged: scheduleSync()

  Timer {
    id: syncTimer
    interval: 120
    repeat: false
    onTriggered: root.runSync()
  }

  Process {
    id: syncProcess

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.lastError = String(text || "").trim()
    }

    onExited: function(exitCode) {
      if (exitCode !== 0 && root.lastError === "")
        root.lastError = "Theme synchronization failed"
      if (root.syncPending) Qt.callLater(root.runSync)
    }
  }

  IpcHandler {
    target: "milandicic.omapress"

    function syncTheme(): string {
      root.scheduleSync()
      return "scheduled"
    }

    function status(): string {
      return JSON.stringify({
        syncing: syncProcess.running,
        error: root.lastError,
        font: root.fontFamily,
        radius: root.cornerRadius
      })
    }
  }

  Component.onCompleted: scheduleSync()
}
