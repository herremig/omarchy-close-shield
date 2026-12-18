import Quickshell
import Quickshell.Io
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// A shield in the bar. Clicking it lists the apps that close without asking
// (added with "Close, and don't ask again" on the close card), each with an
// Ask again button that takes it off the list.
BarWidget {
  id: root
  moduleName: "herremig.close-shield"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  function close() { root.popupOpen = false }

  readonly property color textColor: Commons.Color.popups.text
  readonly property color muted: Util.alpha(root.textColor, 0.6)

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  SkipList { id: skipList }

  // `omarchy-shell close-shield toggle` (or open, close) shows the list from a
  // key binding as well as from a click.
  IpcHandler {
    target: "close-shield"
    function toggle(): void { root.popupOpen = !root.popupOpen }
    function open(): void { root.popupOpen = true }
    function close(): void { root.popupOpen = false }
  }

  function iconFor(entry, appId) {
    var candidates = [entry ? entry.icon : "", appId, String(appId || "").toLowerCase()]
    for (var i = 0; i < candidates.length; i++) {
      if (!candidates[i]) continue
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return ""
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // md-shield_check while apps skip the question, md-shield otherwise.
    text: skipList.apps.length > 0 ? "󰕥" : "󰒘"
    tooltipText: root.popupOpen ? "" : strings.t("barName")
    onPressed: function(mouseButton) { root.popupOpen = !root.popupOpen }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(10)

      // What the plugin does, for whoever finds the shield on the bar.
      Column {
        width: parent.width
        spacing: Style.space(4)

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("barName")
          color: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("about")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.Wrap
          lineHeight: 1.15
        }
      }

      Rectangle {
        width: parent.width
        height: Math.max(1, Style.normalBorderWidth)
        color: Util.alpha(root.textColor, 0.1)
      }

      Column {
        width: parent.width
        spacing: Style.space(2)

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: strings.t("listTitle")
          color: root.textColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.bold: true
        }

        Text {
          width: parent.width
          textFormat: Text.PlainText
          text: skipList.apps.length > 0
            ? strings.tn("listCount", skipList.apps.length).arg(Commons.I18n.formatNumber(skipList.apps.length))
            : strings.t("listEmpty")
          color: root.muted
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          wrapMode: Text.Wrap
        }
      }

      Repeater {
        model: skipList.apps

        delegate: Item {
          id: row
          required property string modelData
          readonly property var entry: DesktopEntries.heuristicLookup(modelData)
          readonly property string name: Model.labels("", entry ? entry.name : "", modelData).app || modelData

          width: column.width
          height: Math.max(Style.space(36), askAgain.implicitHeight)

          Item {
            id: iconSlot
            width: Style.space(28)
            height: Style.space(28)
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter

            Image {
              id: appIcon
              anchors.fill: parent
              source: root.iconFor(row.entry, row.modelData)
              sourceSize.width: width * 2
              sourceSize.height: height * 2
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              visible: status === Image.Ready
            }

            Text {
              anchors.centerIn: parent
              visible: !appIcon.visible
              textFormat: Text.PlainText
              text: "󰣆"
              color: root.muted
              font.family: Style.font.family
              font.pixelSize: Style.space(22)
            }
          }

          Column {
            anchors.left: iconSlot.right
            anchors.leftMargin: Style.space(10)
            anchors.right: askAgain.left
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: row.name
              color: root.textColor
              font.family: Style.font.family
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              visible: row.name !== row.modelData
              textFormat: Text.PlainText
              text: row.modelData
              color: root.muted
              font.family: Style.font.family
              font.pixelSize: Style.font.caption
              elide: Text.ElideMiddle
            }
          }

          Button {
            id: askAgain
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("askAgain")
            bordered: true
            foreground: root.textColor
            fontSize: Style.font.caption
            onClicked: skipList.remove(row.modelData)
          }
        }
      }
    }
  }
}
