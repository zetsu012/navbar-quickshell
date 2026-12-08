import QtQuick
import QtQuick.Layouts

// Wi-Fi page of the panel: network list, plus a credentials form that covers
// every security type NetworkManager supports (see wifi.py).
ColumnLayout {
    id: page

    property real maxHeight: 600
    signal back

    spacing: 12

    // ------------------------------------------------------------ form state
    QtObject {
        id: form
        property bool open: false
        property bool hidden: false        // typing the SSID by hand
        property string ssid: ""
        property string kind: "psk"
        property string eap: "peap"
        property string phase2: "mschapv2"
        property string peapVer: "auto"
        property string ca: "system"       // system | file | none
        property string wepKeyType: "key"
        property string wepIndex: "0"
        property string wepAuth: "open"
        property string fastProvisioning: "1"
        property string problem: ""        // validation message
    }

    readonly property bool isEnterprise: ["eap", "eap192", "dynwep"].includes(form.kind)
    readonly property string eapMethod: form.kind === "eap192" ? "tls" : form.eap
    readonly property bool busy: Wifi.busySsid !== ""

    function phase2Options(eap) {
        if (eap === "peap") return [
            { value: "mschapv2", text: "MSCHAPv2" }, { value: "gtc", text: "GTC" }, { value: "md5", text: "MD5" }];
        if (eap === "ttls") return [
            { value: "pap", text: "PAP" }, { value: "chap", text: "CHAP" }, { value: "mschap", text: "MSCHAP" },
            { value: "mschapv2", text: "MSCHAPv2" }, { value: "eap-mschapv2", text: "EAP-MSCHAPv2" },
            { value: "eap-gtc", text: "EAP-GTC" }, { value: "eap-md5", text: "EAP-MD5" }];
        if (eap === "fast") return [{ value: "gtc", text: "GTC" }, { value: "mschapv2", text: "MSCHAPv2" }];
        return [];
    }

    function openForm(ssid, kind, hidden) {
        form.ssid = ssid;
        form.hidden = hidden;
        form.kind = kind === "none" && hidden ? "psk" : kind;
        form.eap = "peap";
        form.phase2 = "mschapv2";
        form.peapVer = "auto";
        form.ca = "system";
        form.wepKeyType = "key";
        form.wepIndex = "0";
        form.wepAuth = "open";
        form.fastProvisioning = "1";
        form.problem = "";
        for (const f of [ssidField, identityField, passwordField, anonField, domainField,
                         caField, clientCertField, keyField, keyPassField, pacField])
            f.text = "";
        ssidField.text = hidden ? "" : ssid;
        form.open = true;
        Qt.callLater(() => (hidden ? ssidField : Wifi.needsCredentials(form.kind)
            ? (isEnterprise || form.kind === "leap" ? identityField : passwordField) : ssidField)
            .inputItem.forceActiveFocus());
    }

    function closeForm() { form.open = false; form.problem = ""; }

    // Called by the panel on Escape.
    function handleEscape() {
        if (form.open) { closeForm(); return true; }
        return false;
    }

    function clicked(n) {
        if (busy) return;
        if (n.state === "connected") return;
        if (n.saved) Wifi.connect({ ssid: n.ssid, uuid: n.saved });
        else if (Wifi.needsCredentials(n.kind)) openForm(n.ssid, n.kind, false);
        else Wifi.connect({ ssid: n.ssid, kind: n.kind });
    }

    function validate() {
        const k = form.kind, pw = passwordField.text;
        if (ssidField.text === "") return "Enter the network name (SSID).";
        if (k === "psk" || k === "sae") {
            if (k === "psk" && !(pw.length >= 8 && pw.length <= 63) && !/^[0-9a-fA-F]{64}$/.test(pw))
                return "WPA passwords are 8–63 characters (or a 64-digit hex key).";
            if (k === "sae" && pw.length < 1) return "Enter the password.";
        }
        if (k === "wep" && form.wepKeyType === "key"
                && ![5, 13].includes(pw.length) && !/^([0-9a-fA-F]{10}|[0-9a-fA-F]{26})$/.test(pw))
            return "WEP keys are 5 or 13 characters, or 10 or 26 hex digits.";
        if (k === "wep" && form.wepKeyType === "passphrase" && pw === "") return "Enter the passphrase.";
        if (k === "leap" && (identityField.text === "" || pw === "")) return "Enter username and password.";
        if (isEnterprise) {
            if (identityField.text === "") return "Enter your identity (username).";
            if (eapMethod === "tls") {
                if (keyField.text === "") return "Choose your private key (or .p12 file).";
                if (clientCertField.text === "" && !/\.(p12|pfx)$/i.test(keyField.text))
                    return "Choose your user certificate.";
            } else if (pw === "") return "Enter your password.";
            if (form.ca === "file" && ["peap", "ttls", "tls"].includes(eapMethod) && caField.text === "")
                return "Choose the CA certificate, or pick another option.";
        }
        return "";
    }

    function submit() {
        if (busy) return;
        form.problem = validate();
        if (form.problem !== "") return;
        const tlsLike = ["peap", "ttls", "tls"].includes(eapMethod);
        Wifi.connect({
            ssid: ssidField.text,
            hidden: form.hidden,
            kind: form.kind,
            password: passwordField.text,
            identity: identityField.text,
            anonIdentity: anonField.text,
            eap: eapMethod,
            phase2: form.phase2,
            peapVer: form.peapVer === "auto" ? "" : form.peapVer,
            systemCa: tlsLike && form.ca === "system",
            caCert: tlsLike && form.ca === "file" ? caField.text : "",
            domain: tlsLike ? domainField.text : "",
            clientCert: clientCertField.text,
            privateKey: keyField.text,
            keyPassword: keyPassField.text,
            fastProvisioning: form.fastProvisioning,
            pacFile: pacField.text,
            wepKeyType: form.wepKeyType,
            wepIndex: parseInt(form.wepIndex),
            wepAuth: form.wepAuth
        });
    }

    Connections {
        target: Wifi
        function onConnected(ssid) { if (form.open && ssid === ssidField.text) page.closeForm(); }
        // A saved profile that fails (e.g. password changed): ask for credentials again.
        function onConnectFailed(ssid, error) {
            if (form.open) return;
            const n = Wifi.networks.find(x => x.ssid === ssid);
            if (n && Wifi.needsCredentials(n.kind)) page.openForm(ssid, n.kind, false);
        }
    }

    // ---------------------------------------------------------------- header
    RowLayout {
        Layout.fillWidth: true
        spacing: 6
        IconBtn {
            icon: "arrow_back"
            size: 38
            baseColor: Theme.surfaceContainerHigh
            onClicked: form.open ? page.closeForm() : page.back()
        }
        MText {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: !form.open ? "Wi-Fi" : form.hidden ? "Hidden network" : form.ssid
            font.pixelSize: 18
            font.weight: Font.DemiBold
        }
        IconBtn {
            visible: !form.open && Wifi.enabled
            icon: "refresh"
            size: 38
            rotation: Wifi.scanning ? 360 : 0
            Behavior on rotation { NumberAnimation { duration: 900 } }
            onClicked: Wifi.rescan()
        }
        IconBtn {
            visible: !form.open && Wifi.enabled
            icon: "add"
            size: 38
            onClicked: page.openForm("", "psk", true)
        }
        // on/off switch
        Rectangle {
            visible: !form.open
            implicitWidth: 52
            implicitHeight: 30
            radius: 15
            color: Wifi.enabled ? Theme.primary : Theme.surfaceContainerHighest
            border.width: Wifi.enabled ? 0 : 2
            border.color: Theme.outline
            Behavior on color { ColorAnimation { duration: Theme.animMs } }
            Rectangle {
                width: Wifi.enabled ? 22 : 16
                height: width
                radius: width / 2
                anchors.verticalCenter: parent.verticalCenter
                x: Wifi.enabled ? parent.width - width - 4 : 7
                color: Wifi.enabled ? Theme.textOnPrimary : Theme.outline
                Behavior on x { NumberAnimation { duration: Theme.animMs; easing.type: Easing.OutCubic } }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { Wifi.setEnabled(!Wifi.enabled); SysState.wifiEnabled = Wifi.enabled; }
            }
        }
    }

    // error / status banner
    Rectangle {
        id: errBanner
        readonly property string msg: form.problem || Wifi.error
        visible: msg !== "" && !page.busy
        Layout.fillWidth: true
        implicitHeight: errRow.implicitHeight + 16
        radius: 14
        color: Theme.withAlpha(Theme.errorColor, 0.16)
        RowLayout {
            id: errRow
            anchors.fill: parent
            anchors.margins: 8
            anchors.leftMargin: 12
            spacing: 8
            MIcon { text: "error"; size: 18; color: Theme.errorColor }
            MText {
                Layout.fillWidth: true
                text: errBanner.msg
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                font.pixelSize: 12
            }
            IconBtn { icon: "close"; size: 26; onClicked: { form.problem = ""; Wifi.error = ""; } }
        }
    }

    Rectangle {
        visible: page.busy
        Layout.fillWidth: true
        implicitHeight: 36
        radius: 14
        color: Theme.surfaceContainerHigh
        RowLayout {
            anchors.centerIn: parent
            spacing: 8
            MIcon {
                text: "progress_activity"
                size: 18
                color: Theme.primary
                RotationAnimation on rotation { from: 0; to: 360; duration: 1000; loops: Animation.Infinite; running: page.busy }
            }
            MText { text: "Connecting to " + Wifi.busySsid + "…"; font.pixelSize: 12 }
        }
    }

    // ------------------------------------------------------------ network list
    Item {
        visible: !form.open
        Layout.fillWidth: true
        Layout.preferredHeight: !Wifi.enabled || Wifi.networks.length === 0 ? 120
            : Math.min(netList.contentHeight, Math.max(200, page.maxHeight - 120))

        ListView {
            id: netList
            anchors.fill: parent
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            visible: Wifi.enabled
            model: Wifi.networks

            delegate: Rectangle {
                id: row
                required property var modelData
                readonly property bool isOn: modelData.state === "connected"
                width: ListView.view.width
                implicitHeight: 56
                radius: 16
                color: isOn ? Theme.primaryContainer
                    : rowMa.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainer

                MouseArea {
                    id: rowMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.isOn ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: page.clicked(row.modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 8
                    spacing: 12

                    Item {
                        implicitWidth: 24
                        implicitHeight: 24
                        MIcon { anchors.centerIn: parent; text: Wifi.signalIcon(row.modelData.signal); size: 22; fill: 1 }
                        MIcon {
                            visible: row.modelData.kind !== "none"
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: -3
                            text: "lock"
                            size: 12
                            fill: 1
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        MText {
                            Layout.fillWidth: true
                            text: row.modelData.ssid
                            font.weight: row.isOn ? Font.DemiBold : Font.Normal
                        }
                        MText {
                            Layout.fillWidth: true
                            font.pixelSize: 11
                            color: Theme.subtextColor
                            text: [
                                row.isOn ? "Connected" : row.modelData.state === "connecting" ? "Connecting…"
                                    : Wifi.busySsid === row.modelData.ssid ? "Connecting…"
                                    : row.modelData.saved ? "Saved" : "",
                                Wifi.kindLabel(row.modelData.kind),
                                row.modelData.bands.join(" / ")
                            ].filter(s => s !== "").join(" · ")
                        }
                    }
                    IconBtn {
                        visible: row.isOn
                        icon: "link_off"
                        size: 32
                        onClicked: Wifi.disconnect()
                    }
                    IconBtn {
                        visible: Wifi.needsCredentials(row.modelData.kind) && !page.busy
                        icon: "key"
                        size: 32
                        onClicked: page.openForm(row.modelData.ssid, row.modelData.kind, false)
                    }
                    IconBtn {
                        visible: row.modelData.saved !== ""
                        icon: "delete"
                        size: 32
                        onClicked: Wifi.forget(row.modelData.saved)
                    }
                }
            }
        }

        ColumnLayout {
            anchors.centerIn: parent
            visible: !Wifi.enabled || Wifi.networks.length === 0
            spacing: 6
            MIcon {
                Layout.alignment: Qt.AlignHCenter
                text: Wifi.enabled ? "wifi_find" : "wifi_off"
                size: 40
                color: Theme.outline
            }
            MText {
                Layout.alignment: Qt.AlignHCenter
                text: Wifi.enabled ? (Wifi.scanning ? "Scanning…" : "No networks found") : "Wi-Fi is off"
                color: Theme.subtextColor
            }
        }
    }

    // ------------------------------------------------------------------- form
    Flickable {
        id: formFlick
        visible: form.open
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(formCol.implicitHeight, Math.max(240, page.maxHeight - 120))
        contentHeight: formCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: formCol
            width: formFlick.width
            spacing: 12

            MField {
                id: ssidField
                visible: form.hidden
                label: "Network name (SSID)"
                placeholder: "Exactly as the router broadcasts it"
                onAccepted: page.submit()
            }

            MChips {
                label: "Security"
                value: form.kind
                options: [
                    { value: "none", text: "None" }, { value: "owe", text: "Enhanced Open" },
                    { value: "wep", text: "WEP" }, { value: "psk", text: "WPA/WPA2 Personal" },
                    { value: "sae", text: "WPA3 Personal" }, { value: "eap", text: "WPA/WPA2/WPA3 Enterprise" },
                    { value: "eap192", text: "WPA3 Enterprise 192-bit" }, { value: "dynwep", text: "Dynamic WEP" },
                    { value: "leap", text: "LEAP" }
                ]
                onPicked: v => { form.kind = v; form.problem = ""; }
            }

            // ---- WEP options
            MChips {
                visible: form.kind === "wep"
                label: "Key type"
                value: form.wepKeyType
                options: [{ value: "key", text: "Key (hex or ASCII)" }, { value: "passphrase", text: "Passphrase (128-bit)" }]
                onPicked: v => form.wepKeyType = v
            }
            RowLayout {
                visible: form.kind === "wep"
                spacing: 16
                MChips {
                    Layout.fillWidth: false
                    label: "Key index"
                    value: form.wepIndex
                    options: [{ value: "0", text: "1" }, { value: "1", text: "2" }, { value: "2", text: "3" }, { value: "3", text: "4" }]
                    onPicked: v => form.wepIndex = v
                }
                MChips {
                    label: "Authentication"
                    value: form.wepAuth
                    options: [{ value: "open", text: "Open system" }, { value: "shared", text: "Shared key" }]
                    onPicked: v => form.wepAuth = v
                }
            }

            // ---- 802.1X options
            MChips {
                visible: form.kind === "eap" || form.kind === "dynwep"
                label: "EAP method"
                value: form.eap
                options: [
                    { value: "peap", text: "PEAP" }, { value: "ttls", text: "TTLS" }, { value: "tls", text: "TLS" },
                    { value: "pwd", text: "PWD" }, { value: "fast", text: "FAST" }, { value: "leap", text: "LEAP" }
                ]
                onPicked: v => {
                    form.eap = v;
                    const opts = page.phase2Options(v);
                    if (opts.length && !opts.some(o => o.value === form.phase2)) form.phase2 = opts[0].value;
                }
            }
            MText {
                visible: form.kind === "eap192"
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "WPA3 192-bit networks only allow EAP-TLS (certificate) sign-in."
                font.pixelSize: 11
                color: Theme.subtextColor
            }
            MChips {
                visible: page.isEnterprise && page.phase2Options(page.eapMethod).length > 0
                label: "Inner authentication"
                value: form.phase2
                options: page.phase2Options(page.eapMethod)
                onPicked: v => form.phase2 = v
            }
            MChips {
                visible: page.isEnterprise && page.eapMethod === "peap"
                label: "PEAP version"
                value: form.peapVer
                options: [{ value: "auto", text: "Automatic" }, { value: "0", text: "Version 0" }, { value: "1", text: "Version 1" }]
                onPicked: v => form.peapVer = v
            }
            MChips {
                visible: page.isEnterprise && page.eapMethod === "fast"
                label: "PAC provisioning"
                value: form.fastProvisioning
                options: [{ value: "0", text: "Off" }, { value: "1", text: "Anonymous" },
                          { value: "2", text: "Authenticated" }, { value: "3", text: "Both" }]
                onPicked: v => form.fastProvisioning = v
            }
            MField {
                id: pacField
                visible: page.isEnterprise && page.eapMethod === "fast"
                label: "PAC file (optional)"
                browse: true
            }

            MField {
                id: identityField
                visible: page.isEnterprise || form.kind === "leap"
                label: page.isEnterprise ? "Identity" : "Username"
                placeholder: "user or user@domain"
                onAccepted: page.submit()
            }
            MField {
                id: anonField
                visible: page.isEnterprise && ["peap", "ttls", "fast"].includes(page.eapMethod)
                label: "Anonymous identity (optional)"
                placeholder: "e.g. anonymous@domain"
                onAccepted: page.submit()
            }

            // ---- certificates
            MChips {
                visible: page.isEnterprise && ["peap", "ttls", "tls"].includes(page.eapMethod)
                label: "CA certificate"
                value: form.ca
                options: [{ value: "system", text: "Use system certificates" },
                          { value: "file", text: "Choose file" }, { value: "none", text: "Don't validate" }]
                onPicked: v => form.ca = v
            }
            MField {
                id: caField
                visible: page.isEnterprise && form.ca === "file" && ["peap", "ttls", "tls"].includes(page.eapMethod)
                label: "CA certificate file"
                placeholder: "/path/to/ca.pem"
                browse: true
            }
            MText {
                visible: page.isEnterprise && form.ca === "none" && ["peap", "ttls", "tls"].includes(page.eapMethod)
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "Without a CA certificate, anyone can impersonate this network and capture your password."
                font.pixelSize: 11
                color: Theme.errorColor
            }
            MField {
                id: domainField
                visible: page.isEnterprise && ["peap", "ttls", "tls"].includes(page.eapMethod) && form.ca !== "none"
                label: "Domain (optional)"
                placeholder: "Server certificate domain, e.g. radius.example.com"
                onAccepted: page.submit()
            }
            MField {
                id: clientCertField
                visible: page.isEnterprise && page.eapMethod === "tls"
                label: "User certificate"
                placeholder: "/path/to/user.pem (not needed for .p12)"
                browse: true
            }
            MField {
                id: keyField
                visible: page.isEnterprise && page.eapMethod === "tls"
                label: "Private key"
                placeholder: "/path/to/user.key or .p12"
                browse: true
            }
            MField {
                id: keyPassField
                visible: page.isEnterprise && page.eapMethod === "tls"
                label: "Private key password"
                secret: true
                onAccepted: page.submit()
            }

            MField {
                id: passwordField
                visible: Wifi.needsCredentials(form.kind) && !(page.isEnterprise && page.eapMethod === "tls")
                label: form.kind === "wep" ? (form.wepKeyType === "key" ? "WEP key" : "Passphrase") : "Password"
                secret: true
                onAccepted: page.submit()
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                Item { Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: cancelText.implicitWidth + 32
                    implicitHeight: 38
                    radius: 19
                    color: cancelMa.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    MText { id: cancelText; anchors.centerIn: parent; text: "Cancel"; font.weight: Font.Medium }
                    MouseArea { id: cancelMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.closeForm() }
                }
                Rectangle {
                    implicitWidth: connectText.implicitWidth + 36
                    implicitHeight: 38
                    radius: 19
                    opacity: page.busy ? 0.5 : 1
                    color: connectMa.containsMouse ? Qt.lighter(Theme.primary, 1.08) : Theme.primary
                    MText { id: connectText; anchors.centerIn: parent; text: page.busy ? "Connecting…" : "Connect"; font.weight: Font.DemiBold; color: Theme.textOnPrimary }
                    MouseArea { id: connectMa; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.submit() }
                }
            }
        }
    }
}
