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
  property string popupSize: "normal"
  property bool allowTerminals: false
  property bool addonInstalled: false
  property bool themeReady: false
  property bool busy: false
  property bool mappingBusy: false
  property bool presetBusy: false
  property string message: ""
  property bool mappingEditorOpen: false
  property bool applicationRulesOpen: false
  property bool liveTestOpen: false
  property bool dataPageOpen: false
  property var mappings: ({})
  property var defaultMappings: ({})
  property var disabledMappings: []
  property var mappingOptions: []
  property string selectedMappingKey: "a"
  property bool selectedMappingEnabled: true
  property var presetOptions: []
  property string selectedPreset: "macos-default"
  property bool applicationBusy: false
  property var activeApplication: ({ id: "", name: "" })
  property string pendingSettingKey: ""
  property string testMappingKey: "e"
  property bool dataBusy: false
  property string dataOperation: ""
  property string dataOutput: ""
  property string exportPath: ""
  property string importPath: ""
  property bool resetConfirmOpen: false

  function open(payloadJson) {
    closingFromHost = false
    mappingEditorOpen = false
    applicationRulesOpen = false
    liveTestOpen = false
    dataPageOpen = false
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

  function refreshMappings() {
    if (!mappingsProcess.running) mappingsProcess.running = true
  }

  function refreshPresets() {
    if (!presetsProcess.running) presetsProcess.running = true
  }

  function openMappingEditor() {
    applicationRulesOpen = false
    liveTestOpen = false
    dataPageOpen = false
    mappingEditorOpen = true
    message = ""
    refreshMappings()
    refreshPresets()
  }

  function closeMappingEditor() {
    mappingEditorOpen = false
    message = ""
  }

  function refreshApplications() {
    if (!applicationsProcess.running) applicationsProcess.running = true
  }

  function openApplicationRules() {
    mappingEditorOpen = false
    liveTestOpen = false
    dataPageOpen = false
    applicationRulesOpen = true
    message = ""
    refreshApplications()
  }

  function closeApplicationRules() {
    applicationRulesOpen = false
    message = ""
  }

  function openLiveTest() {
    mappingEditorOpen = false
    applicationRulesOpen = false
    dataPageOpen = false
    liveTestOpen = true
    message = ""
    refresh()
    refreshMappings()
    refreshPresets()
  }

  function closeLiveTest() {
    liveTestOpen = false
    message = ""
  }

  function suggestedBackupPath() {
    var stamp = new Date().toISOString().replace(/[:.]/g, "-")
    return Quickshell.env("HOME") + "/Downloads/omapress-settings-" +
      stamp + ".json"
  }

  function cleanFilePath(value) {
    return String(value || "").trim().replace(/^file:\/\//, "")
  }

  function openDataPage() {
    mappingEditorOpen = false
    applicationRulesOpen = false
    liveTestOpen = false
    dataPageOpen = true
    resetConfirmOpen = false
    message = ""
    if (exportPath === "") exportPath = suggestedBackupPath()
  }

  function closeDataPage() {
    dataPageOpen = false
    resetConfirmOpen = false
    message = ""
  }

  function runDataOperation(operation, path) {
    if (dataProcess.running) return
    var command = [ctlPath, operation]
    if (path !== undefined && String(path || "") !== "")
      command.push(cleanFilePath(path))
    dataOperation = operation
    dataOutput = ""
    dataBusy = true
    message = ""
    dataProcess.command = command
    dataProcess.running = true
  }

  function previewFontSize() {
    if (popupSize === "compact") return Style.font.body
    if (popupSize === "large") return Style.font.heading + Style.space(4)
    return Style.font.title
  }

  function shortcutForIndex(index) {
    return index === 9 ? "0" : String(index + 1)
  }

  function applicationIsBlocked(program) {
    var wanted = String(program || "").toLowerCase()
    for (var i = 0; i < blocklistModel.count; i++) {
      if (String(blocklistModel.get(i).program).toLowerCase() === wanted)
        return true
    }
    return false
  }

  function setApplicationBlocked(program, blocked) {
    program = String(program || "").trim()
    if (program === "" || applicationSettingProcess.running) return
    applicationBusy = true
    message = ""
    applicationSettingProcess.command = [
      ctlPath, "set", "blocked-application", program, String(blocked)
    ]
    applicationSettingProcess.running = true
  }

  function addApplicationRule() {
    var program = String(newApplication.text || "").trim()
    if (program === "") return
    setApplicationBlocked(program, true)
    newApplication.text = ""
  }

  function loadSelectedMapping() {
    candidateModel.clear()
    var values = mappings[selectedMappingKey] || []
    selectedMappingEnabled = disabledMappings.indexOf(selectedMappingKey) < 0
    for (var i = 0; i < values.length; i++)
      candidateModel.append({ value: String(values[i]) })
  }

  function selectMapping(key) {
    selectedMappingKey = String(key)
    loadSelectedMapping()
  }

  function addCandidate() {
    var value = String(newCandidate.text || "").trim()
    if (value === "" || candidateModel.count >= 10) return
    for (var i = 0; i < candidateModel.count; i++) {
      if (candidateModel.get(i).value === value) {
        message = "Each character can appear only once"
        return
      }
    }
    candidateModel.append({ value: value })
    newCandidate.text = ""
    selectedMappingEnabled = true
    message = ""
  }

  function saveMapping() {
    if (mappingSettingProcess.running) return
    var values = []
    for (var i = 0; i < candidateModel.count; i++) {
      var value = String(candidateModel.get(i).value || "").trim()
      if (value !== "" && values.indexOf(value) < 0) values.push(value)
    }
    mappingBusy = true
    message = ""
    mappingSettingProcess.command = [
      ctlPath, "set", "mapping", selectedMappingKey, JSON.stringify(values),
      String(selectedMappingEnabled)
    ]
    mappingSettingProcess.running = true
  }

  function presetDescription() {
    for (var i = 0; i < presetOptions.length; i++) {
      if (presetOptions[i].value === selectedPreset)
        return String(presetOptions[i].description || "")
    }
    return ""
  }

  function presetLabel() {
    for (var i = 0; i < presetOptions.length; i++) {
      if (presetOptions[i].value === selectedPreset)
        return String(presetOptions[i].label || selectedPreset)
    }
    return selectedPreset
  }

  function applyPreset() {
    if (presetSettingProcess.running || selectedPreset === "custom") return
    presetBusy = true
    message = ""
    presetSettingProcess.command = [ctlPath, "apply-preset", selectedPreset]
    presetSettingProcess.running = true
  }

  function applySetting(key, value) {
    if (settingProcess.running) return
    busy = true
    message = ""
    pendingSettingKey = String(key)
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
          root.popupSize = String(data.popupSize || "normal")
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
    id: dataProcess

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.dataOutput = String(text || "").trim()
    }

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      var completedOperation = root.dataOperation
      root.dataBusy = false
      root.dataOperation = ""
      if (exitCode === 0) {
        if (completedOperation === "export-settings")
          root.message = "Settings exported to " + root.dataOutput
        else if (completedOperation === "import-settings")
          root.message = "Settings imported successfully"
        else root.message = "Defaults restored"
      }
      if (exitCode === 0 && completedOperation !== "export-settings") {
        root.refresh()
        root.refreshMappings()
        root.refreshPresets()
        root.refreshApplications()
        Qt.callLater(root.syncAppearance)
      }
    }
  }

  Process {
    id: applicationsProcess
    command: [root.ctlPath, "applications", "--json"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text || "{}"))
          root.activeApplication = data.active || ({ id: "", name: "" })
          blocklistModel.clear()
          var values = data.blocklist || []
          for (var i = 0; i < values.length; i++)
            blocklistModel.append({ program: String(values[i]) })
        } catch (error) {
          root.message = "Could not read application rules"
        }
      }
    }

    onExited: function(exitCode) {
      if (exitCode !== 0) root.message = "Application rules are unavailable"
    }
  }

  Process {
    id: applicationSettingProcess

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      root.applicationBusy = false
      if (exitCode === 0) root.message = "Application rule saved"
      root.refreshApplications()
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
      var savedKey = root.pendingSettingKey
      root.pendingSettingKey = ""
      root.busy = false
      if (exitCode === 0) root.message = "Setting saved"
      root.refresh()
      if (exitCode === 0 && savedKey === "popup-size")
        Qt.callLater(root.syncAppearance)
    }
  }

  Process {
    id: mappingsProcess
    command: [root.ctlPath, "mappings", "--json"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text || "{}"))
          root.mappings = data.mappings || ({})
          root.defaultMappings = data.defaults || ({})
          root.disabledMappings = data.disabled || []
          root.mappingOptions = Object.keys(root.mappings).sort().map(
            function(key) { return { value: key, label: key } })
          if (root.mappingOptions.length > 0 &&
              !(root.selectedMappingKey in root.mappings))
            root.selectedMappingKey = root.mappingOptions[0].value
          if (root.mappingOptions.length > 0 &&
              !(root.testMappingKey in root.mappings))
            root.testMappingKey = root.mappingOptions[0].value
          root.loadSelectedMapping()
        } catch (error) {
          root.message = "Could not read character mappings"
        }
      }
    }

    onExited: function(exitCode) {
      if (exitCode !== 0) root.message = "Character mappings are unavailable"
    }
  }

  Process {
    id: mappingSettingProcess

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      root.mappingBusy = false
      if (exitCode === 0) root.message = "Character mapping saved"
      root.refreshMappings()
      root.refreshPresets()
    }
  }

  Process {
    id: presetsProcess
    command: [root.ctlPath, "presets", "--json"]

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text || "{}"))
          root.presetOptions = data.presets || []
          root.selectedPreset = String(data.active || "custom")
        } catch (error) {
          root.message = "Could not read language presets"
        }
      }
    }

    onExited: function(exitCode) {
      if (exitCode !== 0) root.message = "Language presets are unavailable"
    }
  }

  Process {
    id: presetSettingProcess

    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (String(text || "").trim() !== "")
        root.message = String(text).trim()
    }

    onExited: function(exitCode) {
      root.presetBusy = false
      if (exitCode === 0) root.message = "Language preset applied"
      root.refreshMappings()
      root.refreshPresets()
    }
  }

  ListModel { id: candidateModel }
  ListModel { id: blocklistModel }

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
    implicitHeight: Style.space(640)
    minimumSize: Qt.size(460, 480)

    onVisibleChanged: {
      if (!visible && !root.closingFromHost && root.shell &&
          typeof root.shell.hide === "function")
        root.shell.hide(root.pluginId)
    }

    FocusScope {
      id: focusScope
      anchors.fill: parent
      focus: true
      Keys.onEscapePressed: {
        if (root.mappingEditorOpen) root.closeMappingEditor()
        else if (root.applicationRulesOpen) root.closeApplicationRules()
        else if (root.liveTestOpen) root.closeLiveTest()
        else if (root.dataPageOpen) root.closeDataPage()
        else root.requestClose()
      }
      Keys.onPressed: function(event) {
        if (resetDialog.opened && resetDialog.handleKey(event))
          event.accepted = true
      }

      ColumnLayout {
        id: settingsPage
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap
        visible: !root.mappingEditorOpen && !root.applicationRulesOpen &&
          !root.liveTestOpen && !root.dataPageOpen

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

          ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacing.labelGap
            Text {
              text: "Popup size"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Text {
              text: "Adjust character size and spacing for readability."
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          Dropdown {
            Layout.preferredWidth: Style.space(150)
            showLabel: false
            value: root.popupSize
            options: [
              { value: "compact", label: "Compact" },
              { value: "normal", label: "Normal" },
              { value: "large", label: "Large" }
            ]
            foreground: Color.popups.text
            background: Color.popups.background
            accent: Color.accent
            onChanged: function(value) {
              root.popupSize = value
              root.applySetting("popup-size", value)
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
            text: "Test…"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.openLiveTest()
          }

          Button {
            text: "Mappings…"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.openMappingEditor()
          }

          Button {
            text: "App rules…"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.openApplicationRules()
          }

          Button {
            text: "Data…"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.openDataPage()
          }

          Button {
            text: "Sync"
            tooltipText: "Synchronize appearance"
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

      ColumnLayout {
        id: dataPage
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap
        visible: root.dataPageOpen

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Button {
            text: "Back"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.closeDataPage()
          }

          Text {
            Layout.fillWidth: true
            text: "Backup and reset"
            color: Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
          }
        }

        Text {
          Layout.fillWidth: true
          text: "Backups use a versioned JSON format containing OmaPress " +
            "settings, mappings, presets state, and application rules."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        Text {
          text: "Export"
          color: Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          Layout.fillWidth: true
          text: "Creates a new private backup file. Existing files are never " +
            "overwritten."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          TextField {
            Layout.fillWidth: true
            text: root.exportPath
            placeholderText: "Absolute export path"
            foreground: Color.popups.text
            accent: Color.accent
            onTextChanged: root.exportPath = text
          }

          Button {
            text: root.dataBusy && root.dataOperation === "export-settings"
              ? "Exporting…" : "Export"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: !root.dataBusy && root.exportPath !== ""
            onClicked: root.runDataOperation(
              "export-settings", root.exportPath)
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
          foreground: Color.popups.text
        }

        Text {
          text: "Import"
          color: Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          Layout.fillWidth: true
          text: "The complete file is validated before the current " +
            "configuration is replaced atomically."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          TextField {
            Layout.fillWidth: true
            text: root.importPath
            placeholderText: "Absolute path to a settings JSON file"
            foreground: Color.popups.text
            accent: Color.accent
            onTextChanged: root.importPath = text
          }

          Button {
            text: root.dataBusy && root.dataOperation === "import-settings"
              ? "Importing…" : "Import"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: !root.dataBusy && root.importPath !== ""
            onClicked: root.runDataOperation(
              "import-settings", root.importPath)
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
              text: "Restore defaults"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              font.bold: true
            }
            Text {
              text: "Resets behavior, mappings, popup size, and app rules."
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          Button {
            text: root.dataBusy && root.dataOperation === "reset-settings"
              ? "Resetting…" : "Reset to defaults"
            bordered: true
            focusable: true
            foreground: Color.urgent
            accent: Color.urgent
            enabled: !root.dataBusy
            onClicked: root.resetConfirmOpen = true
          }
        }

        Item { Layout.fillHeight: true }

        Text {
          Layout.fillWidth: true
          visible: root.message !== ""
          text: root.message
          color: root.message.indexOf("invalid") >= 0 ||
                 root.message.indexOf("exists") >= 0
            ? Color.urgent : Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }
      }

      ColumnLayout {
        id: liveTestPage
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap
        visible: root.liveTestOpen

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Button {
            text: "Back"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.closeLiveTest()
          }

          Text {
            Layout.fillWidth: true
            text: "Live test"
            color: Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
          }
        }

        Text {
          Layout.fillWidth: true
          text: "Use the field to exercise the installed OmaPress addon, or " +
            "inspect the preview to verify the active mapping and layout."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        BorderSurface {
          Layout.fillWidth: true
          implicitHeight: liveSummary.implicitHeight +
            Style.spacing.rowPaddingX * 2
          color: Style.normalFillFor(Color.popups.text, Color.accent)
          radius: Style.cornerRadius
          borderSpec: Border.controlSpec(
            "normal", Color.popups.text, Color.accent)

          RowLayout {
            id: liveSummary
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.spacing.rowPaddingX
            anchors.rightMargin: Style.spacing.rowPaddingX
            spacing: Style.spacing.controlGap

            Text {
              Layout.fillWidth: true
              text: "Delay\n" + root.holdDelay + " ms"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              horizontalAlignment: Text.AlignHCenter
            }
            Text {
              Layout.fillWidth: true
              text: "Layout\n" + (root.numbersBelow
                ? "Numbers below" : "Inline")
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              horizontalAlignment: Text.AlignHCenter
            }
            Text {
              Layout.fillWidth: true
              text: "Size\n" + root.popupSize.charAt(0).toUpperCase() +
                root.popupSize.slice(1)
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              horizontalAlignment: Text.AlignHCenter
            }
            Text {
              Layout.fillWidth: true
              text: "Preset\n" + root.presetLabel()
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.bodySmall
              horizontalAlignment: Text.AlignHCenter
              elide: Text.ElideRight
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          TextField {
            id: liveTestField
            Layout.fillWidth: true
            placeholderText: root.addonInstalled
              ? "Click here, then hold a mapped letter"
              : "Install the Fcitx addon to test real long-press input"
            foreground: Color.popups.text
            accent: Color.accent
            enabled: root.addonInstalled
          }

          Button {
            text: "Clear"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: liveTestField.text = ""
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
          foreground: Color.popups.text
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Dropdown {
            Layout.preferredWidth: Style.space(150)
            label: "Preview held key"
            value: root.testMappingKey
            options: root.mappingOptions
            foreground: Color.popups.text
            background: Color.popups.background
            accent: Color.accent
            onChanged: function(value) { root.testMappingKey = value }
          }

          Text {
            Layout.fillWidth: true
            text: root.disabledMappings.indexOf(root.testMappingKey) >= 0
              ? "This held key is currently disabled."
              : "Shortcut order updates from the saved mapping."
            color: root.disabledMappings.indexOf(root.testMappingKey) >= 0
              ? Color.urgent : Qt.darker(Color.popups.text, 1.4)
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            wrapMode: Text.WordWrap
          }
        }

        BorderSurface {
          Layout.fillWidth: true
          Layout.fillHeight: true
          color: Color.popups.background
          radius: Style.cornerRadius
          borderSpec: Border.controlSpec(
            "normal", Color.popups.text, Color.accent)

          ListView {
            id: candidatePreview
            anchors.fill: parent
            anchors.margins: root.popupSize === "compact"
              ? Style.spacing.controlPaddingY : Style.spacing.controlPaddingX
            orientation: ListView.Horizontal
            spacing: root.popupSize === "compact"
              ? Style.spacing.labelGap : Style.spacing.controlGap
            clip: true
            model: root.mappings[root.testMappingKey] || []

            delegate: BorderSurface {
              required property int index
              required property string modelData
              implicitWidth: Math.max(
                Style.space(root.popupSize === "compact" ? 42 : 54),
                previewCandidateText.implicitWidth + Style.spacing.controlPaddingX * 2)
              height: candidatePreview.height
              color: index === 0
                ? Style.selectedFillFor(Color.popups.text, Color.accent)
                : "transparent"
              radius: Style.cornerRadius
              borderSpec: index === 0
                ? Border.controlSpec("selected", Color.popups.text, Color.accent)
                : Border.none()

              Text {
                id: previewCandidateText
                anchors.centerIn: parent
                text: root.numbersBelow
                  ? modelData + "\n" + root.shortcutForIndex(index)
                  : root.shortcutForIndex(index) + "  " + modelData
                color: Color.popups.text
                font.family: Style.font.family
                font.pixelSize: root.previewFontSize()
                horizontalAlignment: Text.AlignHCenter
              }
            }
          }
        }

        Text {
          Layout.fillWidth: true
          text: "In the real field: use Left/Right to navigate; Space, Enter, " +
            "or a number selects; Escape inserts the original letter."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }
      }

      ColumnLayout {
        id: applicationsPage
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap
        visible: root.applicationRulesOpen

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Button {
            text: "Back"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.closeApplicationRules()
          }

          Text {
            Layout.fillWidth: true
            text: "Application rules"
            color: Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
          }
        }

        Text {
          Layout.fillWidth: true
          text: "OmaPress stays disabled in the applications listed here. " +
            "Application IDs are matched without regard to letter case."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        BorderSurface {
          Layout.fillWidth: true
          implicitHeight: activeApplicationColumn.implicitHeight +
            Style.spacing.rowPaddingX * 2
          color: Style.normalFillFor(Color.popups.text, Color.accent)
          radius: Style.cornerRadius
          borderSpec: Border.controlSpec(
            "normal", Color.popups.text, Color.accent)

          RowLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: Style.spacing.rowPaddingX
            anchors.rightMargin: Style.spacing.rowPaddingX
            spacing: Style.spacing.controlGap

            ColumnLayout {
              id: activeApplicationColumn
              Layout.fillWidth: true
              spacing: Style.spacing.labelGap

              Text {
                text: root.activeApplication.name || "No active application"
                color: Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.bold: true
              }

              Text {
                text: root.activeApplication.id ||
                  "Focus an application, reopen settings, and try again."
                color: Qt.darker(Color.popups.text, 1.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }

            Button {
              property bool currentlyBlocked: root.applicationIsBlocked(
                root.activeApplication.id)
              text: currentlyBlocked ? "Enable here" : "Disable here"
              bordered: true
              focusable: true
              foreground: Color.popups.text
              accent: Color.accent
              enabled: !root.applicationBusy &&
                String(root.activeApplication.id || "") !== ""
              onClicked: root.setApplicationBlocked(
                root.activeApplication.id, !currentlyBlocked)
            }
          }
        }

        Text {
          text: "Disabled applications"
          color: Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        ListView {
          id: blocklistView
          Layout.fillWidth: true
          Layout.fillHeight: true
          clip: true
          spacing: Style.spacing.labelGap
          model: blocklistModel

          delegate: BorderSurface {
            required property string program
            width: blocklistView.width
            implicitHeight: applicationRuleRow.implicitHeight +
              Style.spacing.controlPaddingY * 2
            color: Style.normalFillFor(Color.popups.text, Color.accent)
            radius: Style.cornerRadius
            borderSpec: Border.controlSpec(
              "normal", Color.popups.text, Color.accent)

            RowLayout {
              id: applicationRuleRow
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: Style.spacing.controlPaddingX
              anchors.rightMargin: Style.spacing.controlPaddingX
              spacing: Style.spacing.controlGap

              Text {
                Layout.fillWidth: true
                text: program
                color: Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                elide: Text.ElideMiddle
              }

              Button {
                text: "Remove"
                focusable: true
                foreground: Color.popups.text
                accent: Color.accent
                enabled: !root.applicationBusy
                onClicked: root.setApplicationBlocked(program, false)
              }
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          TextField {
            id: newApplication
            Layout.fillWidth: true
            placeholderText: "Application ID, for example org.example.Editor"
            foreground: Color.popups.text
            accent: Color.accent
            onAccepted: root.addApplicationRule()
          }

          Button {
            text: "Add"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: !root.applicationBusy
            onClicked: root.addApplicationRule()
          }
        }

        Text {
          Layout.fillWidth: true
          visible: root.message !== ""
          text: root.message
          color: root.message.indexOf("unavailable") >= 0
            ? Color.urgent : Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }
      }

      ColumnLayout {
        id: mappingsPage
        anchors.fill: parent
        anchors.margins: Style.spacing.panelPadding
        spacing: Style.spacing.panelGap
        visible: root.mappingEditorOpen

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Button {
            text: "Back"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            onClicked: root.closeMappingEditor()
          }

          Text {
            Layout.fillWidth: true
            text: "Character mappings"
            color: Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.heading
            font.bold: true
          }
        }

        Text {
          Layout.fillWidth: true
          text: "Choose a held key, then enable, remove, add, or reorder its " +
            "characters. The order defines shortcuts 1 through 0."
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Dropdown {
            Layout.preferredWidth: Style.space(240)
            label: "Language preset"
            value: root.selectedPreset
            options: root.presetOptions
            foreground: Color.popups.text
            background: Color.popups.background
            accent: Color.accent
            onChanged: function(value) { root.selectedPreset = value }
          }

          Button {
            text: root.presetBusy ? "Applying…" : "Apply preset"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: !root.presetBusy && root.selectedPreset !== "custom"
            onClicked: root.applyPreset()
          }

          Item { Layout.fillWidth: true }
        }

        Text {
          Layout.fillWidth: true
          text: root.presetDescription()
          color: Qt.darker(Color.popups.text, 1.4)
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.WordWrap
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          Dropdown {
            Layout.preferredWidth: Style.space(150)
            label: "Held key"
            value: root.selectedMappingKey
            options: root.mappingOptions
            foreground: Color.popups.text
            background: Color.popups.background
            accent: Color.accent
            onChanged: function(value) { root.selectMapping(value) }
          }

          Item { Layout.fillWidth: true }

          ColumnLayout {
            spacing: Style.spacing.labelGap
            Text {
              text: "Enable this held key"
              color: Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            Text {
              text: root.selectedMappingEnabled
                ? "Long-press menu is active" : "Long-press menu is disabled"
              color: Qt.darker(Color.popups.text, 1.4)
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
            }
          }

          ToggleSwitch {
            checked: root.selectedMappingEnabled
            busy: root.mappingBusy
            foreground: Color.popups.text
            accent: Color.accent
            onToggled: root.selectedMappingEnabled =
              !root.selectedMappingEnabled
          }
        }

        PanelSeparator {
          Layout.fillWidth: true
          foreground: Color.popups.text
        }

        ListView {
          id: candidateList
          Layout.fillWidth: true
          Layout.fillHeight: true
          clip: true
          spacing: Style.spacing.labelGap
          model: candidateModel

          delegate: Item {
            required property int index
            required property string value
            width: candidateList.width
            height: candidateRow.implicitHeight

            RowLayout {
              id: candidateRow
              anchors.left: parent.left
              anchors.right: parent.right
              spacing: Style.spacing.controlGap

              Text {
                text: String(index + 1).replace("10", "0")
                color: Qt.darker(Color.popups.text, 1.35)
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                Layout.preferredWidth: Style.space(20)
              }

              TextField {
                Layout.fillWidth: true
                text: value
                foreground: Color.popups.text
                accent: Color.accent
                enabled: root.selectedMappingEnabled
                onEditingFinished: candidateModel.setProperty(index, "value", text)
              }

              Button {
                text: "↑"
                focusable: true
                foreground: Color.popups.text
                accent: Color.accent
                enabled: index > 0
                onClicked: candidateModel.move(index, index - 1, 1)
              }

              Button {
                text: "↓"
                focusable: true
                foreground: Color.popups.text
                accent: Color.accent
                enabled: index < candidateModel.count - 1
                onClicked: candidateModel.move(index, index + 1, 1)
              }

              Button {
                text: "Remove"
                focusable: true
                foreground: Color.popups.text
                accent: Color.accent
                onClicked: candidateModel.remove(index)
              }
            }
          }
        }

        RowLayout {
          Layout.fillWidth: true
          spacing: Style.spacing.controlGap

          TextField {
            id: newCandidate
            Layout.fillWidth: true
            placeholderText: "Add a character"
            foreground: Color.popups.text
            accent: Color.accent
            enabled: candidateModel.count < 10
            onAccepted: root.addCandidate()
          }

          Button {
            text: "Add"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: candidateModel.count < 10
            onClicked: root.addCandidate()
          }
        }

        Text {
          Layout.fillWidth: true
          visible: root.message !== ""
          text: root.message
          color: root.message.indexOf("unavailable") >= 0
            ? Color.urgent : Color.accent
          font.family: Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        RowLayout {
          Layout.fillWidth: true
          Item { Layout.fillWidth: true }
          Button {
            text: root.mappingBusy ? "Saving…" : "Save mapping"
            bordered: true
            focusable: true
            foreground: Color.popups.text
            accent: Color.accent
            enabled: !root.mappingBusy
            onClicked: root.saveMapping()
          }
        }
      }

      ConfirmDialog {
        id: resetDialog
        anchors.fill: parent
        z: 1000
        opened: root.resetConfirmOpen
        message: "Restore every OmaPress setting, character mapping, and " +
          "application rule to its default? Export a backup first if you " +
          "might want to recover this configuration."
        cancelText: "Cancel"
        confirmText: "Reset"
        background: Color.popups.background
        foreground: Color.popups.text
        selectedText: Color.urgent
        onCanceled: root.resetConfirmOpen = false
        onConfirmed: {
          root.resetConfirmOpen = false
          root.runDataOperation("reset-settings")
        }
      }
    }
  }
}
