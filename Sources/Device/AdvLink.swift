@preconcurrency import CoreBluetooth
import Combine
import Foundation

struct ProbeError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

/// Credits: interoperates with the Manina AI (Henry Yuan) BLE application protocol.
@MainActor
final class AdvLink: NSObject, ObservableObject {
    @Published private(set) var label = String(localized: "No board")
    /// The connected board, by its advertised name and the board its status names, for display only: any ESP32
    /// running the MuseDive firmware offers the same service, and several can be in reach.
    @Published private(set) var boardName = ""
    @Published private(set) var paired = false
    @Published private(set) var hid = false
    @Published private(set) var busy = false
    /// What the board says about an instruction of its own (see BoardLine).
    var onBoard: ((BoardLine.Message) -> Void)?
    private var central: CBCentralManager!
    private var board: CBPeripheral?
    private var cmd: CBCharacteristic?
    private var reply: CBCharacteristic?
    private var status: CBCharacteristic?
    private var net: CBCharacteristic?
    // The board answers every phone it knows; a random start keeps another session's reply from matching ours.
    private var nextID = UInt32.random(in: 1...1_000_000)
    private var current: (UInt32, CheckedContinuation<Void, Error>)?
    private var timeout: Task<Void, Never>?
    private var scanTimer: Task<Void, Never>?
    private var statusPoll: Task<Void, Never>?
    private var wantedScan = false
    private var usedConnectedLookup = false
    // Stored key: renaming it forgets the board an installed app last used.
    private static let lastBoardKey = "lastVerifiedCardputer"

    private static func uuid(_ suffix: String) -> CBUUID {
        CBUUID(string: "6E400001-A9E8-4B1B-9C39-6D6F8A3C" + suffix)
    }
    private static var service: CBUUID { uuid("0000") }
    private static var commandID: CBUUID { uuid("0001") }
    private static var replyID: CBUUID { uuid("0002") }
    private static var statusID: CBUUID { uuid("0003") }
    private static var netID: CBUUID { uuid("0005") }

    override init() {
        super.init()
    }

    func find() {
        guard board == nil else { return }
        wantedScan = true
        usedConnectedLookup = false
        if central == nil {
            central = CBCentralManager(delegate: self, queue: nil)
        } else {
            scanIfReady()
        }
    }

    private func scanIfReady() {
        guard wantedScan, board == nil else { return }
        guard central.state == .poweredOn else {
            label = String(localized: "Turn on Bluetooth")
            return
        }
        if !usedConnectedLookup {
            usedConnectedLookup = true
            let last = UserDefaults.standard.string(forKey: Self.lastBoardKey)
            let known = central.retrieveConnectedPeripherals(withServices: [Self.service])
            // Only boards that offer the AdvLink service are listed; the one used last goes first.
            if let target = known.first(where: { $0.identifier.uuidString == last }) ?? known.first {
                connectBoard(target, labelName: target.name ?? String(localized: "ESP32 board"))
                return
            }
        }
        label = String(localized: "Looking for the board over Bluetooth")
        central.scanForPeripherals(withServices: [Self.service])
        scanTimer?.cancel()
        scanTimer = Task {
            try? await Task.sleep(for: .seconds(12))
            guard !Task.isCancelled, board == nil else { return }
            central.stopScan()
            label = String(localized: "No board found. Check its power and firmware.")
        }
    }

    func disconnect() {
        wantedScan = false
        central?.stopScan()
        scanTimer?.cancel()
        if let board { central.cancelPeripheralConnection(board) }
        reset(String(localized: "No board"))
    }

    /// `message` is for the screen; a command still waiting for its answer ends with an English error (it goes to Muse).
    private func reset(_ message: String) {
        finish(throwing: ProbeError("The connection to the ESP32 board ended before it answered."))
        statusPoll?.cancel()
        board = nil; cmd = nil; reply = nil; status = nil; net = nil
        paired = false; hid = false; label = message
    }

    func send(_ body: String) async throws {
        guard paired, hid, let board, let cmd else { throw ProbeError("Connect the ESP32 board as the iPhone's Bluetooth input.") }
        guard current == nil else { throw ProbeError("Still waiting for the answer to the previous input.") }
        let id = nextID
        nextID = nextID == UInt32.max ? 1 : nextID + 1
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                if Task.isCancelled { continuation.resume(throwing: CancellationError()); return }
                current = (id, continuation)
                busy = true
                timeout = Task {
                    try? await Task.sleep(for: .milliseconds(Int(Self.allowance(for: body) * 1000)))
                    guard !Task.isCancelled, current?.0 == id else { return }
                    finish(throwing: ProbeError("No answer from the ESP32 board. The input is not sent again automatically."))
                }
                board.writeValue(ProbeLogic.command(id, body), for: cmd, type: .withResponse)
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                if self?.current?.0 == id { self?.finish(throwing: CancellationError()) }
            }
        }
    }

    /// How long the board may take: it answers after the stroke or the typing is done (8 ms per report, 16 ms per character).
    static func allowance(for body: String) -> Double {
        let parts = body.split(separator: " ")
        switch parts.first {
        case "move", "flick":
            let longest = parts.dropFirst().prefix(2).compactMap { Int($0) }.map(abs).max() ?? 0
            return 5 + Double(longest) / 10 * 0.012
        case "type": return 5 + 0.1 * Double(body.count)
        default: return 5
        }
    }

    private func finish(throwing error: Error? = nil) {
        guard let (_, continuation) = current else { return }
        current = nil; busy = false; timeout?.cancel(); timeout = nil
        if let error { continuation.resume(throwing: error) } else { continuation.resume() }
    }

    private func updateStatus(_ value: Data) {
        guard let json = (try? JSONSerialization.jsonObject(with: value)) as? [String: Any],
              let hidState = json["hid"] as? String else { return }
        if hid && hidState != "ok" {
            // A late acknowledgement must not resume a partly executed gesture after reconnection.
            finish(throwing: ProbeError("The ESP32 board's Bluetooth input was lost."))
        }
        hid = hidState == "ok"
        if let kind = json["board"] as? String, !boardName.contains(kind) { boardName += " (\(kind))" }
        if paired { label = hid ? String(localized: "Connected — \(boardName)") : String(localized: "Connected. Pair the Bluetooth mouse on the iPhone — \(boardName)") }
    }
}

