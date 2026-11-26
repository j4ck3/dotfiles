pragma Singleton
import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root

    property bool volumeOpen: false
    property bool displayOpen: false
    property bool mediaOpen: false
    property bool powerOpen: false
    property bool utilitiesOpen: false
    property bool shortcutsOpen: false
    property bool launcherOpen: false
    property bool sessionOpen: false
    property bool clipboardOpen: false
    property bool dashboardOpen: false
    property bool towerOpen: false
    property bool clockOpen: false
    property bool mouseOpen: false
    // Handy center overlay — independent of closeAll() so launcher won't kill REC UI
    property bool dictationOpen: false
    // Any popup docked to the bar is open: keeps an auto-hidden bar revealed
    // while the pointer is on the popup card instead of the bar.
    readonly property bool barPopupOpen: volumeOpen || displayOpen || mediaOpen
        || powerOpen || utilitiesOpen || towerOpen || clockOpen || mouseOpen
    property string dictationPhase: "" // "rec" | "tx" | ""
    property var waveLevels: Array(48).fill(0.06)
    property real waveGain: 0.15

    readonly property string lockscreenPath: {
        // Kept for reference; lockSession() uses hyprlock (QS lock disabled).
        const u = Qt.resolvedUrl("./lockscreen.qml").toString()
        return u.replace(/^file:\/\//, "")
    }

    // Hover bridges (bar trigger ↔ popup card). Overlay must not cover the bar
    // or the trigger loses hover and the popup flash-loops open/close.
    property bool volumeHover: false
    // Display: bar + card tracked separately so card HoverHandler(false) on
    // open does not kill popup while pointer still on BRT.
    property bool displayBarHover: false
    property bool displayCardHover: false
    property bool displayPinned: false
    readonly property bool displayHover: displayBarHover || displayCardHover || displayPinned
    property bool powerHover: false
    property bool utilitiesHover: false
    property bool mediaHover: false
    property bool towerHover: false
    property bool clockHover: false
    property bool mouseHover: false

    // Bar → popup: distance from screen right to center card under trigger.
    property int mediaPopupRightMargin: 280
    // Left bar → distance from screen top to card top (below in-bar media).
    property int mediaPopupTopMargin: Theme.widgetTopGap
    property int volumePopupRightMargin: 210
    property int displayPopupRightMargin: 210
    property int powerPopupRightMargin: 16
    property int utilitiesPopupRightMargin: 210
    property int towerPopupRightMargin: 210
    property int clockPopupRightMargin: 210
    property int clockPopupTopMargin: Theme.widgetTopGap
    // Mouse popup: vertical bar docks beside the trigger (card centered on
    // mousePopupAnchorY); top bar centers the card under it (right margin).
    property int mousePopupAnchorY: 0
    property int mousePopupRightMargin: 210
    // Last ulx-battery.py payload, published by the bar's MouseBattery module.
    property var mouseBattery: ({ ok: false })
    property int notifRightMargin: 14

    function clampPopupMargin(margin: int, cardW: int, screenW: int): int {
        return Math.max(16, Math.min(margin, Math.max(16, screenW - cardW - 16)))
    }

    SoundEffect {
        id: hoverSfx
        source: Qt.resolvedUrl("./assets/hover-select.wav")
        volume: 0.7
    }

    function playHoverSound(): void {
        hoverSfx.play()
    }

    Timer {
        id: volumeCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.volumeHover)
                root.volumeOpen = false
        }
    }

    Timer {
        id: displayCloseTimer
        interval: 220
        onTriggered: {
            if (!root.displayBarHover && !root.displayCardHover && !root.displayPinned)
                root.displayOpen = false
        }
    }

    Timer {
        id: powerCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.powerHover)
                root.powerOpen = false
        }
    }

    Timer {
        id: utilitiesCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.utilitiesHover)
                root.utilitiesOpen = false
        }
    }

    Timer {
        id: mediaCloseTimer
        interval: 80
        onTriggered: {
            if (!root.mediaHover)
                root.mediaOpen = false
        }
    }

    Timer {
        id: towerCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.towerHover)
                root.towerOpen = false
        }
    }

    Timer {
        id: clockCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.clockHover)
                root.clockOpen = false
        }
    }

    Timer {
        id: mouseCloseTimer
        interval: Theme.barVertical ? 220 : 80
        onTriggered: {
            if (!root.mouseHover)
                root.mouseOpen = false
        }
    }

    function closeOthers(except: string): void {
        if (except !== "volume")
            volumeOpen = false
        if (except !== "display")
            displayOpen = false
        if (except !== "media")
            mediaOpen = false
        if (except !== "power")
            powerOpen = false
        if (except !== "utilities")
            utilitiesOpen = false
        shortcutsOpen = false
        launcherOpen = false
        clipboardOpen = false
        if (except !== "dashboard")
            dashboardOpen = false
        if (except !== "tower")
            towerOpen = false
        if (except !== "clock")
            clockOpen = false
        if (except !== "mouse")
            mouseOpen = false
        if (except !== "volume") {
            volumeHover = false
            volumeCloseTimer.stop()
        }
        if (except !== "display") {
            displayBarHover = false
            displayCardHover = false
            displayPinned = false
            displayCloseTimer.stop()
        }
        if (except !== "power") {
            powerHover = false
            powerCloseTimer.stop()
        }
        if (except !== "utilities") {
            utilitiesHover = false
            utilitiesCloseTimer.stop()
        }
        if (except !== "media") {
            mediaHover = false
            mediaCloseTimer.stop()
        }
        if (except !== "tower") {
            towerHover = false
            towerCloseTimer.stop()
        }
        if (except !== "clock") {
            clockHover = false
            clockCloseTimer.stop()
        }
        if (except !== "mouse") {
            mouseHover = false
            mouseCloseTimer.stop()
        }
    }

    function setVolumeHover(inside: bool): void {
        volumeHover = inside
        if (inside) {
            volumeCloseTimer.stop()
            if (!volumeOpen) {
                playHoverSound()
                closeOthers("volume")
                volumeOpen = true
            }
        } else {
            volumeCloseTimer.restart()
        }
    }

    function syncDisplayOpen(): void {
        if (displayBarHover || displayCardHover || displayPinned) {
            displayCloseTimer.stop()
            if (!displayOpen) {
                playHoverSound()
                closeOthers("display")
                displayOpen = true
            }
        } else {
            displayCloseTimer.restart()
        }
    }

    function setDisplayBarHover(inside: bool): void {
        displayBarHover = inside
        syncDisplayOpen()
    }

    function setDisplayCardHover(inside: bool): void {
        displayCardHover = inside
        syncDisplayOpen()
    }

    function setDisplayPinned(pinned: bool): void {
        displayPinned = pinned
        if (pinned) {
            displayCloseTimer.stop()
            if (!displayOpen) {
                playHoverSound()
                closeOthers("display")
                displayOpen = true
            }
        } else {
            syncDisplayOpen()
        }
    }

    // Back-compat for older call sites
    function setDisplayHover(inside: bool): void {
        setDisplayBarHover(inside)
    }

    function setPowerHover(inside: bool): void {
        powerHover = inside
        if (inside) {
            powerCloseTimer.stop()
            if (!powerOpen) {
                playHoverSound()
                closeOthers("power")
                powerOpen = true
            }
        } else {
            powerCloseTimer.restart()
        }
    }

    function setUtilitiesHover(inside: bool): void {
        utilitiesHover = inside
        if (inside) {
            utilitiesCloseTimer.stop()
            if (!utilitiesOpen) {
                playHoverSound()
                closeOthers("utilities")
                utilitiesOpen = true
            }
        } else {
            utilitiesCloseTimer.restart()
        }
    }

    function setMediaHover(inside: bool): void {
        mediaHover = inside
        if (inside) {
            mediaCloseTimer.stop()
            if (!mediaOpen) {
                playHoverSound()
                closeOthers("media")
                mediaOpen = true
            }
        } else {
            mediaCloseTimer.restart()
        }
    }

    function setTowerHover(inside: bool): void {
        towerHover = inside
        if (inside) {
            towerCloseTimer.stop()
            if (!towerOpen) {
                playHoverSound()
                closeOthers("tower")
                towerOpen = true
            }
        } else {
            towerCloseTimer.restart()
        }
    }

    function setClockHover(inside: bool): void {
        clockHover = inside
        if (inside) {
            clockCloseTimer.stop()
            if (!clockOpen) {
                playHoverSound()
                closeOthers("clock")
                clockOpen = true
            }
        } else {
            clockCloseTimer.restart()
        }
    }

    function setMouseHover(inside: bool): void {
        mouseHover = inside
        if (inside) {
            mouseCloseTimer.stop()
            if (!mouseOpen) {
                playHoverSound()
                closeOthers("mouse")
                mouseOpen = true
            }
        } else {
            mouseCloseTimer.restart()
        }
    }

    // Resolved against this file's directory (config root)
    readonly property string scriptsDir: {
        const u = Qt.resolvedUrl("./scripts").toString()
        return u.replace(/^file:\/\//, "")
    }

    readonly property string sessionActionScript: {
        const home = Quickshell.env("HOME") || ""
        return home + "/.config/hypr/scripts/session-action"
    }

    readonly property string superTapScript: {
        const home = Quickshell.env("HOME") || ""
        return home + "/.config/hypr/scripts/super-tap-dashboard"
    }

    function cancelSuperTap(): void {
        Quickshell.execDetached([superTapScript, "cancel"])
    }

    function closeAll(): void {
        volumeOpen = false
        displayOpen = false
        mediaOpen = false
        powerOpen = false
        utilitiesOpen = false
        shortcutsOpen = false
        launcherOpen = false
        sessionOpen = false
        clipboardOpen = false
        dashboardOpen = false
        towerOpen = false
        clockOpen = false
        mouseOpen = false
        volumeHover = false
        displayBarHover = false
        displayCardHover = false
        displayPinned = false
        powerHover = false
        utilitiesHover = false
        mediaHover = false
        towerHover = false
        clockHover = false
        mouseHover = false
        volumeCloseTimer.stop()
        displayCloseTimer.stop()
        powerCloseTimer.stop()
        utilitiesCloseTimer.stop()
        mediaCloseTimer.stop()
        towerCloseTimer.stop()
        clockCloseTimer.stop()
        mouseCloseTimer.stop()
    }

    function toggleVolume(): void {
        cancelSuperTap()
        const next = !volumeOpen
        closeAll()
        volumeOpen = next
    }

    function toggleDisplay(): void {
        cancelSuperTap()
        const next = !(displayOpen && displayPinned)
        closeAll()
        if (next) {
            displayPinned = true
            displayOpen = true
        }
    }

    function toggleClock(): void {
        cancelSuperTap()
        const next = !clockOpen
        closeAll()
        clockOpen = next
    }

    function toggleMedia(): void {
        cancelSuperTap()
        const next = !mediaOpen
        closeAll()
        mediaOpen = next
    }

    function togglePower(): void {
        cancelSuperTap()
        const next = !powerOpen
        closeAll()
        powerOpen = next
    }

    function toggleUtilities(): void {
        cancelSuperTap()
        const next = !utilitiesOpen
        closeAll()
        utilitiesOpen = next
    }

    function toggleShortcuts(): void {
        cancelSuperTap()
        const next = !shortcutsOpen
        closeAll()
        shortcutsOpen = next
    }

    function toggleLauncher(): void {
        cancelSuperTap()
        const next = !launcherOpen
        closeAll()
        launcherOpen = next
    }

    function toggleSession(): void {
        cancelSuperTap()
        const next = !sessionOpen
        closeAll()
        sessionOpen = next
    }

    function toggleClipboard(): void {
        cancelSuperTap()
        const next = !clipboardOpen
        closeAll()
        clipboardOpen = next
    }

    property double lastDashboardToggleMs: 0

    function toggleDashboard(): void {
        const now = Date.now()
        // Voyager / dual devices can fire Super release twice → open then instant close.
        if (now - lastDashboardToggleMs < 400)
            return
        lastDashboardToggleMs = now
        const next = !dashboardOpen
        closeAll()
        dashboardOpen = next
    }

    // Tower RAM notification: fire once when RAM reaches 80%, re-arm below 75%.
    // Lives in the singleton so multiple bars (one per screen) notify only once.
    property bool towerRamNotified: false

    function reportTowerRam(pct: int, used: string, total: string): void {
        if (pct >= 80 && !towerRamNotified) {
            towerRamNotified = true
            Quickshell.execDetached([
                "notify-send", "-u", "critical", "-a", "Tower",
                "Tower RAM at " + pct + "%",
                used + " / " + total + " G used"
            ])
        } else if (pct < 75 && towerRamNotified) {
            towerRamNotified = false
        }
    }

    function toggleTower(): void {
        cancelSuperTap()
        const next = !towerOpen
        closeAll()
        if (next) {
            towerOpen = true
            towerHover = true
        }
    }

    function lockSession(): void {
        closeAll()
        // hyprlock — Quickshell WlSessionLock was crashing the Hyprland session.
        Quickshell.execDetached(["sh", "-c", "pidof hyprlock || hyprlock"])
    }

    function cancelDictation(): void {
        root.dictationOpen = false
        root.dictationPhase = ""
    }

    function applyWaveLevels(raw: string): void {
        const t = (raw || "").trim()
        if (!t.startsWith("["))
            return
        try {
            const arr = JSON.parse(t)
            if (!Array.isArray(arr) || arr.length === 0)
                return
            let peak = 0
            for (let i = 0; i < arr.length; i++)
                peak = Math.max(peak, Number(arr[i]) || 0)
            const target = Math.max(0.12, peak)
            root.waveGain = root.waveGain * 0.94 + target * 0.06
            const scale = 1 / Math.max(0.18, root.waveGain)
            const next = []
            for (let i = 0; i < 48; i++) {
                let v = (Number(arr[i]) || 0) * scale
                v = Math.max(0, Math.min(1, v))
                next.push(Math.max(0.06, v))
            }
            root.waveLevels = next
        } catch (e) {
        }
    }

    function applyDictationStatus(raw: string): void {
        const t = (raw || "").trim()
        if (!t.startsWith("{")) {
            root.dictationOpen = false
            root.dictationPhase = ""
            return
        }
        try {
            const j = JSON.parse(t)
            const cls = j.class || ""
            const text = (j.text || "").replace(/\\n/g, "\n")
            if (cls === "hidden" || cls === "") {
                root.dictationOpen = false
                root.dictationPhase = ""
                return
            }
            // MIC/OFF or starting… → no overlay
            if (text.indexOf("OFF") >= 0 || text.indexOf("…") >= 0 || text.indexOf("...") >= 0) {
                root.dictationOpen = false
                root.dictationPhase = ""
                return
            }
            if (cls === "high" || text.indexOf("REC") >= 0) {
                root.dictationPhase = "rec"
                root.dictationOpen = true
                root.waveGain = 0.15
                return
            }
            // TX only — not generic "active" (starting uses active too)
            if (text.indexOf("TX") >= 0) {
                root.dictationPhase = "tx"
                root.dictationOpen = true
                return
            }
            root.dictationOpen = false
            root.dictationPhase = ""
        } catch (e) {
            root.dictationOpen = false
            root.dictationPhase = ""
        }
    }

    Process {
        id: dictationStatusProc
        command: [root.scriptsDir + "/dictation-status.sh"]
        running: false
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: root.applyDictationStatus(text)
        }
    }

    Process {
        id: dictationWaveProc
        command: [root.scriptsDir + "/dictation-waveform.sh"]
        running: root.dictationPhase === "rec"

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => root.applyWaveLevels(line)
        }
    }

    Timer {
        interval: 350
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: dictationStatusProc.running = true
    }

    function focusedScreen(): var {
        const mon = Hyprland.focusedMonitor
        const screens = Quickshell.screens
        if (!screens || screens.length === 0)
            return null
        if (!mon)
            return screens[0]
        for (let i = 0; i < screens.length; i++) {
            if (screens[i].name === mon.name)
                return screens[i]
        }
        return screens[0]
    }
}
