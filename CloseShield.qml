import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Stands between Super + W (or Super + Q) and the focused window: the key
// opens this question instead of closing the window. Pressing either key again
// (the bind summons this overlay again while it is open), or choosing Close,
// closes the window; Escape, a click outside or Keep open leaves it be.
// Keep open is selected first, so an Enter typed by reflex after a stray
// press keeps the window.
//
// A third choice closes the window and adds its app to the skip list
// (SkipList.qml); windows of a skipped app close at once, without the card.
// The card opens on the window's monitor and says what else goes with the
// window: the programs running in a terminal, or how many of the app's other
// windows stay open.
//
// It opens on a key press and goes on the next, so it appears and goes
// without animating; only the buttons ease between states.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property string address: ""
  property string appName: ""
  property string windowTitle: ""
  property string iconSource: ""
  property string appId: ""
  // What else closing the window takes with it (Model.closeImpact).
  property int otherWindows: 0
  property var commands: []
  property int moreCommands: 0
  // The guarded key that opened the question, shown in the hint.
  property string summonKey: "W"
  // 0 is Keep open, 1 is Close, 2 is Close and don't ask again.
  property int selectedIndex: 0
  readonly property int choiceCount: 3

  readonly property color background: Commons.Color.menu.background
  readonly property color foreground: Commons.Color.menu.text
  readonly property color muted: Util.alpha(root.foreground, 0.6)
  readonly property color danger: Commons.Color.urgent
  readonly property color scrim: Commons.Color.menu.scrim
  readonly property string fontFamily: Style.font.family

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  SkipList { id: skipList }

  function iconFor(entry, appId) {
    var candidates = [entry ? entry.icon : "", appId, String(appId || "").toLowerCase()]
    for (var i = 0; i < candidates.length; i++) {
      if (!candidates[i]) continue
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return ""
  }

  // Hyprland.activeToplevel is only learned from a focus event, so right after
  // the shell (re)starts it is empty until focus moves. The Wayland toplevel
  // manager knows the active window from the start; find its Hyprland twin.
  function focusedWindow() {
    if (Hyprland.activeToplevel) return Hyprland.activeToplevel
    var active = ToplevelManager.activeToplevel
    var list = Hyprland.toplevels ? Hyprland.toplevels.values : []
    for (var i = 0; i < list.length; i++) {
      if (active && list[i].wayland === active) return list[i]
    }
    for (var j = 0; j < list.length; j++) {
      if (list[j].activated) return list[j]
    }
    return null
  }

  function open(payloadJson) {
    // A second Super + W or Super + Q while the question is up is the answer.
    if (root.opened) {
      root.confirm()
      return
    }

    var window = root.focusedWindow()
    var address = window ? Model.normalizedAddress(window.address) : ""
    if (!address) {
      root.dismiss()
      return
    }

    var appId = window.wayland ? String(window.wayland.appId || "") : ""

    // An app on the skip list closes without asking.
    if (skipList.has(appId)) {
      root.dismiss()
      Hyprland.dispatch(Model.closeDispatch(address))
      return
    }

    // The card opens on the focused monitor; make that the window's own.
    var monitor = window.monitor || (window.workspace ? window.workspace.monitor : null)
    var focused = Hyprland.focusedMonitor
    if (monitor && focused && monitor.name !== focused.name) {
      var focusDispatch = Model.focusMonitorDispatch(monitor.name)
      if (focusDispatch) Hyprland.dispatch(focusDispatch)
    }

    var entry = appId ? DesktopEntries.heuristicLookup(appId) : null
    var label = Model.labels(window.title, entry ? entry.name : "", appId)

    root.appId = appId
    root.otherWindows = 0
    root.commands = []
    root.moreCommands = 0
    root.address = address
    root.findImpact(address)

    root.appName = label.app
    root.windowTitle = label.title
    root.iconSource = root.iconFor(entry, appId)
    root.summonKey = Model.summonKey(payloadJson)
    root.selectedIndex = 0
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "herremig.close-shield")
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  function confirm() {
    var dispatch = Model.closeDispatch(root.address)
    root.dismiss()
    if (dispatch) Hyprland.dispatch(dispatch)
  }

  function confirmAndSkip() {
    skipList.add(root.appId)
    root.confirm()
  }

  function choose(index) {
    if (index === 2) root.confirmAndSkip()
    else if (index === 1) root.confirm()
    else root.dismiss()
  }

  function step(delta) {
    root.selectedIndex = (root.selectedIndex + delta + root.choiceCount) % root.choiceCount
  }

  // What else goes with the window: read the window list, then the process
  // table, and work it out in Model.closeImpact. Both commands are fixed;
  // nothing from a window reaches a command line.
  property string impactFor: ""
  property string clientsJson: ""

  function findImpact(address) {
    clientsProc.running = false
    psProc.running = false
    root.clientsJson = ""
    root.impactFor = address
    if (address) clientsProc.running = true
  }

  Process {
    id: clientsProc
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        root.clientsJson = text
        psProc.running = true
      }
    }
  }

  Process {
    id: psProc
    command: ["ps", "-eo", "pid=,ppid=,args="]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.opened || root.impactFor !== root.address) return
        var impact = Model.closeImpact(root.clientsJson, text, root.address)
        root.otherWindows = impact.otherWindows
        root.commands = impact.commands
        root.moreCommands = impact.moreCommands
      }
    }
  }

  // The window may close on its own while the question is up.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!root.opened || event.name !== "closewindow") return
      if (Model.normalizedAddress(event.data) === root.address) root.dismiss()
    }
  }

  component Keycap: Rectangle {
    property alias label: capText.text
    implicitWidth: Math.max(implicitHeight, capText.implicitWidth + Style.space(10))
    implicitHeight: capText.implicitHeight + Style.space(4)
    radius: Math.min(Style.cornerRadius, Style.space(3))
    color: Util.alpha(root.foreground, 0.06)
    border.width: Style.normalBorderWidth
    border.color: Util.alpha(root.foreground, 0.22)

    Text {
      id: capText
      anchors.centerIn: parent
      textFormat: Text.PlainText
      color: root.foreground
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  component Hint: Row {
    property string key: ""
    property string action: ""
    spacing: Style.space(6)

    Keycap { label: parent.key; anchors.verticalCenter: parent.verticalCenter }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: parent.action
      color: root.muted
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  component ChoiceButton: Rectangle {
    id: choice
    required property int index
    property string label: ""
    property bool destructive: false
    readonly property bool selected: root.selectedIndex === index
    readonly property color tone: destructive ? root.danger : root.foreground

    implicitWidth: Math.max(Style.space(96), choiceText.implicitWidth + Style.space(28))
    implicitHeight: Style.space(34)
    radius: Style.cornerRadius
    color: selected
      ? (destructive ? Util.alpha(root.danger, 0.9) : Util.alpha(root.foreground, 0.1))
      : "transparent"
    border.width: Style.normalBorderWidth
    border.color: selected ? choice.tone : Util.alpha(choice.tone, 0.35)

    Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    Text {
      id: choiceText
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: choice.label
      color: choice.selected && choice.destructive ? root.background : choice.tone
      font.family: root.fontFamily
      font.pixelSize: Style.font.body
      font.bold: choice.selected
    }

    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onEntered: root.selectedIndex = choice.index
      onClicked: root.choose(choice.index)
    }
  }

  OverlayWindow {
    id: overlay
    shown: root.opened

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          root.dismiss()
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
          root.choose(root.selectedIndex)
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab
                   || event.key === Qt.Key_Down || event.text === "l" || event.text === "j") {
          root.step(1)
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab
                   || event.key === Qt.Key_Up || event.text === "h" || event.text === "k") {
          root.step(-1)
        } else if (event.text === "a" || event.text === "A") {
          root.confirmAndSkip()
        }
        // Everything else typed while the question is up goes nowhere,
        // rather than into a window behind it.
        event.accepted = true
      }
    }

    Rectangle {
      id: card
      anchors.centerIn: parent
      width: Math.min(parent.width - Style.space(48), Style.space(440))
      height: body.implicitHeight + Style.space(24) * 2
      radius: Style.cornerRadius
      color: root.background
      border.width: Math.max(1, Style.normalBorderWidth)
      border.color: Util.alpha(root.danger, 0.7)

      // Clicks on the card stay on the card.
      MouseArea { anchors.fill: parent }

      // A strip of the warning colour along the top edge.
      Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: card.border.width
        height: Style.space(3)
        color: root.danger
      }

      Column {
        id: body
        anchors.fill: parent
        anchors.margins: Style.space(24)
        spacing: Style.space(18)

        Row {
          id: header
          width: parent.width
          spacing: Style.space(16)

          Item {
            id: iconSlot
            width: Style.space(48)
            height: Style.space(48)
            anchors.verticalCenter: parent.verticalCenter

            Image {
              id: appIcon
              anchors.fill: parent
              source: root.iconSource
              sourceSize.width: width * 2
              sourceSize.height: height * 2
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              smooth: true
              visible: status === Image.Ready
            }

            Text {
              anchors.centerIn: parent
              visible: !appIcon.visible
              textFormat: Text.PlainText
              text: "󰣆"
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.space(40)
            }
          }

          Column {
            width: header.width - iconSlot.width - header.spacing
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(4)

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: strings.t("eyebrow")
              color: root.danger
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.capitalization: Font.AllUppercase
              font.letterSpacing: Style.space(1)
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: root.appName || strings.t("unnamed")
              color: root.foreground
              font.family: root.fontFamily
              font.pixelSize: Style.font.heading
              font.bold: true
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              visible: text !== ""
              textFormat: Text.PlainText
              text: root.windowTitle
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              wrapMode: Text.Wrap
              maximumLineCount: 2
              elide: Text.ElideRight
            }
          }
        }

        // What else goes with the window.
        Flow {
          id: impact
          width: parent.width
          spacing: Style.space(6)
          visible: root.commands.length > 0 || root.otherWindows > 0

          Text {
            visible: root.commands.length > 0
            height: Style.space(22)
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            text: strings.t("alsoStops")
            color: root.danger
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Repeater {
            model: root.commands
            delegate: Rectangle {
              required property string modelData
              height: Style.space(22)
              width: commandText.implicitWidth + Style.space(14)
              radius: Math.min(Style.cornerRadius, Style.space(4))
              color: Util.alpha(root.danger, 0.12)
              border.width: Style.normalBorderWidth
              border.color: Util.alpha(root.danger, 0.4)

              Text {
                id: commandText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: parent.modelData
                color: root.foreground
                font.family: root.fontFamily
                font.pixelSize: Style.font.caption
              }
            }
          }

          Text {
            visible: root.moreCommands > 0
            height: Style.space(22)
            verticalAlignment: Text.AlignVCenter
            textFormat: Text.PlainText
            text: strings.tn("moreCommands", root.moreCommands).arg(Commons.I18n.formatNumber(root.moreCommands))
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
          }

          Text {
            visible: root.commands.length === 0 && root.otherWindows > 0
            width: impact.width
            textFormat: Text.PlainText
            text: strings.tn("otherWindows", root.otherWindows).arg(Commons.I18n.formatNumber(root.otherWindows))
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Style.font.caption
            wrapMode: Text.Wrap
          }
        }

        Rectangle {
          width: parent.width
          height: Math.max(1, Style.normalBorderWidth)
          color: Util.alpha(root.foreground, 0.1)
        }

        Item {
          width: parent.width
          height: Math.max(hints.implicitHeight, buttons.implicitHeight)

          Column {
            id: hints
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(6)

            Hint { key: "Super " + root.summonKey; action: strings.t("hintClose") }
            Hint { key: "Esc"; action: strings.t("hintKeep") }
          }

          Row {
            id: buttons
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(10)

            ChoiceButton { index: 0; label: strings.t("cancel") }
            ChoiceButton { index: 1; label: strings.t("confirm"); destructive: true }
          }
        }

        // Close, and add the app to the skip list.
        Rectangle {
          id: skipChoice
          readonly property bool selected: root.selectedIndex === 2
          width: parent.width
          height: Style.space(34)
          radius: Style.cornerRadius
          color: selected ? Util.alpha(root.danger, 0.14) : "transparent"
          border.width: Style.normalBorderWidth
          border.color: selected ? root.danger : Util.alpha(root.foreground, 0.12)

          Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
          Behavior on border.color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(10)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(10)

            Keycap { id: skipKey; label: "A"; anchors.verticalCenter: parent.verticalCenter }

            Text {
              width: parent.width - skipKey.width - parent.spacing
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: strings.t("skip").arg(root.appName || strings.t("unnamed"))
              color: skipChoice.selected ? root.foreground : root.muted
              font.family: root.fontFamily
              font.pixelSize: Style.font.body
              font.bold: skipChoice.selected
              elide: Text.ElideRight
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: root.selectedIndex = 2
            onClicked: root.choose(2)
          }
        }
      }
    }
  }
}
