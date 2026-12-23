import QtQuick
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "guerremdq.simple-theme-gallery-selector"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰸌"
    tooltipText: strings.t("title")
    onPressed: if (root.bar) root.bar.run("omarchy-shell shell toggle guerremdq.simple-theme-gallery-selector '{}'")
  }
}