extension AdvLink: @preconcurrency CBCentralManagerDelegate, @preconcurrency CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn, board != nil { reset(String(localized: "Bluetooth was disconnected")) }
        scanIfReady()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        // The scan asks only for the AdvLink service, so whatever answers runs the MuseDive firmware, whatever the
        // board and its name; the name is only shown.
        guard wantedScan, board == nil else { return }
        connectBoard(peripheral, labelName: name.isEmpty ? String(localized: "ESP32 board") : name)
    }

    private func connectBoard(_ peripheral: CBPeripheral, labelName: String) {
        central.stopScan()
        scanTimer?.cancel()
        board = peripheral; peripheral.delegate = self
        label = String(localized: "Connecting to \(labelName)")
        boardName = labelName
        central.connect(peripheral)
        scanTimer = Task {
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled, board === peripheral, !paired else { return }
            central.cancelPeripheralConnection(peripheral)
            reset(String(localized: "Connecting to the board timed out"))
            usedConnectedLookup = false; scanIfReady()
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === board else { return }
        peripheral.discoverServices([Self.service])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if peripheral === board { reset(String(localized: "Could not connect to the board")); usedConnectedLookup = false; scanIfReady() }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if peripheral === board { reset(String(localized: "The board disconnected")); usedConnectedLookup = false; scanIfReady() }
    }

    private func fail(_ peripheral: CBPeripheral, _ message: String) {
        central.cancelPeripheralConnection(peripheral)
        reset(message)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === board else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.service }) else {
            fail(peripheral, String(localized: "The board does not offer the MuseDive service")); return
        }
        peripheral.discoverCharacteristics([Self.commandID, Self.replyID, Self.statusID, Self.netID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === board else { return }
        if error != nil { fail(peripheral, String(localized: "Cannot read the board's link settings")); return }
        for item in service.characteristics ?? [] {
            switch item.uuid {
            case Self.commandID: cmd = item
            case Self.replyID: reply = item
            case Self.statusID: status = item
            case Self.netID: net = item
            default: break
            }
        }
        guard cmd != nil, let reply, let status, net != nil else {
            fail(peripheral, String(localized: "This board's firmware is not supported")); return
        }
        peripheral.setNotifyValue(true, for: reply)
        peripheral.setNotifyValue(true, for: status)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === board else { return }
        if error != nil { fail(peripheral, String(localized: "Pair the board again")); return }
        if reply?.isNotifying == true, status?.isNotifying == true, let net, !paired {
            // Reading the encrypted characteristic requests normal system pairing.
            peripheral.readValue(for: net)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === board else { return }
        if let error {
            if characteristic.uuid == Self.netID {
                fail(peripheral, String(localized: "Cannot pair: \(error.localizedDescription)"))
            }
            return
        }
        guard let data = characteristic.value else { return }
        switch characteristic.uuid {
        case Self.netID:
            scanTimer?.cancel()
            UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: Self.lastBoardKey)
            paired = true
            label = hid ? String(localized: "Connected — \(boardName)") : String(localized: "Connect the Bluetooth mouse — \(boardName)")
            if let status { peripheral.readValue(for: status) }
            statusPoll?.cancel()
            statusPoll = Task {
                while !Task.isCancelled, paired {
                    try? await Task.sleep(for: .seconds(2))
                    guard !Task.isCancelled, let status else { return }
                    board?.readValue(for: status)
                }
            }
        case Self.statusID:
            updateStatus(data)
        case Self.replyID:
            guard let text = String(data: data, encoding: .utf8) else { return }
            guard let parsed = ProbeLogic.parse(text) else {
                if let message = BoardLine.message(from: text) { onBoard?(message) }
                return
            }
            switch parsed {
            case .accepted(let id) where current?.0 == id: finish()
            case .rejected(let id, let why) where current?.0 == id: finish(throwing: ProbeError(why))
            default: break
            }
        default: break
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if peripheral === board, characteristic.uuid == Self.commandID, let error { finish(throwing: error) }
    }
}

extension AdvLink: PilotHands {}
