import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

Item {
  id: root

  property var shell: null
  property var manifest: null
  property bool closingFromHost: false

  readonly property string pluginId: manifest && manifest.id
    ? String(manifest.id) : "milandicic.omapress"
  readonly property string ctlPath: String(
    Qt.resolvedUrl("../bin/omapressctl")).replace(/^file:\/\//, "")

  property bool enabled: true
  property int holdDelay: 300
  property bool numbersBelow: true
  property bool allowTerminals: false
  property bool addonInstalled: false
  property bool themeReady: false
  property bool busy: false
  property string message: ""

  function open(payloadJson) {
    closingFromHost = false
    window.visible = true
    refresh()
    Qt.callLater(function() { if (window.visible) focusScope.forceActiveFocus() })
  }

  function close() {
    closingFromHost = true
    window.visible = false
    closingFromHost = false
  }

  function requestClose() {
    if (shell && typeof shell.hide === "function") shell.hide(pluginId)
    else window.visible = false
  }

  function refresh() {
    if (!statusProcess.running) statusProcess.running = true
  }

  function applySetting(key, value) {
    if (settingProcess.running) return
    busy = true
    message = ""
    settingProcess.command = [ctlPath, "set", String(key), String(value)]
    settingProcess.running = true
  }

  function syncAppearance() {
    if (themeProcess.running) return
    busy = true
    message = ""
    themeProcess.running = true
  }

  Process {
    id: statusProcess
    command: [root.ctlPath, "status", "--json"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text || "{}"))
          root.enabled = data.enabled === true
          root.holdDelay = Number(data.holdDelay || 300)
          root.numbersBelow = data.numbersBelow !== false
          root.allowTerminals = data.allowTerminals === true
          root.addonInstalled = data.addonInstalled === true
          root.themeReady = data.themeReady === true
        } catch (error) {
          root.message = "Could not read OmaPress settings"
        }
      }
    }

    onExited: function(exitCode) {
      if (exitCode !== 0) root.message = "OmaPress controller is unavailable"
    }
  }

  Process {
    id: settingProcess

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      root.busy = false
      if (exitCode === 0) root.message = "Setting saved"
      root.refresh()
    }
  }

  Process {
    id: themeProcess
    command: [root.ctlPath, "sync-current"]

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      root.busy = false
      if (exitCode === 0) root.message = "Appearance synchronized"
      root.refresh()
    }
  }

  FloatingWindow {
    id: window
    title: "OmaPress settings"
    color: Color.popups.background
    implicitWidth: Style.space(560)
    implicitHeight: Style.space(560)
    minimumSize: Qt.size(460, 400)

    onVisibleChanged: {
      if (!visible && !root.closingFromHost && root.shell &&
          typeof root.shell.hide === "function")
        root.shell.hide(root.pluginId)
    }

    FocusScope {
      id: focusScope
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: root.requestClose()

      ColumnLayout {
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap

        ColumnLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.labelGap

          Text {
            text: "OmaPress"
            color: Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
          }

          Text {
            Layout.fillWidth: true
            text: "Hold a letter to choose an accented or related character. " +
              "The popup follows the active Omarchy theme and appears at the text caret."
            color: Qt.darker(Color.popups.text, 1.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            wrapMode: Text.WordWrap
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
          foreground: Color.popups.text
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.labelGap
            Text {
              text: "Enable long-press characters"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }
            Text {
              text: "Holds pending keys internally, so application text is never deleted."
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          ToggleSwitch {
            checked: root.enabled
            busy: root.busy
            foreground: Color.popups.text
            accent: Color.accent
            onToggled: {
              root.enabled = !root.enabled
              root.applySetting("enabled", root.enabled)
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          NumberField {
            label: "Hold delay (milliseconds)"
            value: root.holdDelay
            from: 120
            to: 1200
            stepSize: 10
            foreground: Color.popups.text
            accent: Color.accent
            onModified: function(value) {
              root.holdDelay = value
              root.applySetting("hold-delay", value)
            }
          }

          Item { Layout.fillWidth: true }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.labelGap
            Text {
              text: "Numbers below characters"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Text {
              text: "macOS-style two-line cells; turn off for compact inline labels."
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          ToggleSwitch {
            checked: root.numbersBelow
            busy: root.busy
            foreground: Color.popups.text
            accent: Color.accent
            onToggled: {
              root.numbersBelow = !root.numbersBelow
              root.applySetting("numbers-below", root.numbersBelow)
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.labelGap
            Text {
              text: "Allow terminal fields"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Text {
              text: "Off by default so shell shortcuts and repeat behavior stay untouched."
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          ToggleSwitch {
            checked: root.allowTerminals
            busy: root.busy
            foreground: Color.popups.text
            accent: Color.accent
            onToggled: {
              root.allowTerminals = !root.allowTerminals
              root.applySetting("allow-terminals", root.allowTerminals)
            }
          }
        }

        BorderSurface {
          Layout.fillWidth: true
          implicitHeight: statusColumn.implicitHeight + Style.spacing.rowPaddingX * 2
          color: Style.normalFillFor(Color.popups.text, Color.accent)
          radius: Style.cornerRadius
          borderSpec: Border.controlSpec("normal", Color.popups.text, Color.accent)

          Column {
            id: statusColumn
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.spacing.rowPaddingX
            anchors.rightMargin: Style.spacing.rowPaddingX
            spacing: Style.spacing.labelGap

            Text {
              text: root.addonInstalled ? "Fcitx addon installed" : "Fcitx addon not installed"
              color: root.addonInstalled ? Color.popups.text : Color.urgent
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }
            Text {
              width: parent.width
              text: root.addonInstalled
                ? (root.themeReady ? "Input core and generated theme are ready."
                                   : "Input core is ready; synchronize the appearance below.")
                : "Run scripts/install-dev.sh from the OmaPress checkout in a terminal."
              color: Qt.darker(Color.popups.text, 1.35)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              wrapMode: Text.WordWrap
            }
          }
        }

        Text {
          Layout.fillWidth: true
          visible: root.message !== ""
          text: root.message
          color: root.message.indexOf("unavailable") >= 0 ? Color.urgent : Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Item { Layout.fillHeight: true }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Button {
            text: "Synchronize appearance"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.syncAppearance()
          }

          Item { Layout.fillWidth: true }

          Button {
            text: "Close"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.requestClose()
          }
        }
      }
    }
  }
}
