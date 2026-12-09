/*
 * Horizon Setup — Horizon Account (facoltativo): con l'account il tablet compare tra i dispositivi del PC
 * (Horizon Kinect), e nome, foto, colore e sfondo si sincronizzano. "Più tardi" salta la pagina;
 * si accede anche dopo da Impostazioni → Horizon.
 * Usa /usr/share/horizon/apps/common/hzaccount.py (lo stesso client del PC) con pyotherside.
 * GPL-3.0, come Lomiri.
 */
import QtQuick 2.15
import Lomiri.Components 1.3
import io.thp.pyotherside 1.4
import Wizard 0.1
import ".." as LocalComponents

LocalComponents.Page {
    id: accountPage
    objectName: "horizonAccountPage"
    title: "Horizon Account"
    forwardButtonSourceComponent: forwardButton
    onlyOnInstall: true

    property bool busy: false
    property string message: ""
    property bool done: false

    Python {
        id: py
        Component.onCompleted: {
            addImportPath("/usr/share/horizon/apps/common");
            importModule("hzaccount", function () {
                call("hzaccount.default_server", [], function (s) { if (s) server.text = s; });
            });
        }
        onError: { accountPage.busy = false; accountPage.message = "Errore: " + traceback.split("\n").slice(-2).join(" ") }
    }

    function login() {
        busy = true; message = "";
        py.call("hzaccount.login", [server.text, email.text, password.text, null], function () {
            busy = false; done = true; message = "Accesso fatto: il tablet è collegato al tuo account.";
        });
    }

    Flickable {
        anchors { fill: content; leftMargin: accountPage.leftMargin; rightMargin: accountPage.rightMargin
                  topMargin: accountPage.customMargin }
        contentHeight: col.height
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: units.gu(2)
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                color: textColor
                text: "Con Horizon Account il tablet compare tra i tuoi dispositivi sul PC (Horizon Kinect) e porta con sé nome, foto, colore e sfondo. È facoltativo: puoi accedere anche dopo da Impostazioni → Horizon."
            }
            LocalComponents.WizardTextField {
                id: server
                width: parent.width
                placeholderText: "Indirizzo del server (es. https://account.esempio.it)"
                inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoPredictiveText
                enabled: !accountPage.done
            }
            LocalComponents.WizardTextField {
                id: email
                width: parent.width
                placeholderText: "Email"
                inputMethodHints: Qt.ImhEmailCharactersOnly | Qt.ImhNoPredictiveText
                enabled: !accountPage.done
            }
            LocalComponents.WizardTextField {
                id: password
                width: parent.width
                placeholderText: "Password"
                echoMode: TextInput.Password
                enabled: !accountPage.done
                onAccepted: if (!accountPage.busy) accountPage.login()
            }
            Button {
                text: accountPage.busy ? "Accesso…" : "Accedi"
                color: "#cc4df0"
                enabled: !accountPage.busy && !accountPage.done && server.text && email.text && password.text
                onClicked: accountPage.login()
            }
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                visible: accountPage.message !== ""
                color: accountPage.done ? okColor : errorColor
                text: accountPage.message
            }
        }
    }

    Component {
        id: forwardButton
        LocalComponents.StackButton {
            text: accountPage.done ? i18n.tr("Next") : "Più tardi"
            onClicked: pageStack.next()
        }
    }
}
