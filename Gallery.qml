import QtQuick
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Catalog.js" as Catalog

Item {
  id: root

  // Set by the shell
  property string omarchyPath: ""
  property var shell: null
  property var manifest: null

  property bool opened: false
  property bool loading: false
  property string raw: ""
  property var themes: []
  property var shownThemes: []
  property string filterText: ""
  property int selectedIndex: 0
  readonly property var selected: shownThemes[selectedIndex] || null

  property string previewKey: ""
  property string previewPath: ""
  property bool previewFailed: false

  property string installingName: ""
  property string status: ""
  property bool statusIsError: false

  readonly property string helper: decodeURIComponent(String(Qt.resolvedUrl("bin/gallery")).replace(/^file:\/\//, ""))
  readonly property color foreground: Commons.Color.menu.text
  readonly property int rowHeight: Math.round(Style.font.title * 1.9)

  function open(payload) {
    opened = true
    status = ""
    setFilter("")
    if (!listProcess.running) {
      loading = true
      listProcess.running = true
    }
    Qt.callLater(function() { keys.forceActiveFocus() })
  }

  function close() { opened = false }

  function dismiss() {
    opened = false
    if (shell && typeof shell.hide === "function") shell.hide((manifest && manifest.id) || "guerremdq.simple-theme-gallery-selector")
  }

  function setThemes(text) {
    if (!text || text === raw) return
    var keep = selected ? selected.slug : ""
    raw = text
    themes = Catalog.parse(text)
    shownThemes = Catalog.filter(themes, filterText)
    var index = shownThemes.findIndex(function(t) { return t.slug === keep })
    select(index < 0 ? 0 : index)
  }

  function setFilter(text) {
    filterText = text
    shownThemes = Catalog.filter(themes, text)
    select(0)
  }

  function select(index) {
    pointerGate.reset()
    selectedIndex = Math.max(0, Math.min(shownThemes.length - 1, index))
    list.positionViewAtIndex(selectedIndex, ListView.Contain)
  }

  function install() {
    if (!selected || installProcess.running) return
    installingName = selected.name
    status = ""
    installProcess.command = [helper, "install", selected.slug, selected.url, selected.commit]
    installProcess.running = true
  }

  // Wait for the cursor to rest, so holding an arrow key doesn't fetch every screenshot
  onSelectedChanged: previewTimer.restart()

  function loadPreview() {
    if (!opened || !selected || previewProcess.running) return
    var key = selected.slug + "/" + selected.commit
    if (key === previewKey) return
    previewKey = key
    previewPath = ""
    previewFailed = false
    previewProcess.command = [helper, "preview", selected.slug, selected.commit]
    previewProcess.running = true
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  PointerMoveGate { id: pointerGate; referenceItem: card }
  Timer { id: previewTimer; interval: 90; onTriggered: root.loadPreview() }

  Process {
    id: listProcess
    command: [root.helper, "list"]
    stdout: StdioCollector { onStreamFinished: root.setThemes(text) }
    onExited: root.loading = false
  }

  Process {
    id: previewProcess
    stdout: StdioCollector { id: previewOut }
    onExited: function(code) {
      if (root.selected && root.previewKey === root.selected.slug + "/" + root.selected.commit) {
        root.previewPath = code === 0 ? previewOut.text.trim() : ""
        root.previewFailed = code !== 0
        // Try again the next time it is selected
        if (code !== 0) root.previewKey = ""
      } else {
        previewTimer.restart()
      }
    }
  }

  Process {
    id: installProcess
    stderr: StdioCollector { id: installErrors }
    onExited: function(code) {
      root.statusIsError = code !== 0
      if (code === 0) {
        root.status = strings.t("installed").arg(root.installingName)
      } else {
        const reason = installErrors.text.trim().split("\n").pop().slice(0, 160)
        root.status = strings.t("installFailed").arg(root.installingName) + (reason ? " " + reason : "")
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: root.foreground
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.title
    elide: Text.ElideRight
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "omarchy-simple-theme-gallery-selector"

    Rectangle { anchors.fill: parent; color: Commons.Color.menu.scrim }
    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }

    BorderSurface {
      id: card
      anchors.centerIn: parent
      width: Math.min(Style.space(1240), panel.width - Style.gapsOut * 4)
      height: Math.min(Style.space(660), panel.height - Style.gapsOut * 4)
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, Math.max(1, Style.space(2)))
      padding: Style.spacing.panelPadding

      MouseArea { anchors.fill: parent }

      Item {
        id: keys
        focus: true
        Keys.onPressed: function(event) {
          var page = Math.max(1, Math.floor(list.height / root.rowHeight) - 1)
          event.accepted = true
          if (event.key === Qt.Key_Escape) root.filterText ? root.setFilter("") : root.dismiss()
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.install()
          else if (event.key === Qt.Key_Up) root.select(root.selectedIndex - 1)
          else if (event.key === Qt.Key_Down) root.select(root.selectedIndex + 1)
          else if (event.key === Qt.Key_PageUp) root.select(root.selectedIndex - page)
          else if (event.key === Qt.Key_PageDown) root.select(root.selectedIndex + page)
          else if (event.key === Qt.Key_Home) root.select(0)
          else if (event.key === Qt.Key_End) root.select(root.shownThemes.length - 1)
          else if (Util.editsFilter(event, root.filterText)) root.setFilter(Util.editedFilter(event, root.filterText))
          else if (event.text.length === 1 && event.text >= " " && event.text !== "\x7f"
              && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            root.setFilter(root.filterText + event.text)
          else event.accepted = false
        }
      }

      Item {
        anchors.fill: parent
        anchors.topMargin: card.contentTopInset
        anchors.rightMargin: card.contentRightInset
        anchors.bottomMargin: card.contentBottomInset
        anchors.leftMargin: card.contentLeftInset

        Item {
          id: side
          anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
          width: Math.round(parent.width * 0.26)

          Label {
            id: search
            anchors { left: parent.left; right: parent.right; top: parent.top }
            text: root.filterText || strings.t("search")
            opacity: root.filterText ? 1 : 0.58
            font.pixelSize: Style.font.heading
          }

          Label {
            id: countLabel
            anchors { left: parent.left; right: parent.right; top: search.bottom; topMargin: Style.spacing.sm }
            text: strings.tn("count", root.shownThemes.length).arg(Commons.I18n.formatNumber(root.shownThemes.length))
            opacity: root.themes.length ? 0.58 : 0
            font.pixelSize: Style.font.body
          }

          ListView {
            id: list
            anchors { left: parent.left; right: parent.right; top: countLabel.bottom; topMargin: Style.spacing.lg; bottom: parent.bottom }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shownThemes

            delegate: Rectangle {
              id: row
              required property int index
              required property var modelData
              readonly property bool current: index === root.selectedIndex
              width: ListView.view.width
              height: root.rowHeight
              radius: Style.cornerRadius
              color: current ? Commons.Color.menu.selectedBackground : "transparent"

              Label {
                anchors { left: parent.left; right: parent.right; margins: Style.spacing.lg; verticalCenter: parent.verticalCenter }
                text: row.modelData.name
                color: row.current ? Commons.Color.menu.selectedText : root.foreground
              }

              MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onPositionChanged: function(event) { if (pointerGate.moved(mouse, event)) root.selectedIndex = row.index }
                onClicked: root.selectedIndex = row.index
                onDoubleClicked: { root.selectedIndex = row.index; root.install() }
              }
            }
          }
        }

        Item {
          anchors { left: side.right; leftMargin: Style.spacing.panelPadding; right: parent.right; top: parent.top; bottom: parent.bottom }

          Item {
            id: frame
            anchors { left: parent.left; right: parent.right; top: parent.top; bottom: link.top; bottomMargin: Style.spacing.lg }

            Image {
              id: image
              anchors.fill: parent
              visible: root.selected !== null
              source: root.opened ? Util.fileUrl(root.previewPath) : ""
              sourceSize.width: 1200
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }

            Label {
              anchors.centerIn: parent
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.Wrap
              opacity: 0.7
              text: {
                if (!root.themes.length) return strings.t(root.loading ? "loading" : "loadFailed")
                if (!root.shownThemes.length) return strings.t("noMatches").arg(root.filterText)
                return root.previewFailed || image.status === Image.Error ? strings.t("noPreview") : ""
              }
            }
          }

          Label {
            id: link
            anchors { left: parent.left; right: parent.right; bottom: message.top; bottomMargin: Style.spacing.sm }
            text: root.selected ? root.selected.url : ""
            opacity: 0.58
            font.pixelSize: Style.font.body
          }

          Label {
            id: message
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            text: installProcess.running ? strings.t("installing").arg(root.installingName) : root.status || strings.t("hint")
            color: root.statusIsError && root.status && !installProcess.running ? Commons.Color.urgent : root.foreground
          }
        }
      }
    }
  }
}
