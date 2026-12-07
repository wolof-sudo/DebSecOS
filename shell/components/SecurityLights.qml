// Security panel: four lights (encrypted, updates, firewall, Secure Boot).
// Icon + light only (rule 20); the meaning is the tooltip and the accessible name.
// Clicking a light that is not "ok" opens the fix (Settings page or debsecos-diskguard).
import QtQuick
import QtQuick.Controls
import "."

Row {
    spacing: Theme.space * 2
    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("Security")

    component Light: AbstractButton {
        id: light
        required property string iconName
        required property string label
        required property string state      // ok | warn | off | unknown
        implicitWidth: Theme.space * 5
        implicitHeight: Theme.space * 5
        hoverEnabled: true
        readonly property string stateText: state === "ok" ? qsTr("on") : state === "warn" ? qsTr("needs attention") : state === "off" ? qsTr("off") : qsTr("unknown")
        Accessible.name: label + ", " + stateText
        Tip { shown: light.hovered || light.visualFocus; immediate: light.visualFocus; text: light.Accessible.name }
        contentItem: Item {
            Image {
                anchors.centerIn: parent
                source: Qt.resolvedUrl("../icons/" + light.iconName + ".svg")
                sourceSize: Qt.size(20, 20)
            }
            Rectangle {
                width: Theme.space; height: Theme.space; radius: width / 2
                anchors { right: parent.right; top: parent.top }
                // rule 21: no badge unless something needs action, so "ok" shows the icon alone
                color: light.state === "warn" ? Theme.warning : Theme.danger
                visible: light.state === "warn" || light.state === "off"
            }
        }
    }

    Light { iconName: "lock"; label: qsTr("Disk encrypted"); state: SecurityState.encrypted }
    Light { iconName: "update"; label: qsTr("Security updates"); state: SecurityState.updates }
    Light { iconName: "shield"; label: qsTr("Firewall"); state: SecurityState.firewall }
    Light { iconName: "chip"; label: qsTr("Secure Boot"); state: SecurityState.secureboot }
}
