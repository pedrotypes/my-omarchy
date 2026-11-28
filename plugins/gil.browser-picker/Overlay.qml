import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Ui

// The browser picker's list, in the gil.herdr overlay's shape (the same
// surface, row, and font tokens as the keybindings screen). The router entry
// omarchy-browser.desktop, the default http/https handler, runs
// `browser-picker summon %U`, so a link any app opens through xdg-open or the
// portal lands here instead of in the default browser. Up/Down or j/k move,
// Enter opens the link in the browser under the cursor (the choice is
// remembered for the next open), Esc or a click outside closes.
// Summon with: omarchy-shell shell summon gil.browser-picker '{"urls":["https://omarchy.org"]}'
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property int cursor: 0
  // Place the cursor on the remembered browser once the scan answers.
  property bool placeOnScan: false
  property var urls: []
  readonly property string urlText: root.urls.length > 0 ? String(root.urls[0]) : ""

  property var browsers: []
  property string lastId: ""
  property string defaultId: ""

  readonly property string script: Qt.resolvedUrl("browser-picker").toString().replace("file://", "")

  // The [menu] surface tokens, like omarchy.menu and the gil.herdr overlay.
  property color background: Color.menu.background
  property color foreground: Color.menu.text
  property var borderSpec: Border.surfaceSpec("menu", "border", Color.menu.border, Math.max(1, Style.space(2)))
  property color scrim: Color.menu.scrim
  property color selectedBackground: Color.menu.selectedBackground
  property color selectedText: Color.menu.selectedText
  property var selectedBorderSpec: Border.surfaceSpec("menu", "selected-border", Color.menu.selectedBorder, 0)
  readonly property int cornerRadius: Style.cornerRadius
  property string fontFamily: Style.font.menuFamily
  property int contentMargin: Style.spacing.panelPadding
  property int contentSpacing: Style.spacing.md
  property int headerHeight: Math.max(Style.space(34), Style.font.title + Style.spacing.controlPaddingY * 2)
  property int rowHeight: Math.max(Style.space(58), Style.font.body + Style.font.caption + Style.spacing.rowPaddingX * 2)
  property int rowSpacing: Style.space(2)
  property int cardWidth: Math.min(Style.space(800), panel.width - Style.gapsOut * 2)
  readonly property int listHeight: browsers.length === 0 ? rowHeight
    : browsers.length * rowHeight + (browsers.length - 1) * rowSpacing
  readonly property int urlHeight: urlLine.visible ? urlLine.implicitHeight + contentSpacing : 0
  // The card's insets include its border, not just the padding; leaving the
  // border out makes the list a few pixels short, so it scrolls on every move.
  property int cardHeight: Math.min(card.contentTopInset + card.contentBottomInset + headerHeight + contentSpacing
                                     + urlHeight + listHeight, Math.round(panel.height * 0.8))

  function indexForId(id) {
    if (!id) return -1
    for (var i = 0; i < browsers.length; i++)
      if (browsers[i].id === id) return i
    return -1
  }

  // AppLibrary's themed lookup: the icon name from the entry, or a generic
  // executable icon. Icons installed after the shell started resolve because
  // iconPath falls back to Qt's themed lookup.
  function iconSource(icon) {
    var value = String(icon || "")
    if (value.length === 0) return ""
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    var themed = Quickshell.iconPath(value, true)
    if (themed.length > 0) return themed
    return Quickshell.iconPath("application-x-executable", true)
  }

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(String(payloadJson || "{}")) || {} } catch (e) { payload = {} }
    var list = payload ? payload.urls : null
    root.urls = Array.isArray(list) ? list.map(function(u) { return String(u) }) : []
    cursor = 0
    placeOnScan = true
    opened = true
    if (!scan.running) scan.running = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() { opened = false }

  function dismiss() {
    opened = false
    if (shell && typeof shell.hide === "function") shell.hide((manifest && manifest.id) || "gil.browser-picker")
  }

  function move(delta) {
    if (browsers.length === 0) return
    placeOnScan = false
    cursor = Math.max(0, Math.min(browsers.length - 1, cursor + delta))
    // Scrolls only when the list is taller than the card allows.
    list.positionViewAtIndex(cursor, ListView.Contain)
  }

  function activate(index) {
    var browser = browsers[index]
    if (!browser) return
    dismiss()
    Quickshell.execDetached([script, "open", browser.id].concat(urls))
  }

  onBrowsersChanged: if (cursor >= browsers.length) cursor = Math.max(0, browsers.length - 1)

  Process {
    id: scan
    command: [root.script, "list"]
    stdout: SplitParser {
      onRead: function(line) {
        var data = null
        try { data = JSON.parse(line) } catch (e) { return }
        root.browsers = Array.isArray(data.browsers) ? data.browsers : []
        root.lastId = String(data.last || "")
        root.defaultId = String(data.default || "")
        if (root.placeOnScan) {
          root.placeOnScan = false
          var start = root.indexForId(root.lastId)
          if (start < 0) start = root.indexForId(root.defaultId)
          root.cursor = Math.max(0, start)
        }
      }
    }
  }

  PanelWindow {
    id: panel
    visible: root.opened
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "gil-browser-picker"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    Rectangle {
      anchors.fill: parent
      color: root.scrim
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      radius: root.cornerRadius
      anchors.centerIn: parent
      color: root.background
      borderSpec: root.borderSpec
      padding: root.contentMargin

      MouseArea { anchors.fill: parent; onClicked: {} }

      Item {
        id: keyCatcher
        anchors.fill: parent
        focus: true

        Keys.priority: Keys.BeforeItem
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape || event.key === Qt.Key_Q) {
            root.dismiss()
          } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
            root.move(-1)
          } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
            root.move(1)
          } else if (event.key === Qt.Key_Home || event.key === Qt.Key_G && !(event.modifiers & Qt.ShiftModifier)) {
            root.move(-root.browsers.length)
          } else if (event.key === Qt.Key_End || event.key === Qt.Key_G) {
            root.move(root.browsers.length)
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            root.activate(root.cursor)
          } else {
            return
          }
          event.accepted = true
        }
      }

      Column {
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset
        spacing: root.contentSpacing

        Item {
          width: parent.width
          height: root.headerHeight

          Text {
            textFormat: Text.PlainText
            anchors.left: parent.left
            anchors.right: hint.left
            anchors.verticalCenter: parent.verticalCenter
            text: "Open link in"
            color: root.foreground
            opacity: 0.58
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
            elide: Text.ElideRight
          }

          Text {
            id: hint
            textFormat: Text.PlainText
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: "j/k  enter  esc"
            color: root.foreground
            opacity: 0.4
            font.family: root.fontFamily
            font.pixelSize: Style.font.bodySmall
          }
        }

        Text {
          id: urlLine
          textFormat: Text.PlainText
          visible: root.urlText.length > 0
          width: parent.width
          height: visible ? implicitHeight : 0
          text: root.urlText
          color: root.foreground
          opacity: 0.52
          font.family: root.fontFamily
          font.pixelSize: Style.font.bodySmall
          elide: Text.ElideMiddle
        }

        Item {
          width: parent.width
          height: Math.max(0, parent.height - root.headerHeight - root.contentSpacing - root.urlHeight)

          Text {
            visible: root.browsers.length === 0
            anchors.left: parent.left
            anchors.leftMargin: Style.space(18)
            height: root.rowHeight
            verticalAlignment: Text.AlignVCenter
            text: "No installed browsers found."
            color: root.foreground
            opacity: 0.58
            font.family: root.fontFamily
            font.pixelSize: Style.font.heading
          }

          ListView {
            id: list
            anchors.fill: parent
            model: root.browsers
            clip: true
            spacing: root.rowSpacing
            boundsBehavior: Flickable.StopAtBounds

            delegate: BorderSurface {
              id: row
              required property var modelData
              required property int index
              readonly property bool hasCursor: row.index === root.cursor

              width: ListView.view.width
              height: root.rowHeight
              radius: root.cornerRadius
              color: row.hasCursor ? root.selectedBackground : "transparent"
              borderSpec: row.hasCursor ? root.selectedBorderSpec : Border.none()

              Item {
                id: iconSlot
                width: Style.space(36)
                height: parent.height
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)

                SizedImage {
                  anchors.centerIn: parent
                  width: Style.space(26)
                  height: Style.space(26)
                  url: root.iconSource(row.modelData.icon)
                }
              }

              Column {
                anchors.left: iconSlot.right
                anchors.leftMargin: Style.space(6)
                anchors.right: tagText.left
                anchors.rightMargin: Style.space(12)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(3)

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  text: row.modelData.name
                  color: row.hasCursor ? root.selectedText : root.foreground
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.heading
                  font.weight: Font.Medium
                  elide: Text.ElideRight
                }

                Text {
                  textFormat: Text.PlainText
                  width: parent.width
                  text: row.modelData.comment
                  color: row.hasCursor ? root.selectedText : root.foreground
                  opacity: 0.52
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.bodySmall
                  elide: Text.ElideRight
                }
              }

              Text {
                id: tagText
                textFormat: Text.PlainText
                visible: row.modelData.id === root.defaultId
                anchors.right: parent.right
                anchors.rightMargin: Style.space(16)
                anchors.verticalCenter: parent.verticalCenter
                text: "default"
                color: row.hasCursor ? root.selectedText : root.foreground
                opacity: 0.4
                font.family: root.fontFamily
                font.pixelSize: Style.font.bodySmall
              }

              MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: root.cursor = row.index
                onClicked: root.activate(row.index)
              }
            }
          }
        }
      }
    }
  }
}
