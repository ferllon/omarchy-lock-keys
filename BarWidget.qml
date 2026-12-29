import QtQuick
import QtQml
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "ferllon.lock-keys"

  readonly property var lockService: root.bar && root.bar.shell && typeof root.bar.shell.serviceFor === "function"
    ? root.bar.shell.serviceFor(root.moduleName) : null

  // Overridable via `omarchy agent look plugin --set capsLock=true --set numLock=true`
  // when rendered standalone without the background service.
  property bool capsLock: false
  property bool numLock: false
  property bool popupOpen: false

  readonly property bool showOsd: root.setting("showOsd", true) === true
  readonly property bool showCaps: root.setting("showCaps", true) === true
  readonly property bool showNum: root.setting("showNum", true) === true
  readonly property bool onlyWhenActive: root.setting("onlyWhenActive", true) === true
  readonly property bool useTextStyle: String(root.setting("style", "icons")) === "text"

  readonly property bool capsVisible: root.showCaps && (!root.onlyWhenActive || root.capsLock)
  readonly property bool numVisible: root.showNum && (!root.onlyWhenActive || root.numLock)
  readonly property bool hasVisibleIndicator: root.capsVisible || root.numVisible

  visible: root.hasVisibleIndicator
  implicitWidth: layout.implicitWidth
  implicitHeight: layout.implicitHeight
  onHasVisibleIndicatorChanged: if (!hasVisibleIndicator) root.popupOpen = false

  Binding {
    target: root
    property: "capsLock"
    value: root.lockService ? root.lockService.capsLock : false
    when: root.lockService !== null
  }

  Binding {
    target: root
    property: "numLock"
    value: root.lockService ? root.lockService.numLock : false
    when: root.lockService !== null
  }

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function close() {
    root.popupOpen = false
  }

  function saveSetting(key, value) {
    var next = Object.assign({}, root.settings || {})
    next[key] = value
    root.settings = next
    if (root.bar && root.bar.shell && typeof root.bar.shell.updateEntryInline === "function") {
      root.bar.shell.updateEntryInline(root.moduleName, next)
    }
  }

  Grid {
    id: layout
    anchors.centerIn: parent
    columns: root.vertical ? 1 : 2
    rowSpacing: 0
    columnSpacing: 0

    WidgetButton {
      id: capsButton
      visible: root.capsVisible
      bar: root.bar
      text: root.useTextStyle ? strings.t("bar.capsShort") : "󰪛"
      fontSize: root.useTextStyle ? Style.font.caption : Style.font.body
      horizontalMargin: 5
      centerFigures: root.useTextStyle
      active: root.capsLock
      dimmed: !root.capsLock
      tooltipText: root.capsLock ? strings.t("tooltip.capsOn") : strings.t("tooltip.capsOff")
      onPressed: function(mouseButton) {
        if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      }
    }

    WidgetButton {
      id: numButton
      visible: root.numVisible
      bar: root.bar
      text: root.useTextStyle ? strings.t("bar.numShort") : "󰎠"
      fontSize: root.useTextStyle ? Style.font.caption : Style.font.body
      horizontalMargin: 5
      centerFigures: root.useTextStyle
      active: false
      dimmed: !root.numLock
      tooltipText: root.numLock ? strings.t("tooltip.numOn") : strings.t("tooltip.numOff")
      onPressed: function(mouseButton) {
        if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(288))
    contentHeight: popup.fittedContentHeight(contentColumn.implicitHeight)

    Column {
      id: contentColumn
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("popup.title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Row {
        width: parent.width
        spacing: Style.space(8)

        Rectangle {
          width: Math.floor((parent.width - Style.space(8)) / 2)
          height: Style.space(44)
          radius: Style.cornerRadius
          color: root.capsLock
            ? Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.18)
            : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.06)
          border.width: 1
          border.color: root.capsLock
            ? Qt.rgba(Commons.Color.urgent.r, Commons.Color.urgent.g, Commons.Color.urgent.b, 0.5)
            : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.14)

          Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

          Row {
            anchors.centerIn: parent
            spacing: Style.space(6)

            Text {
              textFormat: Text.PlainText
              text: "󰪛"
              color: root.capsLock ? Commons.Color.urgent : Commons.Color.popups.text
              opacity: root.capsLock ? 1.0 : 0.45
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              Text {
                textFormat: Text.PlainText
                text: "Caps Lock"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.capsLock ? strings.t("status.on") : strings.t("status.off")
                color: root.capsLock ? Commons.Color.urgent : Commons.Color.popups.text
                opacity: root.capsLock ? 1.0 : 0.55
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }
        }

        Rectangle {
          width: Math.floor((parent.width - Style.space(8)) / 2)
          height: Style.space(44)
          radius: Style.cornerRadius
          color: root.numLock
            ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.18)
            : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.06)
          border.width: 1
          border.color: root.numLock
            ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.5)
            : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.14)

          Behavior on color { ColorAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

          Row {
            anchors.centerIn: parent
            spacing: Style.space(6)

            Text {
              textFormat: Text.PlainText
              text: "󰎠"
              color: root.numLock ? Commons.Color.accent : Commons.Color.popups.text
              opacity: root.numLock ? 1.0 : 0.45
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              anchors.verticalCenter: parent.verticalCenter
              Text {
                textFormat: Text.PlainText
                text: "Num Lock"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                font.bold: true
              }
              Text {
                textFormat: Text.PlainText
                text: root.numLock ? strings.t("status.on") : strings.t("status.off")
                color: root.numLock ? Commons.Color.accent : Commons.Color.popups.text
                opacity: root.numLock ? 1.0 : 0.55
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }
        }
      }

      PanelSeparator {
        width: parent.width
        foreground: Commons.Color.popups.text
      }

      Toggle {
        width: parent.width
        label: strings.t("setting.showOsd")
        description: strings.t("setting.showOsdDesc")
        checked: root.showOsd
        foreground: Commons.Color.popups.text
        onClicked: root.saveSetting("showOsd", !root.showOsd)
      }

      Toggle {
        width: parent.width
        label: strings.t("setting.onlyWhenActive")
        description: strings.t("setting.onlyWhenActiveDesc")
        checked: root.onlyWhenActive
        foreground: Commons.Color.popups.text
        onClicked: root.saveSetting("onlyWhenActive", !root.onlyWhenActive)
      }

      Toggle {
        width: parent.width
        label: strings.t("setting.textStyle")
        description: strings.t("setting.textStyleDesc")
        checked: root.useTextStyle
        foreground: Commons.Color.popups.text
        onClicked: root.saveSetting("style", root.useTextStyle ? "icons" : "text")
      }
    }
  }
}
