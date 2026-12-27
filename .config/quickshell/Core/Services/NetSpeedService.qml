pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core.Services

// Native Quickshell network throughput sampler reading /proc/net/dev and
// /proc/net/route via FileView (zero persistent Python subprocess).
// Paused in Game Mode, Eco Visuals Max, and while the session is locked.
Item {
    id: root

    property real downloadBps: 0
    property real uploadBps: 0

    property int consumerCount: 0
    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive
        && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool active: root.consumerCount > 0
        && (SettingsService.barIslandMode || SettingsService.barConvexMode)
        && !DisplayProfileService.gameModeActive
        && !AppState.screenLocked
        && !root.ecoVisualsMax

    function addConsumer() {
        root.consumerCount += 1;
    }

    function removeConsumer() {
        root.consumerCount = Math.max(0, root.consumerCount - 1);
    }

    property string routeIface: ""
    property string prevIfaceKey: ""
    property real prevRxBytes: 0
    property real prevTxBytes: 0
    property double prevSampleMs: 0
    property int routeRefreshTicks: 0

    function isVirtualInterface(name) {
        return /^(lo|docker|br-|virbr|veth|podman|cni|kube|tun|tap|wg|proton|tailscale|zt|dummy)/.test(name);
    }

    function resetBaseline() {
        root.downloadBps = 0;
        root.uploadBps = 0;
        root.prevIfaceKey = "";
        root.prevRxBytes = 0;
        root.prevTxBytes = 0;
        root.prevSampleMs = 0;
        root.routeRefreshTicks = 0;
    }

    function parseProcRoute(rawText) {
        const lines = String(rawText || "").split(/\r?\n/);
        let bestIface = "";
        let bestMaskRank = -1;
        let bestMetric = Infinity;

        for (let i = 1; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line === "")
                continue;
            const cols = line.split(/\s+/);
            if (cols.length < 8)
                continue;
            const iface = cols[0];
            const dest = cols[1].toUpperCase();
            const flags = parseInt(cols[3], 16);
            const metric = parseInt(cols[6], 10);
            const mask = cols[7].toUpperCase();

            // Skip inactive routes (RTF_UP = 0x1) and loopback.
            if (!iface || iface === "lo" || !Number.isFinite(flags) || (flags & 1) === 0)
                continue;
            if (dest !== "00000000")
                continue;

            // Prefer /1 split-tunnel default route (e.g. VPN) over /0, then lowest metric.
            let maskRank = -1;
            if (mask === "80000000" || mask === "00000080")
                maskRank = 1;
            else if (mask === "00000000")
                maskRank = 0;
            else
                continue;

            const safeMetric = Number.isFinite(metric) ? metric : 999999;
            if (maskRank > bestMaskRank || (maskRank === bestMaskRank && safeMetric < bestMetric)) {
                bestMaskRank = maskRank;
                bestMetric = safeMetric;
                bestIface = iface;
            }
        }

        if (bestIface !== root.routeIface)
            root.routeIface = bestIface;
    }

    function parseProcNetDev(rawText) {
        if (!root.active)
            return;

        const lines = String(rawText || "").split(/\r?\n/);
        const counters = Object.create(null);
        const allNames = [];
        const physNames = [];

        for (let i = 2; i < lines.length; i++) {
            const line = lines[i];
            const colonIdx = line.indexOf(":");
            if (colonIdx === -1)
                continue;
            const iface = line.slice(0, colonIdx).trim();
            if (!iface || iface === "lo")
                continue;
            const cols = line.slice(colonIdx + 1).trim().split(/\s+/);
            if (cols.length < 9)
                continue;
            const rx = Number(cols[0]);
            const tx = Number(cols[8]);
            if (!Number.isFinite(rx) || !Number.isFinite(tx))
                continue;

            counters[iface] = { "rx": rx, "tx": tx };
            allNames.push(iface);
            if (!root.isVirtualInterface(iface))
                physNames.push(iface);
        }

        let ifaceKey = "";
        let totalRx = 0;
        let totalTx = 0;

        if (root.routeIface !== "" && counters[root.routeIface] !== undefined) {
            ifaceKey = "route:" + root.routeIface;
            totalRx = counters[root.routeIface].rx;
            totalTx = counters[root.routeIface].tx;
        } else if (physNames.length > 0) {
            physNames.sort();
            ifaceKey = "phys:" + physNames.join(",");
            for (let i = 0; i < physNames.length; i++) {
                totalRx += counters[physNames[i]].rx;
                totalTx += counters[physNames[i]].tx;
            }
        } else if (allNames.length > 0) {
            allNames.sort();
            ifaceKey = "all:" + allNames.join(",");
            for (let i = 0; i < allNames.length; i++) {
                totalRx += counters[allNames[i]].rx;
                totalTx += counters[allNames[i]].tx;
            }
        } else {
            root.resetBaseline();
            return;
        }

        const nowMs = Date.now();
        if (ifaceKey !== root.prevIfaceKey || root.prevSampleMs <= 0) {
            root.prevIfaceKey = ifaceKey;
            root.prevRxBytes = totalRx;
            root.prevTxBytes = totalTx;
            root.prevSampleMs = nowMs;
            root.downloadBps = 0;
            root.uploadBps = 0;
            return;
        }

        const elapsedSec = Math.max((nowMs - root.prevSampleMs) / 1000.0, 0.05);
        const rxDelta = Math.max(0, totalRx - root.prevRxBytes);
        const txDelta = Math.max(0, totalTx - root.prevTxBytes);

        root.prevRxBytes = totalRx;
        root.prevTxBytes = totalTx;
        root.prevSampleMs = nowMs;
        root.downloadBps = Math.round(rxDelta / elapsedSec);
        root.uploadBps = Math.round(txDelta / elapsedSec);
    }

    onActiveChanged: {
        if (!root.active)
            root.resetBaseline();
    }

    FileView {
        id: routeView

        path: "/proc/net/route"
        watchChanges: false
        printErrors: false
        onLoaded: root.parseProcRoute(text())
    }

    FileView {
        id: netDevView

        path: "/proc/net/dev"
        watchChanges: false
        printErrors: false
        onLoaded: root.parseProcNetDev(text())
    }

    Timer {
        id: sampleTimer

        interval: 1000
        repeat: true
        running: root.active
        triggeredOnStart: true
        onTriggered: {
            if (root.routeRefreshTicks <= 0) {
                root.routeRefreshTicks = 10;
                routeView.reload();
            } else {
                root.routeRefreshTicks -= 1;
            }
            netDevView.reload();
        }
    }
}
