import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
    id: root
    moduleName: "echeq.bluetooth-battery"

    property bool popupOpen: false
    function close() { popupOpen = false }

    Translations {
        id: strings
        directory: Qt.resolvedUrl("i18n")
    }

    readonly property int lowThreshold: Math.max(1, Math.min(80, Number(setting("lowThreshold", 20)) || 20))
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var devices: {
        var all = Bluetooth.devices ? Bluetooth.devices.values : []
        var list = []
        for (var i = 0; i < all.length; i++) {
            var d = all[i]
            if (d && (Model.hasHumanName(Model.displayName(d)) || d.connected || d.paired || d.bonded || d.trusted))
                list.push(d)
        }
        return list
    }
    readonly property var groups: Model.dedupeDevices(devices)
    readonly property var connected: groups.connected
    readonly property var known: groups.known
    readonly property var discovered: groups.discovered

    property var history: ({ version: 1, devices: {} })
    property var cachedBattery: ({})
    property var podsStatus: Model.defaultPods()
    property int nowMs: Date.now()
    property bool scanOwned: false
    property int refreshTurns: 0
    property bool barDevicesVisible: setting("showBarDevices", true)
    property var detailDevice: null

    readonly property bool radioOn: !!adapter && !!adapter.enabled
    readonly property int lowestPercent: {
        var min = -1
        for (var i = 0; i < root.connected.length; i++) {
            var pct = root.percentOf(root.connected[i])
            if (pct >= 0 && (min < 0 || pct < min))
                min = pct
        }
        return min
    }
    readonly property bool low: {
        for (var i = 0; i < root.connected.length; i++) {
            var pct = root.percentOf(root.connected[i])
            if (pct >= 0 && pct < root.lowThreshold)
                return true
        }
        return false
    }
    readonly property var barDevices: {
        if (!root.barDevicesVisible)
            return []
        var limit = Math.max(1, Number(setting("maxBarDevices", 3)) || 3)
        var list = root.connected.slice()
        list.sort(function(a, b) {
            var pa = root.percentOf(a)
            var pb = root.percentOf(b)
            if (pa < 0 && pb < 0)
                return 0
            if (pa < 0)
                return 1
            if (pb < 0)
                return -1
            return pa - pb
        })
        return list.slice(0, limit)
    }
    readonly property bool airpodsHintVisible: {
        for (var i = 0; i < root.connected.length; i++) {
            var dev = root.connected[i]
            if (root.isAppleDevice(dev) && root.percentOf(dev) < 0 && !root.podsMatch(dev))
                return true
        }
        return false
    }
    readonly property var nearby: adapter && adapter.discovering ? discovered : []
    readonly property bool hasDevices: connected.length > 0 || known.length > 0 || nearby.length > 0

    readonly property string icon: !adapter ? "󰂯" : !adapter.enabled ? "󰂲" : connected.length > 0 ? "󰂱" : "󰂯"
    readonly property string tooltipText: !adapter || !adapter.enabled
        ? strings.t("widget.tooltipOff")
        : connected.length === 0
            ? strings.t("widget.tooltipNoDevices")
            : lowestPercent >= 0
                ? strings.t("widget.tooltipConnected").arg(Commons.I18n.formatNumber(connected.length)).arg(Commons.I18n.formatNumber(lowestPercent) + "%")
                : strings.t("widget.tooltipConnectedNoBattery").arg(Commons.I18n.formatNumber(connected.length))
    readonly property string headerStatus: {
        if (!adapter || !adapter.enabled)
            return strings.t("widget.tooltipOff")
        if (adapter.discovering)
            return strings.t("popup.scanning")
        if (connected.length === 0)
            return strings.t("widget.tooltipNoDevices")
        if (lowestPercent >= 0)
            return strings.t("popup.summaryConnected").arg(Commons.I18n.formatNumber(connected.length)).arg(Commons.I18n.formatNumber(lowestPercent) + "%")
        return strings.t("popup.summaryConnectedNoBattery").arg(Commons.I18n.formatNumber(connected.length))
    }

    implicitWidth: barRow.implicitWidth
    implicitHeight: barRow.implicitHeight

    onPopupOpenChanged: {
        if (popupOpen) {
            nowMs = Date.now()
            cacheBatteries()
            podsState.reload()
        } else {
            if (scanOwned && adapter)
                adapter.discovering = false
            scanOwned = false
            detailDevice = null
        }
    }

    function toggleRadio() {
        if (!root.adapter)
            return
        Quickshell.execDetached(["omarchy-bluetooth", root.adapter.enabled ? "off" : "on"])
    }

    function setBarDevicesVisible(value) {
        root.barDevicesVisible = !!value
        Quickshell.execDetached(["omarchy", "bar", "set", "echeq.bluetooth-battery", "showBarDevices", value ? "true" : "false", "--json"])
    }

    function deviceTitle(dev) {
        var friendly = Model.friendlyName(dev)
        if (friendly !== "")
            return friendly
        var addr = Model.shortAddress(dev && dev.address)
        return root.categoryLabel(dev) + (addr !== "" ? " · " + addr : "")
    }

    function deviceTooltip(dev) {
        var friendly = Model.friendlyName(dev)
        var title = friendly !== "" ? root.categoryLabel(dev) + " · " + friendly : root.deviceTitle(dev)
        var pct = root.percentOf(dev)
        return title
            + (pct >= 0 ? " · " + Commons.I18n.formatNumber(pct) + "%" : "")
            + (root.isDeviceCharging(dev) ? " · " + strings.t("popup.charging") : "")
    }

    function openDetail(dev) {
        if (!dev)
            return
        root.detailDevice = dev
        root.nowMs = Date.now()
        root.popupOpen = true
        podsState.reload()
        root.cacheBatteries()
    }

    function activateDevice(dev) {
        if (!dev || !dev.address)
            return
        if (dev.connected)
            Quickshell.execDetached(["omarchy-bluetooth", "disconnect", "--", dev.address])
        else if (dev.paired || dev.bonded || dev.trusted)
            Quickshell.execDetached(["omarchy-bluetooth", "connect", "--", dev.address])
        else
            Quickshell.execDetached(["omarchy-bluetooth", "pair", "--", dev.address])
    }

    function toggleScan() {
        if (!root.adapter || !root.radioOn)
            return
        if (root.adapter.discovering) {
            root.adapter.discovering = false
            root.scanOwned = false
        } else {
            root.adapter.discovering = true
            root.scanOwned = true
        }
    }

    function refreshScan() {
        if (!root.adapter || !root.radioOn)
            return
        root.refreshTurns += 1
        root.nowMs = Date.now()
        podsState.reload()
        root.cacheBatteries()
        if (root.adapter.discovering) {
            root.adapter.discovering = false
            restartScan.restart()
        } else {
            root.adapter.discovering = true
            root.scanOwned = true
        }
    }

    function absorbHistory(raw) {
        var parsed = Model.parseHistory(raw)
        var merged = Model.mergeHistory(parsed, root.history)
        if (JSON.stringify(merged) !== JSON.stringify(root.history))
            root.history = merged
    }

    function saveHistory() {
        historyFile.setText(Model.serializeHistory(Model.pruneHistory(root.history, 50)))
    }

    function historyEntry(dev) {
        if (!dev || !dev.address)
            return null
        var addr = Model.normalizeAddress(dev.address)
        if (!addr)
            return null
        return root.history.devices[addr] || null
    }

    function isAppleDevice(dev) {
        if (!dev)
            return false
        var text = Model.displayName(dev) + " " + String(dev.deviceName || "")
        return /airpods|beats/i.test(text)
    }

    function podsMatch(dev) {
        if (!dev || !root.podsStatus.ok || !root.isAppleDevice(dev))
            return false
        var name = root.podsStatus.deviceName
        var podName = name.toLowerCase()
        var alias = Model.displayName(dev).toLowerCase()
        var hardware = String(dev.deviceName || "").toLowerCase()
        if (name === "" || podName === alias || podName === hardware)
            return true
        // One Apple device on this machine: the daemon's single AACP link is it.
        var appleCount = 0
        for (var i = 0; i < root.devices.length; i++) {
            if (root.isAppleDevice(root.devices[i]))
                appleCount++
        }
        return appleCount === 1
    }

    function podsLevel(dev) {
        if (!root.podsMatch(dev))
            return -1
        if (!root.podsStatus.connected)
            return -1
        var pods = root.podsStatus
        var headset = pods.headset ? pods.headset.level : -1
        var left = pods.left ? pods.left.level : -1
        var right = pods.right ? pods.right.level : -1
        var caseLevel = pods.caseBattery ? pods.caseBattery.level : -1
        if (pods.isHeadset || (left < 0 && right < 0 && caseLevel < 0))
            return headset >= 0 ? headset : -1
        var min = -1
        if (left >= 0 && (min < 0 || left < min))
            min = left
        if (right >= 0 && (min < 0 || right < min))
            min = right
        if (min >= 0)
            return min
        return caseLevel >= 0 ? caseLevel : -1
    }

    function podsCharging(dev) {
        if (!root.podsMatch(dev) || !root.podsStatus.connected)
            return false
        var pods = root.podsStatus
        return !!(pods.headset && pods.headset.charging)
            || !!(pods.left && pods.left.charging)
            || !!(pods.right && pods.right.charging)
            || !!(pods.caseBattery && pods.caseBattery.charging)
    }

    function isDeviceCharging(dev) {
        return root.podsCharging(dev) || Model.isCharging(root.historyEntry(dev), root.nowMs / 1000)
    }

    function percentOf(dev) {
        if (!dev)
            return -1
        var pods = root.podsLevel(dev)
        if (pods >= 0 && root.isAppleDevice(dev))
            return pods
        if (dev.connected && dev.batteryAvailable && typeof dev.battery === "number" && isFinite(dev.battery))
            return Math.round(dev.battery * 100)
        if (pods >= 0)
            return pods
        var entry = root.historyEntry(dev)
        return entry && entry.b >= 0 ? entry.b : -1
    }

    function percentLabel(dev) {
        var pct = root.percentOf(dev)
        return pct >= 0 ? Commons.I18n.formatNumber(pct) + "%" : ""
    }

    function recordSample(addr, pct) {
        if (!addr || pct < 0)
            return false
        var next = Model.sampleBattery(root.history, addr, pct, Math.floor(Date.now() / 1000))
        if (JSON.stringify(next) === JSON.stringify(root.history))
            return false
        root.history = next
        return true
    }

    function cacheBatteries() {
        var list = root.connected
        var next = Object.assign({}, root.cachedBattery)
        var changed = false
        for (var i = 0; i < list.length; i++) {
            var dev = list[i]
            if (!dev || !dev.address)
                continue
            var addr = Model.normalizeAddress(dev.address)
            if (!addr)
                continue
            var pct = root.percentOf(dev)
            if (pct < 0)
                continue
            next[addr] = pct
            var entry = root.historyEntry(dev)
            if (!entry || entry.b !== pct) {
                if (root.recordSample(addr, pct))
                    changed = true
            }
        }
        root.cachedBattery = next
        if (changed)
            root.saveHistory()
    }

    function noteConnection(dev) {
        if (!dev || !dev.address)
            return
        var addr = Model.normalizeAddress(dev.address)
        if (!addr)
            return
        if (dev.connected) {
            var pct = root.percentOf(dev)
            root.history = Model.touchHistory(root.history, addr, root.deviceTitle(dev), Math.floor(Date.now() / 1000), pct)
            root.saveHistory()
            podsState.reload()
        } else {
            var last = root.cachedBattery[addr]
            if (last === undefined) {
                var entry = root.historyEntry(dev)
                if (entry && entry.b >= 0)
                    last = entry.b
            }
            if (last !== undefined && last >= 0) {
                root.history = Model.touchBattery(root.history, addr, last)
                root.saveHistory()
            }
        }
    }

    function noteBattery(dev) {
        if (!dev || !dev.address || !dev.connected)
            return
        var addr = Model.normalizeAddress(dev.address)
        if (!addr)
            return
        var pct = root.percentOf(dev)
        if (pct < 0)
            return
        var next = Object.assign({}, root.cachedBattery)
        next[addr] = pct
        root.cachedBattery = next
        if (root.recordSample(addr, pct))
            root.saveHistory()
    }

    function isLastKnown(dev) {
        if (!dev || dev.connected)
            return false
        var entry = root.historyEntry(dev)
        return !!entry && entry.b >= 0
    }

    function metaText(dev) {
        if (!dev)
            return ""
        var entry = root.historyEntry(dev)
        if (dev.connected) {
            if (entry && entry.t > 0) {
                if (root.isDeviceCharging(dev))
                    return strings.t("popup.chargingFor").arg(root.durationText(root.nowMs - entry.t * 1000))
                return strings.t("popup.connectedFor").arg(root.durationText(root.nowMs - entry.t * 1000))
            }
            return strings.t("popup.connectedNow")
        }
        if (entry && entry.t > 0)
            return strings.t("popup.lastConnected").arg(root.relativeText(root.nowMs - entry.t * 1000))
        return strings.t("popup.neverConnected")
    }

    function categoryLabel(dev) {
        return strings.t("category." + Model.deviceCategory(dev))
    }

    function rowMeta(dev) {
        var friendly = Model.friendlyName(dev)
        var meta = root.metaText(dev)
        return friendly !== "" ? root.categoryLabel(dev) + " · " + meta : meta
    }

    function durationText(ms) {
        var seconds = Math.max(0, Math.floor(ms / 1000))
        var parts = Model.durationParts(seconds)
        var h = parts.hours
        var m = parts.minutes
        if (h > 0 && m > 0)
            return strings.t("popup.durationHoursMinutes").arg(Commons.I18n.formatNumber(h)).arg(Commons.I18n.formatNumber(m))
        if (h > 0)
            return strings.t("popup.durationHours").arg(Commons.I18n.formatNumber(h))
        return strings.t("popup.durationMinutes").arg(Commons.I18n.formatNumber(Math.max(1, m)))
    }

    function relativeText(ms) {
        var s = Math.max(0, Math.floor(ms / 1000))
        var bucket = Model.relativeBucket(s)
        if (bucket === "now")
            return strings.t("popup.justNow")
        if (bucket === "minutes")
            return strings.t("popup.minutesAgo").arg(Commons.I18n.formatNumber(Math.max(1, Math.floor(s / 60))))
        if (bucket === "hours")
            return strings.t("popup.hoursAgo").arg(Commons.I18n.formatNumber(Math.floor(s / 3600)))
        if (bucket === "days")
            return strings.t("popup.daysAgo").arg(Commons.I18n.formatNumber(Math.floor(s / 86400)))
        return Qt.locale(Commons.I18n.formatLocale).toString(new Date(root.nowMs - ms), "d MMM")
    }

    function toneColor(percent) {
        if (percent < 0)
            return "transparent"
        if (percent < 20)
            return Commons.Color.urgent
        if (percent < 50)
            return Commons.Color.warning
        return Commons.Color.accent
    }

    component SectionHeader: Text {
        required property string title
        text: title
        color: Commons.Color.muted
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
        font.bold: true
        font.letterSpacing: 1.2
        textFormat: Text.PlainText
    }

    component EmptyState: Column {
        id: empty
        property string glyph
        property string message
        property string hint: ""
        property string actionLabel: ""
        property color glyphColor: Commons.Color.muted
        signal actionTriggered()

        width: parent.width
        topPadding: Style.space(16)
        bottomPadding: Style.space(16)
        spacing: Style.space(8)

        Text {
            width: parent.width
            text: empty.glyph
            color: empty.glyphColor
            font.family: Style.font.family
            font.pixelSize: Style.font.heading * 2
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
        }

        Text {
            width: parent.width
            text: empty.message
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        Text {
            visible: empty.hint !== ""
            width: parent.width
            text: empty.hint
            color: Commons.Color.muted
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        Item {
            visible: empty.actionLabel !== ""
            width: parent.width
            height: visible ? Style.space(32) : 0

            Rectangle {
                anchors.centerIn: parent
                width: actionText.implicitWidth + Style.space(24)
                height: Style.space(30)
                radius: height / 2
                color: actionMouse.containsMouse
                    ? Style.hoverFillFor(Commons.Color.accent, Commons.Color.accent)
                    : Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)
                border.width: 1
                border.color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.4)

                Text {
                    id: actionText
                    anchors.centerIn: parent
                    text: empty.actionLabel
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
                    onClicked: empty.actionTriggered()
                }
            }
        }
    }

    component DeviceRow: Item {
        id: row
        required property var modelData
        height: Style.space(56)

        readonly property int pct: root.percentOf(row.modelData)
        readonly property bool lastKnown: root.isLastKnown(row.modelData)
        readonly property bool charging: root.isDeviceCharging(row.modelData)
        readonly property color tone: root.toneColor(row.pct)

        Rectangle {
            id: hoverBg
            anchors.fill: parent
            radius: Style.space(10)
            color: Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
            visible: rowMouse.containsMouse
        }

        Rectangle {
            id: deviceTile
            width: Style.space(40)
            height: Style.space(40)
            radius: Style.space(12)
            anchors.left: parent.left
            anchors.leftMargin: Style.space(4)
            anchors.verticalCenter: parent.verticalCenter
            color: row.modelData.connected
                ? Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.10)
                : Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.06)
            border.width: 1
            border.color: Qt.rgba(Commons.Color.popups.border.r, Commons.Color.popups.border.g, Commons.Color.popups.border.b, 0.5)

            Text {
                anchors.centerIn: parent
                text: Model.deviceIcon(row.modelData)
                color: row.modelData.connected ? Commons.Color.accent : Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                textFormat: Text.PlainText
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                z: 2
                onClicked: root.openDetail(row.modelData)
            }
        }

        Column {
            id: nameColumn
            anchors.left: deviceTile.right
            anchors.leftMargin: Style.space(10)
            anchors.right: rightColumn.left
            anchors.rightMargin: Style.space(10)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
                width: parent.width
                text: root.deviceTitle(row.modelData)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Item {
                width: parent.width
                height: metaText.implicitHeight

                Rectangle {
                    id: connectedDot
                    width: Style.space(6)
                    height: Style.space(6)
                    radius: width / 2
                    color: Commons.Color.accent
                    visible: row.modelData.connected
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    id: metaText
                    anchors.left: connectedDot.visible ? connectedDot.right : parent.left
                    anchors.leftMargin: connectedDot.visible ? Style.space(6) : 0
                    anchors.right: parent.right
                    text: root.rowMeta(row.modelData)
                    color: row.modelData.connected ? Commons.Color.accent : Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
            }
        }

        Column {
            id: rightColumn
            width: Style.space(64)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(4)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(3)

            Item {
                width: parent.width
                height: batteryRow.implicitHeight

                Row {
                    id: batteryRow
                    anchors.right: parent.right
                    spacing: Style.space(2)

                    Text {
                        visible: row.pct >= 0
                        text: row.pct >= 0 ? Model.batteryGlyph(row.pct) : ""
                        color: row.lastKnown ? Commons.Color.muted : row.tone
                        opacity: row.lastKnown ? 0.7 : 1
                        font.family: Style.font.family
                        font.pixelSize: Style.font.bodySmall
                        textFormat: Text.PlainText
                    }

                    Text {
                        text: row.pct >= 0 ? (row.lastKnown ? "~" : "") + Commons.I18n.formatNumber(row.pct) + "%" : "—"
                        color: row.pct >= 0 ? (row.lastKnown ? Commons.Color.muted : row.tone) : Commons.Color.muted
                        opacity: row.lastKnown ? 0.7 : 1
                        font.family: Style.font.family
                        font.pixelSize: Style.font.bodySmall
                        textFormat: Text.PlainText
                    }

                    Text {
                        visible: row.charging
                        text: "󰂄"
                        color: row.tone
                        font.family: Style.font.family
                        font.pixelSize: Style.font.bodySmall
                        textFormat: Text.PlainText

                        SequentialAnimation on opacity {
                            running: row.charging && Style.duration(1) > 0
                            loops: Animation.Infinite
                            NumberAnimation {
                                to: 0.35
                                duration: Style.duration(700)
                                easing.type: Easing.InOutSine
                            }
                            NumberAnimation {
                                to: 1
                                duration: Style.duration(700)
                                easing.type: Easing.InOutSine
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: gauge
                visible: row.pct >= 0
                width: parent.width
                height: Style.space(4)
                radius: height / 2
                clip: true
                color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.10)

                Rectangle {
                    width: parent.width * Math.max(0, Math.min(100, row.pct)) / 100
                    height: parent.height
                    radius: parent.radius
                    color: row.tone
                    opacity: row.lastKnown ? 0.5 : 1

                    Behavior on width {
                        NumberAnimation {
                            duration: Style.duration(220)
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                Rectangle {
                    id: shimmer
                    visible: row.charging && Style.duration(1) > 0
                    width: Style.space(18)
                    height: parent.height
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.35)
                    x: -shimmer.width

                    SequentialAnimation on x {
                        running: row.charging && Style.duration(1) > 0
                        loops: Animation.Infinite
                        NumberAnimation {
                            from: -shimmer.width
                            to: gauge.width
                            duration: Style.duration(1400)
                            easing.type: Easing.InOutSine
                        }
                        PauseAnimation {
                            duration: Style.duration(300)
                        }
                    }
                }
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openDetail(row.modelData)
        }
    }

    Row {
        id: barRow
        anchors.fill: parent
        spacing: Style.space(2)

        Repeater {
            model: root.barDevices
            delegate: BarIconButton {
                id: barButton
                required property var modelData

                readonly property int pct: root.percentOf(barButton.modelData)
                readonly property bool charging: root.isDeviceCharging(barButton.modelData)

                bar: root.bar
                text: Model.deviceIcon(barButton.modelData)
                labelText: root.percentLabel(barButton.modelData)
                tooltipText: root.deviceTooltip(barButton.modelData)
                active: barButton.pct >= 0 && barButton.pct < root.lowThreshold
                onPressed: function(mouseButton) {
                    if (mouseButton === Qt.RightButton)
                        root.openDetail(barButton.modelData)
                    else
                        root.popupOpen = !root.popupOpen
                }
            }
        }

        BarIconButton {
            id: fallbackButton
            visible: root.barDevices.length === 0
            width: implicitWidth
            height: implicitHeight
            bar: root.bar
            text: root.icon
            labelText: root.lowestPercent >= 0 ? Commons.I18n.formatNumber(root.lowestPercent) + "%" : ""
            tooltipText: root.tooltipText
            active: root.low
            onPressed: function(mouseButton) {
                if (mouseButton === Qt.RightButton)
                    root.toggleRadio()
                else
                    root.popupOpen = !root.popupOpen
            }
        }
    }

    FileView {
        id: podsState
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/librepods/status.json"
        watchChanges: true
        preload: true
        printErrors: false
        onLoaded: root.podsStatus = Model.parseLibrePods(podsState.text())
        onLoadFailed: root.podsStatus = Model.defaultPods()
    }

    FileView {
        id: historyFile
        path: Quickshell.stateDir + "/bluetooth-battery-history.json"
        watchChanges: true
        atomicWrites: true
        preload: true
        printErrors: false
        onLoaded: root.absorbHistory(historyFile.text())
        onSaveFailed: console.warn("bluetooth-battery: could not save history")
    }

    Timer {
        interval: 30000
        repeat: true
        running: root.popupOpen
        onTriggered: {
            root.nowMs = Date.now()
            root.cacheBatteries()
        }
    }

    Timer {
        id: restartScan
        interval: 600
        repeat: false
        onTriggered: {
            if (root.popupOpen && root.radioOn && root.adapter) {
                root.adapter.discovering = true
                root.scanOwned = true
            }
        }
    }

    Repeater {
        model: root.devices
        delegate: Item {
            visible: false
            width: 0
            height: 0
            required property var modelData

            Connections {
                target: modelData
                function onConnectedChanged() { root.noteConnection(modelData) }
                function onBatteryChanged() { root.noteBattery(modelData) }
            }
        }
    }

    PopupCard {
        id: popup
        anchorItem: root
        bar: root.bar
        owner: root
        open: root.popupOpen
        contentWidth: popup.fittedContentWidth(Style.space(360))
        contentHeight: popup.fittedContentHeight(column.implicitHeight)

        Column {
            id: column
            width: parent.width
            spacing: Style.space(12)

            Item {
                width: parent.width
                height: Math.max(headerTile.height, headerColumn.implicitHeight)

                Rectangle {
                    id: headerTile
                    width: Style.space(40)
                    height: Style.space(40)
                    radius: Style.space(12)
                    anchors.left: parent.left
                    anchors.top: parent.top
                    color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: root.radioOn ? "󰂯" : "󰂲"
                        color: root.radioOn ? Commons.Color.accent : Commons.Color.muted
                        font.family: Style.font.family
                        font.pixelSize: Style.font.heading
                        textFormat: Text.PlainText
                    }
                }

                Column {
                    id: headerColumn
                    anchors.left: headerTile.right
                    anchors.leftMargin: Style.space(10)
                    anchors.right: radioToggle.left
                    anchors.rightMargin: Style.space(10)
                    anchors.verticalCenter: headerTile.verticalCenter
                    spacing: Style.space(2)

                    Text {
                        width: parent.width
                        text: strings.t("popup.title")
                        color: Commons.Color.popups.text
                        font.family: Style.font.family
                        font.pixelSize: Style.font.title
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }

                    Text {
                        width: parent.width
                        text: root.headerStatus
                        color: Commons.Color.muted
                        font.family: Style.font.family
                        font.pixelSize: Style.font.caption
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                ToggleSwitch {
                    id: radioToggle
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.radioOn
                    foreground: Commons.Color.popups.text
                    onToggled: root.toggleRadio()
                }
            }

            Row {
                id: scanRow
                visible: root.detailDevice === null
                spacing: Style.space(8)

                Rectangle {
                    id: scanChip
                    width: scanContent.implicitWidth + Style.space(20)
                    height: Style.space(26)
                    radius: height / 2
                    color: scanMouse.containsMouse && root.radioOn
                        ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
                        : "transparent"
                    border.width: 1
                    border.color: Commons.Color.popups.border
                    opacity: root.radioOn ? 1 : 0.45

                    Row {
                        id: scanContent
                        anchors.centerIn: parent
                        height: parent.height
                        spacing: Style.space(6)

                        Text {
                            height: parent.height
                            verticalAlignment: Text.AlignVCenter
                            text: "󰐷"
                            color: root.radioOn ? Commons.Color.accent : Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            textFormat: Text.PlainText
                        }

                        Text {
                            height: parent.height
                            verticalAlignment: Text.AlignVCenter
                            text: root.adapter && root.adapter.discovering
                                ? strings.t("popup.stopScan")
                                : strings.t("popup.scan")
                            color: root.radioOn ? Commons.Color.popups.text : Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.radioOn
                        cursorShape: root.radioOn ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.toggleScan()
                    }
                }

                Rectangle {
                    id: refreshChip
                    width: refreshContent.implicitWidth + Style.space(20)
                    height: Style.space(26)
                    radius: height / 2
                    color: refreshMouse.containsMouse && root.radioOn
                        ? Style.hoverFillFor(Commons.Color.popups.text, Commons.Color.accent)
                        : "transparent"
                    border.width: 1
                    border.color: Commons.Color.popups.border
                    opacity: root.radioOn ? 1 : 0.45

                    Row {
                        id: refreshContent
                        anchors.centerIn: parent
                        height: parent.height
                        spacing: Style.space(6)

                        Text {
                            height: parent.height
                            verticalAlignment: Text.AlignVCenter
                            text: "󰑐"
                            color: root.radioOn ? Commons.Color.accent : Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            textFormat: Text.PlainText
                            rotation: root.refreshTurns * 360
                            Behavior on rotation {
                                NumberAnimation {
                                    duration: Style.duration(650)
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }

                        Text {
                            height: parent.height
                            verticalAlignment: Text.AlignVCenter
                            text: strings.t("popup.refresh")
                            color: root.radioOn ? Commons.Color.popups.text : Commons.Color.muted
                            font.family: Style.font.family
                            font.pixelSize: Style.font.caption
                            textFormat: Text.PlainText
                        }
                    }

                    MouseArea {
                        id: refreshMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.radioOn
                        cursorShape: root.radioOn ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.refreshScan()
                    }
                }
            }

            DeviceDetail {
                visible: root.detailDevice !== null
                width: parent.width
                dev: root.detailDevice
                entry: root.historyEntry(root.detailDevice)
                pods: root.podsStatus
                nowMs: root.nowMs
                lowThreshold: root.lowThreshold
                onBackRequested: root.detailDevice = null
                onToggleRequested: root.activateDevice(root.detailDevice)
            }

            EmptyState {
                visible: !root.adapter && root.detailDevice === null
                glyph: "󰂲"
                message: strings.t("popup.noAdapter")
            }

            EmptyState {
                visible: !!root.adapter && !root.radioOn && root.detailDevice === null
                glyph: "󰂲"
                message: strings.t("popup.off")
                hint: strings.t("popup.offHint")
                actionLabel: strings.t("popup.turnOn")
                onActionTriggered: root.toggleRadio()
            }

            EmptyState {
                visible: root.radioOn && !root.hasDevices && root.detailDevice === null
                glyph: "󰂯"
                message: strings.t("popup.noDevices")
                hint: strings.t("popup.noDevicesHint")
            }

            Flickable {
                id: deviceFlick
                visible: root.radioOn && root.hasDevices && root.detailDevice === null
                width: parent.width
                height: Math.min(rowsColumn.implicitHeight, Style.space(360))
                contentWidth: width
                contentHeight: rowsColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: rowsColumn
                    width: deviceFlick.width
                    spacing: Style.space(8)

                    SectionHeader {
                        visible: root.connected.length > 0
                        title: strings.t("popup.sectionConnected")
                    }

                    Repeater {
                        model: root.connected
                        delegate: DeviceRow {
                            width: rowsColumn.width
                        }
                    }

                    SectionHeader {
                        visible: root.known.length > 0
                        title: strings.t("popup.sectionRemembered")
                    }

                    Repeater {
                        model: root.known
                        delegate: DeviceRow {
                            width: rowsColumn.width
                        }
                    }

                    SectionHeader {
                        visible: root.nearby.length > 0
                        title: strings.t("popup.sectionNearby")
                    }

                    Repeater {
                        model: root.nearby
                        delegate: DeviceRow {
                            width: rowsColumn.width
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Style.space(30)
                visible: root.radioOn && root.detailDevice === null

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: strings.t("popup.showBarChips")
                    color: Commons.Color.muted
                    font.family: Style.font.family
                    font.pixelSize: Style.font.caption
                    textFormat: Text.PlainText
                }

                ToggleSwitch {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    checked: root.barDevicesVisible
                    foreground: Commons.Color.popups.text
                    onToggled: root.setBarDevicesVisible(!root.barDevicesVisible)
                }
            }

            Rectangle {
                visible: root.radioOn && root.hasDevices && root.detailDevice === null
                width: parent.width
                height: 1
                color: Commons.Color.popups.border
                opacity: 0.5
            }

            Text {
                visible: root.airpodsHintVisible && root.detailDevice === null
                width: parent.width
                text: strings.t("popup.airpodsBatteryHint")
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            Text {
                visible: root.radioOn && root.hasDevices && root.detailDevice === null
                width: parent.width
                text: strings.t("popup.footerHint")
                color: Commons.Color.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.caption
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
    }
}
