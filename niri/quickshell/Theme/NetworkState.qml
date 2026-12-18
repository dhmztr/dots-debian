pragma Singleton
import QtQuick
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Bluetooth

// Wi-Fi / ethernet / Bluetooth state for the bar popups and the dashboard.
// NetworkManager and BlueZ are read over D-Bus (Quickshell.Networking /
// Quickshell.Bluetooth): changes arrive as events, scans run only while the
// Wi-Fi popup is open. Replaces nmcli / bluetoothctl polls every 5-10 s.
// The property and function names are what the widgets already used.
QtObject {
    id: root

    // ── devices ──
    readonly property var _wifiDev: Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null
    readonly property var _wiredDev: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected)
                                     || null
    readonly property var _wifiNets: _wifiDev ? _wifiDev.networks.values : []
    readonly property var _curNet: _wifiNets.find(n => n.connected) || null

    // ── network state (single source of truth - Bar popup + Dashboard) ──
    readonly property bool   wifiOn:   Networking.wifiEnabled
    readonly property string wifiDev:  _wifiDev ? _wifiDev.name : ""
    readonly property string wifiName: _curNet ? _curNet.name : ""
    readonly property int    wifiSignal: _curNet ? Math.round(_curNet.signalStrength * 100) : 0
    readonly property bool   ethOn:    _wiredDev !== null
    readonly property string ethConn:  _wiredDev && _wiredDev.network ? _wiredDev.network.name : (_wiredDev ? _wiredDev.name : "")
    readonly property string connType: ethOn ? "ethernet" : wifiName !== "" ? "wifi" : ""
    property string wifiIP: ""

    // [{ ssid, signal 0-100, security label ("" = open), inUse }], strongest first
    readonly property var networks: {
        const seen = new Set()
        const list = []
        for (const n of _wifiNets) {
            if (!n.name || seen.has(n.name)) continue
            seen.add(n.name)
            list.push({ ssid: n.name, signal: Math.round(n.signalStrength * 100),
                        security: root._secLabel(n.security), inUse: n.connected })
        }
        list.sort((a, b) => (b.inUse ? 100 : 0) - (a.inUse ? 100 : 0) || b.signal - a.signal)
        return list
    }
    function _secLabel(s) {
        switch (s) {
        case WifiSecurityType.Open: case WifiSecurityType.Owe: case WifiSecurityType.Unknown: return ""
        case WifiSecurityType.WpaPsk: return "WPA"
        case WifiSecurityType.Wpa2Psk: return "WPA2"
        case WifiSecurityType.Sae: return "WPA3"
        case WifiSecurityType.Wpa3SuiteB192: return "WPA3-Enterprise"
        case WifiSecurityType.Wpa2Eap: case WifiSecurityType.WpaEap: return "802.1X"
        default: return "WEP"
        }
    }

    // ── wifi action state ──
    property string connectingSSID:     ""
    property string lastWifiError:      ""
    property string lastAttemptSSID:    ""
    property bool   lastAttemptSecured: false
    property bool   wifiMenuOpen:       false   // written by the bar widget; gates radio scans

    // scan only while the popup is open (no radio wakeups otherwise)
    readonly property Binding _scanner: Binding {
        when: root._wifiDev !== null
        target: root._wifiDev
        property: "scannerEnabled"
        value: root.wifiMenuOpen && root.wifiOn
    }

    // IPv4 of the active connection: not in the Networking API, so read once
    // whenever the connection changes (not polled)
    readonly property Process _ipProc: Process {
        command: ["sh", "-c", "ip -4 -o addr show scope global | awk '{print $2\" \"$4}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const dev = root.ethOn && root._wiredDev ? root._wiredDev.name : root.wifiDev
                let ip = ""
                for (const l of this.text.trim().split("\n")) {
                    const p = l.split(" ")
                    if (p[0] === dev && p[1]) { ip = p[1].split("/")[0]; break }
                }
                root.wifiIP = root.connType !== "" ? ip : ""
            }
        }
    }
    readonly property Timer _ipDelay: Timer {     // DHCP needs a moment after "connected"
        interval: 1500
        onTriggered: { root._ipProc.running = false; root._ipProc.running = true }
    }
    onConnTypeChanged: _ipDelay.restart()
    onWifiNameChanged: _ipDelay.restart()

    function _net(ssid) { return root._wifiNets.find(n => n.name === ssid) || null }

    // the network a connect was started on: its failure / success ends the attempt
    property var _attempt: null
    readonly property Connections _attemptWatch: Connections {
        target: root._attempt
        ignoreUnknownSignals: true
        function onConnectionFailed(reason) {
            root.connectingSSID = ""
            root.lastWifiError = reason === ConnectionFailReason.NoSecrets ? "Password required or wrong"
                               : ConnectionFailReason.toString(reason)
            root._attempt = null
        }
        function onConnectedChanged() {
            if (root._attempt && root._attempt.connected) {
                root.connectingSSID = ""
                root.lastWifiError = ""
                root._attempt = null
            }
        }
    }

    // ── wifi actions ──
    function refreshWifi() {}   // live; scanning follows wifiMenuOpen

    function toggleWifi() { Networking.wifiEnabled = !Networking.wifiEnabled }

    function connectToNetwork(ssid, secured) {
        const n = _net(ssid)
        root.lastAttemptSSID = ssid
        root.lastAttemptSecured = secured
        root.lastWifiError = ""
        if (!n) { root.lastWifiError = "Network not found"; return }
        // secured and never used: ask for the password right away (the bar
        // widget opens its prompt when lastWifiError is set for a secured try)
        if (secured && !n.known) { root.lastWifiError = "Password required"; return }
        root.connectingSSID = ssid
        root._attempt = n
        n.connect()
    }

    function connectWithPassword(ssid, pass) {
        const n = _net(ssid)
        root.lastAttemptSSID = ssid
        root.lastAttemptSecured = true
        root.lastWifiError = ""
        if (!n) { root.lastWifiError = "Network not found"; return }
        root.connectingSSID = ssid
        root._attempt = n
        n.connectWithPsk(pass)
    }

    function disconnectWifi() { if (root._curNet) root._curNet.disconnect() }

    // ── bluetooth ──
    readonly property var _adapter: Bluetooth.defaultAdapter
    readonly property var _btDevs: _adapter ? _adapter.devices.values : []
    readonly property var _btConnected: _btDevs.find(d => d.connected) || null

    readonly property bool   btOn:     _adapter ? _adapter.enabled : false
    readonly property bool   btConn:   _btConnected !== null
    readonly property string btDevice: _btConnected ? _btConnected.name : ""
    readonly property string btMAC:    _btConnected ? _btConnected.address : ""
    readonly property var    pairedDevs: _btDevs.filter(d => d.paired).map(d => ({
        mac: d.address, name: d.name || d.deviceName || d.address, connected: d.connected
    }))
    // devices seen by a scan that are not paired yet (BT popup "scan" list)
    readonly property var    scannedDevs: _btDevs.filter(d => !d.paired).map(d => ({
        mac: d.address, name: d.name || d.deviceName || d.address
    }))
    property string lastBtError: ""

    function _bt(mac) { return root._btDevs.find(d => d.address === mac) || null }

    function toggleBluetooth() { if (_adapter) _adapter.enabled = !_adapter.enabled }
    function setScanning(on)   { if (_adapter) _adapter.discovering = on }
    function disconnectDevice(mac) { const d = _bt(mac); if (d) d.disconnect() }
    function connectDevice(mac) {
        const d = _bt(mac)
        root.lastBtError = ""
        if (!d) return
        d.connect()
        _btWatch.mac = mac; _btWatch.restart()
    }
    function pairDevice(mac) {
        const d = _bt(mac)
        root.lastBtError = ""
        if (!d) return
        d.trusted = true
        d.pair()
        _btWatch.mac = mac; _btWatch.restart()
    }
    function removeDevice(mac) { const d = _bt(mac); if (d) d.forget() }

    // BlueZ reports no error to us: a connect / pair that has not succeeded
    // after 20 s is shown as failed
    readonly property Timer _btWatch: Timer {
        property string mac: ""
        interval: 20000
        onTriggered: {
            const d = root._bt(mac)
            if (d && !d.connected && !d.paired) root.lastBtError = "Pairing failed"
            else if (d && !d.connected) root.lastBtError = "Connect failed"
        }
    }
}
