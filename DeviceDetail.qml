import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

Item {
    id: root

    property var dev: null
    property var entry: null
    property var pods: Model.defaultPods()
    property int nowMs: Date.now()
    property int lowThreshold: 20
    property bool renaming: false
    property string aliasDraft: ""

    signal backRequested()
    signal toggleRequested()

    implicitHeight: column.implicitHeight

    Translations {
        id: strings
        directory: Qt.resolvedUrl("i18n")
    }

    // ---------------------------------------------------------------- helpers
    function name() {
        var friendly = ""
        if (typeof Model.friendlyName === "function")
            friendly = String(Model.friendlyName(root.dev) || "")
        if (friendly !== "")
            return friendly
        var base = root.categoryText()
        var shortAddress = ""
        if (typeof Model.shortAddress === "function")
            shortAddress = String(Model.shortAddress(root.dev && root.dev.address) || "")
        return shortAddress !== "" ? base + " · " + shortAddress : base
    }

    function rawName() {
        return Model.displayName(root.dev)
    }

    function startRename() {
        root.aliasDraft = root.rawName()
        root.renaming = true
        Qt.callLater(function() {
            aliasInput.text = root.aliasDraft
            aliasInput.forceActiveFocus()
            aliasInput.selectAll()
        })
    }

    function saveAlias() {
        var value = String(root.aliasDraft || "").replace(/[\u0000-\u001f\u007f]/g, "").trim().slice(0, 64)
        if (value !== "" && root.dev)
            root.dev.name = value
        root.renaming = false
    }

    function cancelRename() {
        root.renaming = false
        root.aliasDraft = ""
    }

    function categoryKey() {
        return Model.deviceCategory(root.dev)
    }

    function categoryText() {
        return strings.t("category." + root.categoryKey())
    }

    function podValue(key) {
        var pod = root.pods ? root.pods[key] : null
        return (pod && typeof pod === "object") ? pod : { level: -1, charging: false }
    }

    function podsMatch() {
        if (!root.pods || !root.pods.ok)
            return false
        var podName = String(root.pods.deviceName || "").toLowerCase()
        if (podName === "")
            return true
        var display = root.name().toLowerCase()
        var hardware = String((root.dev && root.dev.deviceName) || "").toLowerCase()
        return podName === display || podName === hardware
    }

    function hasPodComponents() {
        var left = root.podValue("left")
        var right = root.podValue("right")
        var casePod = root.podValue("caseBattery")
        return left.level >= 0 || right.level >= 0 || casePod.level >= 0
            || left.charging === true || right.charging === true || casePod.charging === true
    }

    function podsLevel() {
        if (!root.podsMatch())
            return -1
        if (!root.pods.connected)
            return -1
        if (root.pods.isHeadset || !root.hasPodComponents()) {
            var headset = root.podValue("headset")
            return headset.level >= 0 ? headset.level : -1
        }
        var left = root.podValue("left").level
        var right = root.podValue("right").level
        var lowest = -1
        if (left >= 0 && (lowest < 0 || left < lowest))
            lowest = left
        if (right >= 0 && (lowest < 0 || right < lowest))
            lowest = right
        if (lowest >= 0)
            return lowest
        var caseLevel = root.podValue("caseBattery").level
        return caseLevel >= 0 ? caseLevel : -1
    }

    function percentSource() {
        if (root.podsMatch() && root.podsLevel() >= 0)
            return "aacp"
        if (root.dev && root.dev.connected && root.dev.batteryAvailable
                && typeof root.dev.battery === "number" && isFinite(root.dev.battery))
            return "bluez"
        if (root.entry && root.entry.b >= 0)
            return "history"
        return ""
    }

    function percent() {
        if (root.percentSource() === "aacp")
            return root.podsLevel()
        if (root.percentSource() === "bluez")
            return Math.round(root.dev.battery * 100)
        if (root.percentSource() === "history")
            return root.entry.b
        return -1
    }

    function relativeText(ms) {
        var s = Math.max(0, Math.floor(ms / 1000))
        if (s < 60)
            return strings.t("popup.justNow")
        if (s < 3600)
            return strings.t("popup.minutesAgo").arg(Commons.I18n.formatNumber(Math.max(1, Math.floor(s / 60))))
        if (s < 86400)
            return strings.t("popup.hoursAgo").arg(Commons.I18n.formatNumber(Math.floor(s / 3600)))
        if (s < 604800)
            return strings.t("popup.daysAgo").arg(Commons.I18n.formatNumber(Math.floor(s / 86400)))
        return Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.nowMs - ms), "d MMM")
    }

    function sourceText() {
        var src = root.percentSource()
        if (src === "aacp")
            return strings.t("detail.sourceAacp")
        if (src === "bluez")
            return strings.t("detail.sourceBluez")
        if (src === "history")
            return strings.t("detail.sourceHistory")
        return strings.t("detail.unavailable")
    }

    function updatedText() {
        if (root.percentSource() === "history") {
            if (root.entry && root.entry.u > 0)
                return root.relativeText(root.nowMs - root.entry.u * 1000)
            return strings.t("detail.unavailable")
        }
        return strings.t("detail.live")
    }

    function podsCharging() {
        if (!root.podsMatch() || !root.pods.connected)
            return false
        return root.podValue("headset").charging === true
            || root.podValue("left").charging === true
            || root.podValue("right").charging === true
            || root.podValue("caseBattery").charging === true
    }

    function charging() {
        return root.podsCharging() || Model.isCharging(root.entry, root.nowMs / 1000)
    }

    function statusText() {
        if (root.dev && root.dev.connected) {
            var text = strings.t("detail.connected")
            if (root.entry && root.entry.t > 0)
                text += " · " + root.durationText(root.nowMs - root.entry.t * 1000)
            return text
        }
        return strings.t("detail.disconnected")
    }

    function lastText() {
        if (root.entry && root.entry.t > 0)
            return Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.entry.t * 1000), "d MMM yyyy · HH:mm")
        return strings.t("detail.unavailable")
    }

    function durationText(ms) {
        var seconds = Math.max(0, Math.floor(ms / 1000))
        var parts = Model.durationParts(seconds)
        if (parts.hours > 0 && parts.minutes > 0) {
            return strings.t("popup.durationHoursMinutes")
                .arg(Commons.I18n.formatNumber(parts.hours))
                .arg(Commons.I18n.formatNumber(parts.minutes))
        }
        if (parts.hours > 0)
            return strings.t("popup.durationHours").arg(Commons.I18n.formatNumber(parts.hours))
        return strings.t("popup.durationMinutes").arg(Commons.I18n.formatNumber(Math.max(1, parts.minutes)))
    }

    function noiseMode() {
        if (!root.pods || root.pods.noiseMode === undefined || root.pods.noiseMode === null)
            return -1
        var mode = Number(root.pods.noiseMode)
        return isFinite(mode) ? mode : -1
    }

    function noiseText() {
        var mode = root.noiseMode()
        if (mode === 0)
            return strings.t("noise.off")
        if (mode === 1)
            return strings.t("noise.anc")
        if (mode === 2)
            return strings.t("noise.transparency")
        if (mode === 3)
            return strings.t("noise.adaptive")
        return strings.t("noise.unknown")
    }

    function lidState() {
        if (!root.pods || root.pods.lidState === undefined || root.pods.lidState === null)
            return 2
        var lid = Number(root.pods.lidState)
        return isFinite(lid) ? lid : 2
    }

    function lidText() {
        var lid = root.lidState()
        if (lid === 0)
            return strings.t("lid.open")
        if (lid === 1)
            return strings.t("lid.closed")
        return strings.t("lid.unknown")
    }

    function toneColor(value) {
        if (value < 0)
            return Commons.Color.muted
        if (value < root.lowThreshold)
            return Commons.Color.urgent
        if (value < 50)
            return Commons.Color.warning
        return Commons.Color.accent
    }

    function percentLabel() {
        var value = root.percent()
        return value >= 0 ? (root.percentSource() === "history" ? "~" : "") + Commons.I18n.formatNumber(value) + "%" : "—"
    }

    function yesNo(value) {
        return strings.t(value ? "detail.yes" : "detail.no")
    }

    function actionLabel() {
        if (root.dev && root.dev.connected)
            return strings.t("popup.disconnect")
        if (root.dev && (root.dev.paired || root.dev.bonded || root.dev.trusted))
            return strings.t("popup.connect")
        return strings.t("popup.pair")
    }

    function modelText() {
        if (!root.pods || !root.pods.ok)
            return ""
        var modelName = root.pods.modelName ? String(root.pods.modelName) : ""
        var modelNumber = root.pods.modelNumber ? String(root.pods.modelNumber) : ""
        if (modelName === "" && modelNumber === "")
            return ""
        return modelName + (modelNumber !== "" ? " (" + modelNumber + ")" : "")
    }

    function adapterText() {
        if (!root.dev || !root.dev.adapter)
            return ""
        var adapterName = root.dev.adapter.name ? String(root.dev.adapter.name) : ""
        var adapterAddress = root.dev.adapter.address ? String(root.dev.adapter.address) : ""
        return adapterName !== "" ? adapterName : adapterAddress
    }

    function componentRows() {
        var rows = []
        if (!root.pods || !root.pods.ok || !root.podsMatch())
            return rows
        if (!root.pods.connected)
            return []

        // Single-component devices already show their level on the main gauge,
        // so do not repeat it as a headset row.
        if (root.pods.isHeadset)
            return []
        if (!root.hasPodComponents())
            return []

        var parts = [
            { key: "left", label: "detail.left" },
            { key: "right", label: "detail.right" },
            { key: "caseBattery", label: "detail.case" }
        ]
        for (var i = 0; i < parts.length; i++) {
            var pod = root.podValue(parts[i].key)
            if (pod.level >= 0 || pod.charging === true) {
                rows.push({
                    label: strings.t(parts[i].label),
                    level: pod.level,
                    charging: pod.charging === true
                })
            }
        }
        return rows
    }

    function infoRows() {
        var rows = []

        function add(label, value) {
            var text = (value === undefined || value === null) ? "" : String(value)
            if (text !== "")
                rows.push({ label: label, value: text })
        }

        add(strings.t("detail.model"), root.modelText())
        if (root.dev && root.dev.address)
            add(strings.t("detail.address"), root.dev.address)
        add(strings.t("detail.lastConnection"), root.lastText())
        if (root.pods && root.pods.ok && root.pods.supportsNoiseControl === true && root.noiseMode() >= 0)
            add(strings.t("detail.noiseMode"), root.noiseText())
        if (root.pods && root.pods.ok && root.pods.isHeadset === false && root.hasPodComponents() && root.lidState() !== 2)
            add(strings.t("detail.lid"), root.lidText())
        if (root.dev) {
            add(strings.t("detail.paired"), root.yesNo(root.dev.paired))
            add(strings.t("detail.trusted"), root.yesNo(root.dev.trusted))
            add(strings.t("detail.blocked"), root.yesNo(root.dev.blocked))
        }
        add(strings.t("detail.adapter"), root.adapterText())
        if (root.dev)
            add(strings.t("detail.services"), root.yesNo(root.dev.servicesResolved === true))
        return rows
    }

    // ------------------------------------------------------------- components
    component PodRow: Column {
        id: podRow
        required property var modelData
        width: parent.width
        spacing: Style.space(3)

        Item {
            width: parent.width
            height: Math.max(podLabel.implicitHeight, podValueRow.implicitHeight)

            Text {
                id: podLabel
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: podRow.modelData ? podRow.modelData.label : ""
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                textFormat: Text.PlainText
            }

            Row {
                id: podValueRow
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(2)

                Text {
                    text: (podRow.modelData && podRow.modelData.level >= 0)
                        ? Commons.I18n.formatNumber(podRow.modelData.level) + "%"
                        : "—"
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    textFormat: Text.PlainText
                }

                Text {
                    visible: podRow.modelData ? podRow.modelData.charging === true : false
                    text: "󰂄"
                    color: Commons.Color.accent
                    font.family: Style.font.family
                    font.pixelSize: Style.font.bodySmall
                    textFormat: Text.PlainText
                }
            }
        }

        Rectangle {
            width: parent.width
            height: Style.space(3)
            radius: height / 2
            clip: true
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)

            Rectangle {
                width: parent.width * Math.max(0, Math.min(100, podRow.modelData ? podRow.modelData.level : -1)) / 100
                height: parent.height
                radius: parent.radius
                color: root.toneColor(podRow.modelData ? podRow.modelData.level : -1)

                Behavior on width {
                    NumberAnimation {
                        duration: Style.duration(220)
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
    }

    component InfoRow: Item {
        id: infoRow
        required property var modelData
        width: parent.width
        height: Math.max(infoLabel.implicitHeight, infoValue.implicitHeight)

        Text {
            id: infoLabel
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: infoRow.modelData ? infoRow.modelData.label : ""
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            textFormat: Text.PlainText
        }

        Text {
            id: infoValue
            anchors.left: infoLabel.right
            anchors.leftMargin: Style.space(10)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: infoRow.modelData ? infoRow.modelData.value : ""
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            textFormat: Text.PlainText
        }
    }

    // ----------------------------------------------------------------- layout
    Column {
        id: column
        width: parent.width
        spacing: Style.space(10)

        Item {
            id: backRow
            width: parent.width
            height: Style.space(24)

            Row {
                id: backContent
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(4)

                Text {
                    text: "󰁍"
                    color: backMouse.containsMouse ? Commons.Color.accent : Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.body
                    textFormat: Text.PlainText
                }

                Text {
                    text: strings.t("detail.back")
                    color: backMouse.containsMouse ? Commons.Color.accent : Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    textFormat: Text.PlainText
                }
            }

            MouseArea {
                id: backMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.backRequested()
            }
        }

        Item {
            id: heroRow
            width: parent.width
            height: Math.max(heroTile.height, heroColumn.implicitHeight)

            Rectangle {
                id: heroTile
                width: Style.space(56)
                height: Style.space(56)
                radius: Style.space(14)
                anchors.left: parent.left
                anchors.top: parent.top
                color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
                border.width: 1
                border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.5)

                Text {
                    anchors.centerIn: parent
                    text: Model.deviceIcon(root.dev)
                    color: Commons.Color.accent
                    font.family: Style.font.family
                    font.pixelSize: Math.round(Style.font.heading * 1.4)
                    textFormat: Text.PlainText
                }
            }

            Column {
                id: heroColumn
                anchors.left: heroTile.right
                anchors.leftMargin: Style.space(10)
                anchors.right: parent.right
                anchors.verticalCenter: heroTile.verticalCenter
                spacing: Style.space(2)

                Text {
                    width: parent.width
                    text: root.name()
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Style.font.title
                    font.bold: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    width: parent.width
                    text: root.categoryText()
                    color: Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    width: parent.width
                    visible: !root.renaming
                    text: root.statusText()
                    color: root.dev && root.dev.connected ? Commons.Color.accent : Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Text {
                    id: renameCaption
                    visible: !root.renaming
                    text: strings.t("detail.rename")
                    color: renameMouse.containsMouse ? Commons.Color.accent : Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    textFormat: Text.PlainText

                    MouseArea {
                        id: renameMouse
                        anchors.fill: parent
                        anchors.margins: -Style.space(2)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.startRename()
                    }
                }

                Row {
                    id: renameRow
                    width: parent.width
                    spacing: Style.space(6)
                    visible: root.renaming

                    Rectangle {
                        id: aliasField
                        width: parent.width - saveChip.width - cancelChip.width - renameRow.spacing * 2
                        height: Style.space(28)
                        radius: 7
                        color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.06)
                        border.width: 1
                        border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.5)

                        TextInput {
                            id: aliasInput
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: TextInput.AlignVCenter
                            color: Commons.Color.popups.text
                            font.family: Style.font.family
                            font.pixelSize: Style.font.bodySmall
                            selectByMouse: true
                            selectionColor: Commons.Color.accent
                            text: root.aliasDraft
                            onTextChanged: root.aliasDraft = text
                            onAccepted: root.saveAlias()
                            Keys.onEscapePressed: root.cancelRename()
                        }

                        Text {
                            visible: aliasInput.text === ""
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: strings.t("detail.aliasPlaceholder")
                            color: Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.bodySmall
                            textFormat: Text.PlainText
                        }
                    }

                    Rectangle {
                        id: saveChip
                        width: Style.space(64)
                        height: Style.space(28)
                        radius: 7
                        color: saveMouse.containsMouse
                            ? Style.hoverFillFor(Commons.Color.accent, Commons.Color.accent)
                            : Commons.Color.accent
                        border.width: 1
                        border.color: Commons.Color.accent

                        Text {
                            anchors.centerIn: parent
                            text: strings.t("detail.save")
                            color: Commons.Color.popups.background
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            font.bold: true
                            textFormat: Text.PlainText
                        }

                        MouseArea {
                            id: saveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.saveAlias()
                        }
                    }

                    Rectangle {
                        id: cancelChip
                        width: Style.space(64)
                        height: Style.space(28)
                        radius: 7
                        color: cancelMouse.containsMouse
                            ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.popups.text)
                            : "transparent"
                        border.width: 1
                        border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.7)

                        Text {
                            anchors.centerIn: parent
                            text: strings.t("detail.cancel")
                            color: Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            textFormat: Text.PlainText
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.cancelRename()
                        }
                    }
                }
            }
        }

        Rectangle {
            id: batteryCard
            width: parent.width
            implicitHeight: batteryColumn.implicitHeight + Style.space(20)
            radius: Style.space(10)
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.04)
            border.width: 1
            border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.5)

            Column {
                id: batteryColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                anchors.topMargin: Style.space(10)
                spacing: Style.space(6)

                Row {
                    id: batteryHeader
                    width: parent.width
                    spacing: Style.space(4)

                    Text {
                        text: Model.batteryGlyph(root.percent())
                        color: root.toneColor(root.percent())
                        font.family: Style.font.family
                        font.pixelSize: Style.font.body
                        textFormat: Text.PlainText
                    }

                    Text {
                        text: root.percentLabel()
                        color: Commons.Color.popups.text
                        font.family: Style.font.family
                        font.pixelSize: Style.font.body
                        font.bold: true
                        textFormat: Text.PlainText
                    }

                    Text {
                        visible: root.charging()
                        text: "󰂄"
                        color: Commons.Color.accent
                        font.family: Style.font.family
                        font.pixelSize: Style.font.body
                        textFormat: Text.PlainText
                    }

                    Text {
                        text: root.charging() ? strings.t("detail.charging") : strings.t("detail.notCharging")
                        color: root.charging() ? Commons.Color.accent : Commons.Color.muted
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    id: mainGauge
                    width: parent.width
                    height: Style.space(5)
                    radius: height / 2
                    clip: true
                    color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)

                    Rectangle {
                        width: mainGauge.width * Math.max(0, Math.min(100, root.percent())) / 100
                        height: parent.height
                        radius: parent.radius
                        color: root.toneColor(root.percent())

                        Behavior on width {
                            NumberAnimation {
                                duration: Style.duration(220)
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Rectangle {
                        id: batteryShimmer
                        visible: root.charging() && Style.duration(1) > 0
                        width: Style.space(18)
                        height: parent.height
                        radius: 2
                        color: Qt.rgba(1, 1, 1, 0.35)
                        x: -width

                        SequentialAnimation on x {
                            running: root.charging() && Style.duration(1) > 0
                            loops: Animation.Infinite
                            NumberAnimation {
                                from: -batteryShimmer.width
                                to: mainGauge.width
                                duration: Style.duration(1400)
                                easing.type: Easing.InOutSine
                            }
                            PauseAnimation {
                                duration: Style.duration(300)
                            }
                        }
                    }
                }

                Text {
                    width: parent.width
                    text: root.sourceText() + " · " + root.updatedText()
                    color: Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }

                Repeater {
                    model: root.componentRows()
                    delegate: PodRow {}
                }
            }
        }

        Rectangle {
            id: infoCard
            width: parent.width
            implicitHeight: infoColumn.implicitHeight + Style.space(20)
            radius: Style.space(10)
            color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.04)
            border.width: 1
            border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.5)

            Column {
                id: infoColumn
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Style.space(10)
                anchors.rightMargin: Style.space(10)
                anchors.topMargin: Style.space(10)
                spacing: Style.space(6)

                Repeater {
                    model: root.infoRows()
                    delegate: InfoRow {}
                }
            }
        }

        Rectangle {
            id: actionChip
            width: parent.width
            height: Style.space(30)
            radius: height / 2
            color: actionMouse.containsMouse
                ? Style.hoverFillFor(Commons.Color.accent, Commons.Color.accent)
                : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
            border.width: 1
            border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.5)

            Text {
                anchors.centerIn: parent
                text: root.actionLabel()
                color: Commons.Color.accent
                font.family: Style.font.family
                font.pixelSize: Style.font.bodySmall
                font.bold: true
                textFormat: Text.PlainText
            }

            MouseArea {
                id: actionMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggleRequested()
            }
        }
    }
}
