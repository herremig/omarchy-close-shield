import Quickshell
import Quickshell.Hyprland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Stands between Super + W and the focused window: the key opens this
// question instead of closing the window. Pressing Super + W a second time
// (the bind summons this overlay again while it is open), or choosing Close,
// closes the window; Escape, a click outside or Keep open leaves it be.
// Keep open is selected first, so an Enter typed by reflex after a stray
// press keeps the window.
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property string address: ""
  property string windowName: ""

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function open(payloadJson) {
    // A second Super + W while the question is up is the answer.
    if (root.opened) {
      root.confirm()
      return
    }

    var window = Hyprland.activeToplevel
    var address = window ? Model.normalizedAddress(window.address) : ""
    if (!address) {
      root.dismiss()
      return
    }

    var appId = window.wayland ? window.wayland.appId : ""
    root.address = address
    root.windowName = Model.windowName(window.title, appId)
    dialog.selectedIndex = 0
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
  }

  function dismiss() {
    root.opened = false
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "herremig.close-guard")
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

  // The window may close on its own while the question is up.
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (!root.opened || event.name !== "closewindow") return
      if (Model.normalizedAddress(event.data) === root.address) root.dismiss()
    }
  }

  OverlayWindow {
    id: overlay
    shown: root.opened

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.priority: Keys.BeforeItem
      Keys.onPressed: function(event) {
        dialog.handleKey(event)
        // Everything else typed while the question is up goes nowhere,
        // rather than into a window behind it.
        event.accepted = true
      }

      ConfirmDialog {
        id: dialog
        anchors.fill: parent
        opened: root.opened
        message: root.windowName
          ? strings.t("question").arg(root.windowName)
          : strings.t("questionUnnamed")
        cancelText: strings.t("cancel")
        confirmText: strings.t("confirm")
        selectedIndex: 0
        onCanceled: root.dismiss()
        onConfirmed: root.confirm()
      }

      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.verticalCenter
        anchors.topMargin: Style.space(90)
        text: strings.t("hint")
        color: Commons.Color.foreground
        opacity: 0.6
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
