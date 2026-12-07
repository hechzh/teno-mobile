import Foundation
import CoreBluetooth
import CryptoKit
import Security
import AVFoundation
import JwdVtrSDK

/// CoreBluetooth belongs to the host. Vendor callbacks only describe acknowledged hardware state.
@MainActor final class JwdRecorder: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate,
    JWDBleConnectDelegate, JWDAuthDelegate, JWDRecordStateDelegate, JWDBatteryDelegate, JWDFileMgrDelegate, JWDDeviceInfoDelegate, RecorderOwnershipPort {
    static let service = CBUUID(string: "001120A0-2233-4455-6677-889912345678")
    static let characteristics = ["001120A1-2233-4455-6677-889912345678",
        "001120A2-2233-4455-6677-889912345678", "001120A3-2233-4455-6677-889912345678"].map(CBUUID.init(string:))
    private let store: NativeStore, api: SessionTransport
    private let saved: (String) -> Void
    private let sdk: JWDClient
    private let linkIsConnected: (CBPeripheral?) -> Bool
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var discovered: [String: CBPeripheral] = [:]
    private var candidates: [String: JSONObject] = [:]
    private var probeOnly = false
    private var automatic = false, autoProbing = false
    private var autoQueue: [String] = [], autoTried = Set<String>()
    private var preferred = ""
    private var explicitlySelectedHardware = ""
    private var restoreCode: (id: String, scope: String, key: String)?
    private var disconnectReason = ""
    private var scanTimer: Task<Void,Never>?
    private var requestGeneration = 0
    private var autoReconnectPaused = false
    private var silentDirectScope: String?
    private var silentScan = false
    private var requiresUserKey = Set<String>()
    private var identityRead: Task<Void,Never>?
    private var deadline: Task<Void,Never>?
    private var commands: [() -> Void] = []
    private var commandTask: Task<Void,Never>?
    private var connectionGeneration = 0
    lazy var ownership: RecorderOwnership = { let value = RecorderOwnership(store:store,api:api); value.port = self; return value }()
    private var ownershipListing = false, ownershipReading = false, ownershipReconnectPending = false, ownershipSeeking = false
    private var ownershipAuthRejected = false
    private var ownershipEntries: [String] = []
    private var listingDirectory = ""
    private var retryDirectory: String?
    private(set) var authorized = false, busy = false, receiving = false
    private(set) var identifier = "", name = "", battery = "Not received"
    private var firmwareVersion = ""
    private(set) var status = "Connect your recorder to get started.", phase = "idle", recordName = "", lastDraft = ""
    private var recordStarted: TimeInterval?, accumulated: Int64 = 0
    private var startFolder = "", syncFolder = ""
    private var waiting = ""
    private var recordStateKnown = false
    private var directories: [String] = [], files: [JSONObject] = [], transferQueue: [JSONObject] = []
    private var transfer: JSONObject?, transferFile: URL?, transferHandle: FileHandle?
    private var transferOwner = ""
    private var transferGeneration = 0
    private var verifyingTransfer = false
    private var syncFailed = false
    private var deletingFile: String?
    private var cleanupFailed = false, cleanupBlocked = false
    private let cleanupFailureStatus = "Could not remove some recorder files"
    private var expected: Int64 = 0, received: Int64 = 0
    private var checkpoint: RecorderSyncTask?
    private var checkpointRoot: URL?
    private var requestedOffset: Int64 = 0, wireCursor: Int64 = 0
    private var sawEnd = false, inventoryCRC: String?
    private var recoveryStage = ""
    private var deferredUntil: Date?
    private var recoveryWake: Task<Void,Never>?
    private var pendingFiles: [String: RecorderSyncTask] = [:]
    private var savedFileNames = Set<String>()
    private var cacheOwner = "", cacheDevice = ""

    private func loadTasks() {
        let owner = store.scope
        guard owner != cacheOwner || identifier != cacheDevice else { return }
        pendingFiles.removeAll(); savedFileNames.removeAll(); recoveryStage = ""
        cacheOwner = owner; cacheDevice = identifier
        guard store.state().signedIn, !identifier.isEmpty, let root = try? store.directory() else { return }
        let pending = RecorderSyncTask.pending(root,device:identifier)
        if !pending.isEmpty { savedFileNames = store.savedRecorderNames(identifier) }
        for task in pending {
            if savedFileNames.contains(task.name) {
                let entry: JSONObject = ["dir":task.directory,"name":task.name,"duration":task.duration]
                if store.hasRecorderSync(identifier,entry,owner:owner) { task.remove(root) }
            } else { remember(task,root) }
        }
        if !connected, !autoReconnectPaused, let first = pendingFiles.values.first(where:{ !$0.skipped }) {
            recoveryStage = "waiting_device"; received = first.stored(root); expected = first.total
        }
    }
    private func remember(_ task: RecorderSyncTask, _ root: URL) {
        pendingFiles[task.metadata(root).path] = task
    }
    private func wakeRecovery(after delay: TimeInterval) {
        recoveryWake?.cancel()
        let scope = store.scope, card = identifier
        recoveryWake = Task {
            try? await Task.sleep(nanoseconds:UInt64(max(1,delay) * 1_000_000_000))
            guard !Task.isCancelled, scope == store.scope, card == identifier, !autoReconnectPaused,
                  store.state().signedIn, !ownership.running, !active, !busy else { return }
            if connected && authorized && recordStateKnown { beginSync() }
            else if !connected { try? await command(.reconnectRemembered,id:"",name:"") }
        }
    }
    var connected: Bool { linkIsConnected(peripheral) }
    var active: Bool { ["starting","recording","paused","stopping","saving","interrupted"].contains(phase) }
    var elapsed: Int64 { accumulated + (recordStarted.map { Int64((ProcessInfo.processInfo.systemUptime - $0) * 1000) } ?? 0) }
    var localId: String { recordName.isEmpty ? lastDraft : "jwd:" + identifier + "|" + recordName }
    init(store: NativeStore, api: SessionTransport, sdk: JWDClient = .sharedInstance(),
         linkIsConnected: @escaping (CBPeripheral?) -> Bool = { $0?.state == .connected }, saved: @escaping (String) -> Void) {
        self.store = store; self.api = api; self.sdk = sdk; self.linkIsConnected = linkIsConnected
        self.saved = saved; super.init()
        JWDClient.setDebugMode(false)
        sdk.holdBLEFileEndUntilAcknowledged()
        sdk.bleConnectDelegate = self; sdk.authDelegate = self; sdk.recordStateDelegate = self
        sdk.batteryDelegate = self; sdk.fileMgrDelegate = self; sdk.deviceInfoDelegate = self
        identifier = store.recorderId; name = store.recorderName
        if store.preferences.bool(forKey: "recorder.bluetooth_enabled") && CBManager.authorization == .allowedAlways { initializeBluetooth() }
    }
    private func initializeBluetooth() {
        guard central == nil else { return }
        store.preferences.set(true, forKey: "recorder.bluetooth_enabled")
        central = CBCentralManager(delegate: self, queue: .main,
            options: [CBCentralManagerOptionRestoreIdentifierKey: "com.teno.recorder", CBCentralManagerOptionShowPowerAlertKey: false])
    }
    private func timeout(_ message: String, seconds: UInt64 = 20, disconnect: Bool = false) {
        deadline?.cancel()
        deadline = Task {
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            if ownership.running { ownershipReconnectPending = false; ownership.fail(message); return }
            if waiting == "connection_key" { ownership.connectionAttempt() }
            waiting = ""; busy = false; status = message
            if disconnect { disconnectReason = message }
            if phase == "starting" || phase == "stopping" { phase = "interrupted" }
            if receiving || phase == "saving" { syncFailed = true; discardTransfer(); phase = "idle" }
            if disconnect, let peripheral {
                central.cancelPeripheralConnection(peripheral)
                // Cancelling a pending CoreBluetooth connection can finish without a delegate callback.
                if silentDirectScope != nil { disconnected(peripheral,error:nil) }
            }
        }
    }
    private func send(_ work: @escaping () -> Void) {
        commands.append(work)
        guard commandTask == nil else { return }
        let generation = connectionGeneration
        commandTask = Task {
            defer { if generation == connectionGeneration { commandTask = nil } }
            while !Task.isCancelled, !commands.isEmpty, connected, generation == connectionGeneration {
                let command = commands.removeFirst(); command()
                try? await Task.sleep(nanoseconds: 850_000_000)
            }
        }
    }
    func command(_ requestedAction: DeviceAction, id: String, name: String) async throws {
        let silent = requestedAction == .discoverSilently
        let reconnectRemembered = requestedAction == .reconnectRemembered
        let action: DeviceAction = (reconnectRemembered || silent) ? .connect : requestedAction
        if requestedAction == .sync, !busy, store.state().signedIn, let root = try? store.directory() {
            loadTasks()
            for var pending in Array(pendingFiles.values) where !pending.skipped {
                pending.retryAfter = .distantPast
                try pending.save(root); remember(pending,root)
            }
        }
        let remembered = store.recorderId
        let scope = store.scope
        if silent || reconnectRemembered {
            guard CBManager.authorization == .allowedAlways, silent || UUID(uuidString: remembered) != nil,
                  !autoReconnectPaused, peripheral == nil, !busy,
                  !receiving, !verifyingTransfer, (!active || phase == "interrupted"),
                  central?.isScanning != true, !ownership.running, !ownership.requesting,
                  !requiresUserKey.contains(remembered), !store.removedRecorders.contains(remembered) else { return }
        }
        if action != .disconnect && action != .stop && action != .cancelTransfer {
            guard store.state().signedIn else { throw RuntimeFailure("SIGN_IN", "Sign in to connect your recorder.") }
        }
        if action == .disconnect || action == .unpair {
            recoveryWake?.cancel(); recoveryStage = ""
            let unpair = action == .unpair
            if unpair && (busy || active && phase != "interrupted" || ownership.running) {
                throw RuntimeFailure("DEVICE_BUSY", "Finish recording and syncing before removing this recorder.")
            }
            autoReconnectPaused = true
            restoreCode = nil; ownership.cancel(); ownershipReconnectPending = false; ownershipSeeking = false
            requestGeneration += 1; cancelAutomatic(); central?.stopScan()
            if let device = peripheral {
                central?.cancelPeripheralConnection(device); disconnected(device,error:nil)
            } else {
                deadline?.cancel(); commands.removeAll(); connectionGeneration += 1; commandTask?.cancel(); commandTask = nil; busy = false; authorized = false
            }
            battery = "Not received"; firmwareVersion = ""; syncFailed = false; cleanupFailed = false
            if unpair {
                store.removeLocalRecorder()
                identifier = ""; self.name = ""; phase = "idle"; status = "Recorder removed"
                candidates.removeAll(); discovered.removeAll(); files.removeAll()
            } else if !active { status = "Disconnected" }
            return
        }
        let generation = requestGeneration
        initializeBluetooth()
        let until = Date().addingTimeInterval(30)
        while central.state == .unknown || central.state == .resetting {
            guard generation == requestGeneration else { return }
            guard Date() < until else { throw RuntimeFailure("BLUETOOTH", "Bluetooth is not ready. Allow access and try again.") }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        guard generation == requestGeneration, scope == store.scope, store.state().signedIn else { return }
        if silent || reconnectRemembered {
            guard central.state == .poweredOn, peripheral == nil, !busy, !central.isScanning,
                  !autoReconnectPaused, store.recorderId == remembered, !ownership.running else { return }
        }
        if action == .scan || action == .compatibilityScan {
            guard central.state == .poweredOn else { throw RuntimeFailure("BLUETOOTH", "Turn on Bluetooth and allow Teno access in iOS Settings.") }
            guard !connected && !busy else { throw RuntimeFailure("DEVICE_BUSY", "Finish the current device operation first.") }
            autoReconnectPaused = false
            beginDiscovery(silent:false)
            return
        }
        if action == .probe || action == .connect {
            guard central.state == .poweredOn else { throw RuntimeFailure("BLUETOOTH", "Turn on Bluetooth and allow Teno access in iOS Settings.") }
            guard !connected && !busy else { throw RuntimeFailure("DEVICE_BUSY", "Disconnect the current recorder first.") }
            let selected = reconnectRemembered || silent || id.isEmpty ? remembered : id
            var found = silent ? nil : discovered[selected]
            if found == nil, let uuid = UUID(uuidString: selected) { found = central.retrievePeripherals(withIdentifiers: [uuid]).first }
            if silent && found == nil { beginDiscovery(silent:true); return }
            if reconnectRemembered && found == nil { return }
            guard let device = found else { throw RuntimeFailure("DEVICE_NOT_FOUND", "Scan for your recorder again.") }
            cancelAutomatic()
            if silent { silentDirectScope = scope }
            if !reconnectRemembered && !silent { autoReconnectPaused = false }
            if action == .connect, !id.isEmpty, candidates[id]?["gatt_status"] as? String == "verified", !ownership.running,
               !store.selectedRecorder.isEmpty && explicitlySelectedHardware.isEmpty { store.selectRecorder("") }
            disconnectReason = ""
            ownership.connectionAttempt(); central.stopScan(); peripheral = device; identifier = selected
            self.name = reconnectRemembered || silent ? store.recorderName : name.isEmpty ? device.name ?? "Recorder" : name
            battery = "Not received"; firmwareVersion = ""; syncFailed = false; cleanupFailed = false
            probeOnly = action == .probe; busy = true; authorized = false; status = "Checking recorder service"
            central.connect(device); timeout("Connection timed out. Check your recorder and try again.", disconnect: true); return
        }
        guard authorized, !ownership.blocked else { throw RuntimeFailure("DEVICE_DISCONNECTED", "Connect your recorder first.") }
        if action == .cancelTransfer { return } // Compatibility with older Flutter bridges.
        guard !busy else { throw RuntimeFailure("DEVICE_BUSY", "Wait for the recorder to respond.") }
        switch action {
        case .refresh:
            send { self.sdk.getBattery() }
            if phase != "paused" { send { self.sdk.getRecordStatus() } }
            send { self.sdk.getFwVersion() }
        case .start:
            guard recordStateKnown else { throw RuntimeFailure("DEVICE_STATE", "Reconnect and wait for the recorder status before starting.") }
            guard !active else { throw RuntimeFailure("RECORDING_ACTIVE", "Check the existing recording before starting another.") }
            waiting = "start"; busy = true; phase = "starting"; lastDraft = ""; recordName = ""
            startFolder = store.workspaceFolder
            status = "Waiting for the recorder to start"; send { self.sdk.startRecord() }
            timeout("Start was not confirmed. Check the recorder before trying again.")
        case .pause:
            guard phase == "recording" else { return }
            busy = true; waiting = "pause"; send { self.sdk.pauseRecord() }; timeout("Pause was not confirmed. Check the recorder.")
        case .resume:
            guard phase == "paused" else { return }
            busy = true; waiting = "resume"; send { self.sdk.resumeRecord() }; timeout("Resume was not confirmed. Check the recorder.")
        case .stop:
            guard active else { return }
            busy = true; waiting = "stop"; phase = "stopping"; status = "Waiting for the recorder to stop"
            send { self.sdk.stopRecord() }; timeout("Stop was not confirmed. The recorder may still be recording.")
        case .sync:
            guard recordStateKnown, !active else { throw RuntimeFailure("SYNC", "Wait for the recorder to stop before syncing.") }
            autoReconnectPaused = false
            beginSync(folder:store.workspaceFolder)
        default: break
        }
    }
    private func cancelAutomatic() {
        automatic = false; autoProbing = false
        silentScan = false; silentDirectScope = nil
        autoQueue.removeAll(); scanTimer?.cancel()
    }
    private func beginDiscovery(silent: Bool) {
        cancelAutomatic()
        automatic = true; silentScan = silent; preferred = store.recorderId
        candidates.removeAll(); discovered.removeAll(); autoTried.removeAll()
        restoreCode = nil; disconnectReason = ""
        central.scanForPeripherals(withServices:nil,options:[CBCentralManagerScanOptionAllowDuplicatesKey:false])
        status = silent ? "Disconnected" : "Searching for your JWD recorder"
        let owner = store.scope
        scanTimer = Task {
            try? await Task.sleep(nanoseconds:15_000_000_000)
            guard !Task.isCancelled else { return }
            guard store.state().signedIn, store.scope == owner else { cancelAccountConnection(); return }
            selectAutomatic()
        }
    }
    func cancelAccountConnection() {
        recoveryWake?.cancel(); recoveryStage = ""; pendingFiles.removeAll(); savedFileNames.removeAll(); cacheOwner = ""
        ownership.cancel(); ownershipReconnectPending = false; ownershipSeeking = false
        requestGeneration += 1; connectionGeneration += 1
        cancelAutomatic(); central?.stopScan(); deadline?.cancel(); identityRead?.cancel()
        discardTransfer(); transferQueue.removeAll(); phase = "idle"
        commands.removeAll(); commandTask?.cancel(); commandTask = nil
        if let device = peripheral { central?.cancelPeripheralConnection(device) }
        peripheral = nil; authorized = false; busy = false; waiting = ""
        autoReconnectPaused = false; requiresUserKey.removeAll(); battery = "Not received"; firmwareVersion = ""; syncFailed = false; cleanupFailed = false
        discovered.removeAll(); candidates.removeAll(); disconnectReason = ""; explicitlySelectedHardware = ""; restoreCode = nil
        status = "Sign in to connect your recorder."
    }
    private func selectAutomatic() {
        guard store.state().signedIn, automatic, !autoProbing, !busy else { return }
        central.stopScan(); scanTimer?.cancel()
        autoQueue = Self.connectionOrder(Array(candidates.values), previous:preferred)
        if silentScan || (!ownership.running && explicitlySelectedHardware.isEmpty) {
            let excluded = store.removedRecorders.union(silentScan ? requiresUserKey : [])
            autoQueue = Self.automaticTargets(autoQueue, remembered:preferred, excluding:excluded)
        } else if autoQueue.isEmpty, !preferred.isEmpty, let id = UUID(uuidString: preferred),
           let device = central.retrievePeripherals(withIdentifiers: [id]).first {
            discovered[preferred] = device; autoQueue = [preferred]
        }
        nextAutomaticProbe()
    }
    static func automaticTargets(_ ordered: [String], remembered: String, excluding: Set<String>) -> [String] {
        let eligible = ordered.filter { !excluding.contains($0) }
        if !remembered.isEmpty { return eligible.contains(remembered) ? [remembered] : [] }
        return eligible.count == 1 ? eligible : []
    }
    private func nextAutomaticProbe() {
        guard store.state().signedIn, automatic else { return }
        while !autoQueue.isEmpty {
            let id = autoQueue.removeFirst()
            guard autoTried.insert(id).inserted, let device = discovered[id] else { continue }
            disconnectReason = ""
            ownership.connectionAttempt(); autoProbing = true; probeOnly = true; busy = true; authorized = false
            peripheral = device; identifier = id
            let advertisedName = string(candidates[id]?["name"])
            name = advertisedName.isEmpty ? device.name ?? (id == store.recorderId ? store.recorderName : "JWD recorder") : advertisedName
            status = "Verifying recorder protocol"
            central.connect(device)
            timeout("Connection timed out. Wake your recorder and try again.", disconnect: true)
            return
        }
        automatic = false; busy = false
        if silentScan { silentScan = false; status = "Disconnected"; return }
        if !disconnectReason.isEmpty { status = disconnectReason }
        else if candidates.isEmpty { status = "No JWD recorder found. Wake your recorder and try again." }
        else { status = "Nearby devices found. Check the recorder service." }
    }
    static func candidateName(_ value: String) -> Bool {
        let name = value.uppercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["VTR","PKT","N10","HV0","HQ","H10","H11","KIOLO","DEX_"].contains { name.hasPrefix($0) }
    }
    static func connectionOrder(_ values: [JSONObject], previous: String) -> [String] {
        let eligible = values.filter { row in
            string(row["gatt_status"]) != "unsupported" &&
                (string(row["address"]) == previous || row["jwd"] as? Bool == true || row["name_match"] as? Bool == true)
        }
        return eligible.sorted {
            if string($0["address"]) == previous { return string($1["address"]) != previous }
            if string($1["address"]) == previous { return false }
            return ($0["rssi"] as? Int ?? -200) > ($1["rssi"] as? Int ?? -200)
        }.map { string($0["address"]) }
    }
    static func newDeviceCode() throws -> String {
        let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz".utf8)
        var result = [UInt8]()
        while result.count < 16 {
            var byte: UInt8 = 0
            guard SecRandomCopyBytes(kSecRandomDefault,1,&byte) == errSecSuccess else { throw RuntimeFailure("RANDOM", "The device code could not be generated. Try again.") }
            if byte < 248 { result.append(alphabet[Int(byte) % alphabet.count]) }
        }
        return String(bytes: result, encoding: .ascii)!
    }
    func bind(id: String, name: String, key: String, createNew: Bool) async throws {
        guard store.state().signedIn else { throw RuntimeFailure("SIGN_IN", "Sign in to connect your recorder.") }
        guard string(candidates[id]?["gatt_status"]) == "verified" else { throw RuntimeFailure("DEVICE_UNVERIFIED", "Check the recording service first.") }
        guard !createNew else { throw RuntimeFailure("DEVICE_CONFIRM","Confirm the connected recorder first.") }
        guard candidates[id]?["key_rejected"] as? Bool == true, key.range(of:"^[A-Za-z0-9]{16}$",options:.regularExpression) != nil else {
            throw RuntimeFailure("DEVICE_KEY","Enter a 16-character key using letters and numbers.")
        }
        restoreCode = (id,store.scope,key)
        do { try await command(.connect,id:id,name:name) } catch { restoreCode = nil; throw error }
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn {
            cancelAutomatic(); central.stopScan(); authorized = false; busy = false
            if phase == "saving" || receiving {
                syncFailed = false; discardTransfer(); phase = "idle"; recoveryStage = "waiting_device"
            } else if active { accumulated = elapsed; phase = "interrupted"; recordStarted = nil }
            status = central.state == .unauthorized ? "Allow Bluetooth access in iOS Settings." : "Turn on Bluetooth to connect your recorder."
        }
    }
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        guard let restored = (dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral])?.first else { return }
        guard store.state().signedIn, restored.identifier.uuidString == store.recorderId, !autoReconnectPaused else {
            central.cancelPeripheralConnection(restored); return
        }
        discovered[restored.identifier.uuidString] = restored; peripheral = restored
        identifier = restored.identifier.uuidString; name = restored.name ?? "Recorder"; probeOnly = false
        if restored.state == .connected { verify(restored) }
        else if restored.state == .connecting {
            busy = true; silentDirectScope = store.scope
            timeout("Connection timed out. Check your recorder and try again.",disconnect:true)
        } else { peripheral = nil }
    }
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard central.isScanning, store.state().signedIn else { return }
        let id = peripheral.identifier.uuidString
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name ?? ""
        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []) +
            (advertisementData[CBAdvertisementDataOverflowServiceUUIDsKey] as? [CBUUID] ?? [])
        let serviceMatch = services.contains(Self.service)
        let nameMatch = Self.candidateName(name) || Self.candidateName(peripheral.name ?? "")
        guard (advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue != false else { return }
        guard candidates.count < 40 || candidates[id] != nil || serviceMatch || nameMatch || id == preferred else { return }
        discovered[id] = peripheral
        var candidate = candidates[id] ?? ["gatt_status": "unknown"]
        candidate["jwd"] = serviceMatch || candidate["jwd"] as? Bool == true
        candidate["name_match"] = nameMatch || candidate["name_match"] as? Bool == true
        candidate["address"] = id
        if !name.isEmpty || candidate["name"] == nil { candidate["name"] = name }
        candidate["rssi"] = RSSI.intValue == 127 ? -200 : RSSI.intValue
        if requiresUserKey.contains(id) { candidate["key_rejected"] = true }
        candidate["has_key"] = !((try? store.deviceKey(id)) ?? "").isEmpty; candidates[id] = candidate
    }
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard store.state().signedIn, self.peripheral === peripheral, busy else { central.cancelPeripheralConnection(peripheral); return }; verify(peripheral)
    }
    private func verify(_ device: CBPeripheral) {
        peripheral = device; busy = true; authorized = false
        device.delegate = self; device.discoverServices([Self.service])
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard self.peripheral === peripheral, busy else { return }
        if error != nil { probeFailed(peripheral); return }
        guard let service = peripheral.services?.first(where: { $0.uuid == Self.service }) else { unsupported(peripheral); return }
        peripheral.discoverCharacteristics(Self.characteristics, for: service)
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard store.state().signedIn else { cancelAccountConnection(); return }
        guard self.peripheral === peripheral, busy else { return }
        if error != nil { probeFailed(peripheral); return }
        guard let chars = service.characteristics, Self.characteristics.allSatisfy({ id in chars.contains { $0.uuid == id } }) else { unsupported(peripheral); return }
        guard chars.contains(where: { $0.uuid == Self.characteristics[1] && (!$0.properties.intersection([.write,.writeWithoutResponse]).isEmpty) }),
              Self.characteristics.filter({ $0 != Self.characteristics[1] }).allSatisfy({ id in chars.contains { $0.uuid == id && $0.properties.contains(.notify) } }) else { unsupported(peripheral); return }
        let id = peripheral.identifier.uuidString
        var verified = candidates[id] ?? ["address":id]
        verified["name"] = name; verified["gatt_status"] = "verified"; verified.removeValue(forKey:"probe_error")
        verified["has_key"] = !((try? store.deviceKey(id)) ?? "").isEmpty; candidates[id] = verified
        silentDirectScope = nil
        if automatic && autoProbing {
            autoProbing = false; probeOnly = false
            status = "Connecting automatically"; sdk.onPeripheralConnected(peripheral)
        } else if probeOnly {
            deadline?.cancel(); busy = false; status = "Recording service verified. Connect using your device key."
            central.cancelPeripheralConnection(peripheral)
        } else { sdk.onPeripheralConnected(peripheral) }
    }
    private func unsupported(_ device: CBPeripheral) {
        candidates[device.identifier.uuidString]?["gatt_status"] = "unsupported"
        deadline?.cancel(); busy = false; status = "This device does not expose the required recording service."
        disconnectReason = status
        central.cancelPeripheralConnection(device)
    }
    private func probeFailed(_ device: CBPeripheral) {
        deadline?.cancel(); busy = false
        disconnectReason = "Could not read recorder services. Try again."
        status = disconnectReason
        candidates[device.identifier.uuidString]?["gatt_status"] = "failed"
        candidates[device.identifier.uuidString]?["probe_error"] = status
        central.cancelPeripheralConnection(device)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard self.peripheral === peripheral else { return }
        disconnectReason = "Connection timed out. Wake your recorder and try again."
        candidates[peripheral.identifier.uuidString]?["gatt_status"] = "failed"
        disconnected(peripheral,error:error)
    }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) { disconnected(peripheral,error:error) }
    private func disconnected(_ device: CBPeripheral,error: Error?) {
        guard peripheral?.identifier == device.identifier else { return }
        let continueSelection = automatic && autoProbing
        let retryDiscovery = silentDirectScope == store.scope && store.state().signedIn
            && store.recorderId == device.identifier.uuidString && !autoReconnectPaused && central.state == .poweredOn
        silentDirectScope = nil
        identityRead?.cancel()
        if ["identity_consent","confirm_identity"].contains(waiting) && disconnectReason.isEmpty {
            disconnectReason = "Recorder disconnected before its hardware ID was verified."
        }
        candidates[identifier]?.removeValue(forKey:"compat_token")
        candidates[identifier]?.removeValue(forKey:"identity_timeout")
        candidates[identifier]?.removeValue(forKey:"operation_compat")
        restoreCode = nil
        if !ownership.running { ownership.connectionAttempt() }
        autoProbing = false; waiting = ""
        device.delegate = nil
        sdk.onPeripheralDisconnected(device,error:error); connectionGeneration += 1; commands.removeAll(); commandTask?.cancel(); commandTask = nil
        deadline?.cancel(); authorized = false; busy = false; recordStateKnown = false; peripheral = nil
        battery = "Not received"; firmwareVersion = ""
        if phase == "saving" {
            if !autoReconnectPaused, var item = checkpoint, let root = checkpointRoot {
                try? item.retry(root,fresh:false); remember(item,root)
            }
            syncFailed = false; recordStarted = nil; phase = "idle"
            recoveryStage = autoReconnectPaused ? "" : "waiting_device"
            status = "Waiting for recorder"
        } else if active { accumulated = elapsed; recordStarted = nil; phase = "interrupted"; status = "Connection interrupted. The recorder may still be recording." }
        else if !disconnectReason.isEmpty { status = disconnectReason }
        else if !probeOnly { status = "Recorder disconnected" }
        discardTransfer()
        cleanupBlocked = false
        ownershipListing = false; ownershipReading = false
        if ownershipSeeking {
            ownershipSeeking = false; startOwnershipScan()
        } else if ownershipReconnectPending {
            ownershipReconnectPending = false; reconnectOwnership(device)
        } else if retryDiscovery { beginDiscovery(silent:true) }
        else if continueSelection { nextAutomaticProbe() }
        else if (ownership.running || ownership.requesting) && !ownershipAuthRejected { ownership.fail("Recorder disconnected. Continue the pending operation.") }
        else if disconnectReason.isEmpty, candidates[identifier]?["key_rejected"] as? Bool == true { status = "Device key was rejected. Use the original key; the recorder was not reset." }
        ownershipAuthRejected = false
        if !autoReconnectPaused, pendingFiles.values.contains(where:{ !$0.skipped }), !ownership.running {
            recoveryStage = "waiting_device"; wakeRecovery(after:2)
        }
    }
    func onBleConnected(_ peripheral: CBPeripheral) {
        // Some vendor versions report readiness before the second CCCD completes.
        let generation = connectionGeneration
        Task {
            for _ in 0..<40 {
                guard generation == connectionGeneration, store.state().signedIn, self.peripheral === peripheral, connected else { return }
                let notifications = peripheral.services?.flatMap { $0.characteristics ?? [] }.filter { $0.uuid == Self.characteristics[0] || $0.uuid == Self.characteristics[2] } ?? []
                if notifications.count == 2 && notifications.allSatisfy({ $0.isNotifying }) {
                    if !waiting.isEmpty || authorized { return }
                    if ownership.running { readIdentity(afterAuth:false); return }
                    let target = explicitlySelectedHardware
                    let cachedTarget = string(store.recorderIdentity(identifier)["hardware_id"])
                    if !target.isEmpty && !cachedTarget.isEmpty && target != cachedTarget {
                        ownershipSeek(); return
                    }
                    // A stored cloud selection cannot identify an unmapped nearby device.
                    if automatic && !target.isEmpty && cachedTarget.isEmpty {
                        autoProbing = true; disconnectReason = "Select the nearby recorder to connect."; central.cancelPeripheralConnection(peripheral); return
                    }
                    let original = restoreCode
                    restoreCode = nil; waiting = "connection_key"; busy = true
                    candidates[identifier]?["key_rejected"] = false
                    timeout("Connect to the internet to restore recorder authorization.",seconds:20,disconnect:true)
                    do {
                        let key = original?.scope == store.scope && original?.id == identifier ? original?.key ?? "" : ""
                        try ownership.connectWithKey(id:identifier,name:name,original:key,selected:target)
                    } catch { ownership.fail(error.localizedDescription) }
                    return
                }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }
            guard generation == connectionGeneration, self.peripheral === peripheral, connected else { return }
            status = "Recorder notifications are unavailable."; disconnectReason = status; central.cancelPeripheralConnection(peripheral)
        }
    }
    func onBleDisConnected(_ peripheral: CBPeripheral) {}
    func registerConnected() throws {
        guard store.state().signedIn, authorized, connected, !busy, !active, !receiving, recordStateKnown,
              ownership.state == "authorized", !ownership.running, !ownership.requesting else {
            throw RuntimeFailure("RECORDER_BUSY","Finish recording and syncing before registering this recorder.")
        }
        readIdentity(afterAuth:false,registration:true)
    }
    private func readIdentity(afterAuth: Bool, registration: Bool = false) {
        identityRead?.cancel(); deadline?.cancel()
        let phase = registration ? "registration_identity" : (afterAuth ? "confirm_identity" : "identity")
        let generation = connectionGeneration, scope = store.scope
        waiting = phase; busy = true; status = "Reading recorder identity"
        identityRead = Task {
            // The vendor sample settles for one second after notification setup before its first write.
            for delay: UInt64 in [1,3,4] {
                try? await Task.sleep(nanoseconds:delay * 1_000_000_000)
                guard !Task.isCancelled, generation == connectionGeneration, scope == store.scope,
                      connected, store.state().signedIn, waiting == phase else { return }
                send { if self.waiting == phase { self.sdk.getDeviceMac() } }
            }
            try? await Task.sleep(nanoseconds:4_000_000_000)
            guard !Task.isCancelled, generation == connectionGeneration, scope == store.scope,
                  connected, waiting == phase else { return }
            if registration {
                busy = false; waiting = ""; status = "This recorder did not return a hardware ID. Recording and syncing are still available."; return
            }
            if afterAuth {
                ownership.fail("The recorder did not return its hardware ID after authorization."); return
            }
            waiting = "identity_consent"; busy = false; cancelAutomatic()
            status = "The recorder connected, but did not return its hardware ID. Check the physical recorder before authorizing it."
            candidates[identifier]?["identity_timeout"] = true
            candidates[identifier]?["operation_compat"] = ownership.running
            candidates[identifier]?["compat_token"] = UUID().uuidString
        }
    }
    func selectOwnedRecorder(_ hardware: String) {
        explicitlySelectedHardware = hardware; store.selectRecorder(hardware)
    }
    func confirmPairing(_ args: JSONObject) throws {
        guard store.state().signedIn, connected, !authorized, !busy, waiting == "identity_consent",
              args["confirm"] as? Bool == true, string(args["address"]) == identifier,
              let token = candidates[identifier]?["compat_token"] as? String, token == string(args["compat_token"]),
              candidates[identifier]?["gatt_status"] as? String == "verified" else {
            throw RuntimeFailure("RECORDER_CONFIRM","Confirm the connected recorder first.")
        }
        let selectedHardware = string(args["selected_hardware_id"])
        guard selectedHardware.isEmpty || selectedHardware == explicitlySelectedHardware else {
            throw RuntimeFailure("RECORDER_IDENTITY","Recorder identity could not be verified.")
        }
        candidates[identifier]?.removeValue(forKey:"compat_token")
        candidates[identifier]?.removeValue(forKey:"identity_timeout")
        waiting = "pairing"; busy = true
        do { try ownership.confirmOperationPeripheral(id:identifier,name:name,selectedHardware:selectedHardware) }
        catch { ownership.fail(error.localizedDescription); throw error }
    }
    func ownershipReadIdentity() { readIdentity(afterAuth:true) }
    func onBleError(_ errorCode: Int32) { status = "Recorder connection error (\(errorCode))."; busy = false }
    func onAuthSuccess() {
        guard store.state().signedIn, waiting == "auth", connected else { return }
        deadline?.cancel(); waiting = ""; busy = false
        do { try ownership.accepted() } catch { ownership.fail(error.localizedDescription) }
    }
    func ownershipReady() {
        deadline?.cancel(); waiting = "state"; authorized = true; busy = true; recordStateKnown = false; status = "Checking recorder status"
        cancelAutomatic(); requiresUserKey.remove(identifier)
        explicitlySelectedHardware = ""
        candidates[identifier]?["key_rejected"] = false
        store.rememberRecorder(identifier,name)
        send { self.sdk.getRecordStatus() }; send { self.sdk.getBattery() }; send { self.sdk.syncTime() }; send { self.sdk.getFwVersion() }
        timeout("Recorder status did not arrive. Wake the recorder and reconnect.",disconnect:true)
    }
    func onAuthFailed() {
        guard store.state().signedIn, waiting == "auth", connected else { return }
        deadline?.cancel(); waiting = ""; busy = false; authorized = false; cancelAutomatic()
        candidates[identifier]?["key_rejected"] = true
        requiresUserKey.insert(identifier)
        ownershipAuthRejected = true
        do { try ownership.rejected() } catch { ownership.fail(error.localizedDescription) }
    }
    func onDeviceMac(_ mac: String) {
        guard store.state().signedIn, ["identity","confirm_identity","identity_consent","registration_identity"].contains(waiting), connected else { return }
        identityRead?.cancel(); deadline?.cancel(); waiting = ""; busy = false
        candidates[identifier]?.removeValue(forKey:"compat_token")
        candidates[identifier]?.removeValue(forKey:"identity_timeout")
        if authorized, ownership.state == "authorized", (try? RecorderOwnership.canonical(mac)) == nil {
            status = "This recorder did not return a hardware ID. Recording and syncing are still available."; return
        }
        do { try ownership.identity(mac,id:identifier,name:name) } catch { ownership.fail(error.localizedDescription) }
    }
    func ownershipKey(_ key: String) {
        waiting = "auth"; busy = true; status = "Connected. Checking device key…"
        send { self.sdk.bindDevice(key) }
        timeout("Recorder authorization timed out. Check the original key.",seconds:15,disconnect:true)
    }
    func ownershipChanged() { status = ownership.message; busy = ownership.requesting || ownership.running }
    func ownershipClose(_ message: String) {
        ownershipReconnectPending = false; ownershipSeeking = false; status = message; disconnectReason = message; authorized = false; waiting = ""; busy = false
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
    }
    func ownershipReconnect() {
        guard store.state().signedIn else { return }
        if let peripheral { ownershipReconnectPending = true; central.cancelPeripheralConnection(peripheral) }
        else if let device = discovered[identifier] { reconnectOwnership(device) }
        else { ownershipSeek() }
    }
    private func reconnectOwnership(_ device: CBPeripheral) {
        let generation = requestGeneration
        Task {
            try? await Task.sleep(nanoseconds:700_000_000)
            guard generation == requestGeneration, store.state().signedIn else { return }
            peripheral = device; identifier = device.identifier.uuidString; probeOnly = false; busy = true; waiting = ""; authorized = false
            central.connect(device); timeout("Connection timed out. Check your recorder and try again.",disconnect:true)
        }
    }
    func ownershipSeek() {
        if automatic, let device = peripheral {
            autoProbing = true; disconnectReason = "Your last recorder is unavailable. Wake it up and try again."
            central.cancelPeripheralConnection(device); return
        }
        if let device = peripheral { ownershipSeeking = true; central.cancelPeripheralConnection(device); return }
        startOwnershipScan()
    }
    private func startOwnershipScan() {
        busy = false; waiting = ""
        Task { do { try await command(.scan,id:"",name:"") } catch { ownership.fail(error.localizedDescription) } }
    }
    func ownershipUnbind() {
        ownershipReconnectPending = true; waiting = "rotate"; busy = true
        send { self.sdk.unbindDevice() }; timeout("Recorder did not confirm the authorization change. Continue the pending operation.",disconnect:false)
    }
    func ownershipInventory() {
        authorized = true; ownershipListing = true; ownershipEntries = []; files = []; directories = []; waiting = "ownership_state"; busy = true
        send { self.sdk.getRecordStatus() }; timeout("Recorder status did not arrive. Wake the recorder and reconnect.",disconnect:true)
    }
    private func startOwnershipListing() { waiting = ""; phase = "idle"; recordStateKnown = true; send { self.sdk.getFileDirs() }; timeout("The recorder file list did not arrive.") }
    func onBatteryLevel(_ level: Int32) { battery = level >= 0 && level <= 100 ? "\(level)%" : "Not received" }
    func onDeviceFirmwareVersion(_ version: String) {
        if authorized && connected { firmwareVersion = version }
    }
    static func isStoppedReply(_ raw: Int, fileName: String?, seconds: Int) -> Bool {
        raw == 0 || (raw == 3 || raw == 4) && fileName == "0" && seconds == 0
    }
    func onRecordStateReply(_ state: JWDRecordState, fileName: String?, currentTime: Int) {
        guard authorized, connected else { return }
        let value = state.rawValue
        if waiting == "registration_identity", Self.isStoppedReply(value,fileName:fileName,seconds:currentTime) { return }
        if value < 0 {
            if phase == "saving" { discardTransfer(); transferQueue.removeAll() }
            deadline?.cancel(); waiting = ""; busy = false; phase = "interrupted"
            status = "The recorder reported an error. Check storage and the physical recorder."; return
        }
        recordStateKnown = true
        if Self.isStoppedReply(value,fileName:fileName,seconds:currentTime) {
            if ownershipListing, waiting == "ownership_state" { startOwnershipListing(); return }
            if phase == "saving" { return }
            let shouldSync = waiting == "stop" || waiting == "state" || ["recording","paused","stopping","interrupted"].contains(phase)
            accumulated = elapsed; recordStarted = nil; deadline?.cancel(); waiting = ""; busy = false; phase = "idle"
            status = "Recorder stopped"
            if shouldSync, store.state().signedIn { scheduleSync() } else { recordName = "" }
        } else {
            if ownership.running { ownership.fail("Stop recording before changing recorder ownership."); return }
            if phase == "saving" { discardTransfer(); transferQueue.removeAll() }
            if waiting == "start", let fileName, !fileName.isEmpty {
                let elapsed = Double(currentTime)
                let timestamp = (0...15).contains(elapsed) ? Date().addingTimeInterval(-elapsed) : nil
                store.rememberRecorderStart(identifier,fileName,folder:startFolder,recordedAt:timestamp)
            }
            deadline?.cancel(); waiting = ""; busy = false
            if let fileName, !fileName.isEmpty { recordName = fileName }
            if phase != "paused" { accumulated = Int64(max(0,currentTime)) * 1000; recordStarted = ProcessInfo.processInfo.systemUptime; phase = "recording" }
            status = phase == "paused" ? "Recorder paused" : "Recording on your recorder"
        }
    }
    func onRecordStateCheck(_ status: Int32) {
        guard authorized, connected else { return }
        if ownershipListing, waiting == "ownership_state" {
            if status == 0 { startOwnershipListing() } else { ownership.fail("Stop recording before changing recorder ownership.") }; return
        }
        if status == 0 && (waiting.isEmpty || waiting == "state") && !receiving && phase != "saving" {
            let shouldSync = waiting == "state" || ["recording","paused","stopping","interrupted"].contains(phase)
            deadline?.cancel(); waiting = ""; busy = false; recordStateKnown = true
            accumulated = elapsed; phase = "idle"; recordStarted = nil; self.status = "Recorder connected"
            if shouldSync, store.state().signedIn { scheduleSync() } else { recordName = "" }
        } else if status == 1 {
            if phase == "saving" { discardTransfer(); transferQueue.removeAll(); phase = "idle" }
            waiting = "state"; busy = true; send { self.sdk.getRecordInfo() }
            timeout("Recorder status did not arrive. Wake the recorder and reconnect.",disconnect:true)
        }
    }
    func onRecordPaused() {
        guard authorized, connected else { return }
        if phase == "saving" { discardTransfer(); transferQueue.removeAll() }
        accumulated = elapsed; recordStarted = nil; phase = "paused"; waiting = ""; busy = false
        deadline?.cancel(); status = "Recorder paused"
    }
    func onRecordResumed() {
        guard authorized, connected else { return }
        if phase == "saving" { discardTransfer(); transferQueue.removeAll() }
        recordStarted = ProcessInfo.processInfo.systemUptime; phase = "recording"; waiting = ""; busy = false
        deadline?.cancel(); status = "Recording on your recorder"
    }
    func onRecordStream(_ data: Data) {
        // Discard live PCM. The verified saved file is the sole transcription source.
    }
    private func scheduleSync() {
        guard !ownership.blocked else { return }
        syncFailed = false
        phase = "saving"; busy = true; status = "Preparing to sync recording"
        let generation = connectionGeneration, owner = store.scope
        Task {
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard generation == connectionGeneration, owner == store.scope,
                  authorized, connected, store.state().signedIn,
                  phase == "saving", !receiving else { return }
            beginSync()
        }
    }
    private func beginSync(folder: String = "") {
        guard !ownership.blocked else { return }
        syncFailed = false; cleanupFailed = false
        syncFolder = folder; deferredUntil = nil
        recoveryWake?.cancel(); recoveryStage = ""; loadTasks()
        phase = "saving"; busy = true; directories = []; files = []; transferQueue = []
        status = "Reading recorder files"; send { self.sdk.getFileDirs() }; timeout("The recorder file list did not arrive.")
    }
    func onFileDirs(_ dirs: [String], total: Int32) {
        guard authorized, !receiving, retryDirectory == nil, ownershipListing || phase == "saving" else { return }
        guard dirs.count == Int(total), Set(dirs).count == dirs.count, dirs.allSatisfy({safeName($0)}) else { transferError("Folder list is incomplete. Refresh it."); return }
        directories = dirs; deadline?.cancel(); listNext()
    }
    private func safeName(_ value: String) -> Bool { !value.isEmpty && value.count < 240 && !value.contains("&") && !value.contains("..") && !value.contains("/") && !value.contains("\\") }
    private func listNext() {
        if !directories.isEmpty { let dir = directories.removeFirst(); listingDirectory = dir; send { self.sdk.getDirFiles(dir) }; timeout("The recorder file list did not arrive."); return }
        if ownershipListing { ownershipListing = false; ownershipReading = true; transferQueue = files; nextTransfer(); return }
        do {
            let root = try store.directory()
            transferQueue = []
            savedFileNames = store.savedRecorderNames(identifier)
            var listed = Set<String>()
            for entry in files where !savedFileNames.contains(string(entry["name"])) {
                let task = try RecorderSyncTask.open(root,device:identifier,entry:entry,folder:syncFolder)
                listed.insert(task.metadata(root).path)
                remember(task,root)
                if task.skipped { continue }
                if task.retryAfter <= Date() { transferQueue.append(entry) }
                else { deferredUntil = min(deferredUntil ?? task.retryAfter,task.retryAfter) }
            }
            pendingFiles = pendingFiles.filter { !savedFileNames.contains($0.value.name) && (!$0.value.skipped || listed.contains($0.key)) }
            nextTransfer()
        } catch { transferError(error.localizedDescription) }
    }
    func onDirFiles(_ list: [JWDFileInfo], dir: String, total: Int32) {
        guard authorized, !receiving, ownershipListing || phase == "saving" else { return }
        guard dir == (retryDirectory ?? listingDirectory), list.count == Int(total), Set(list.map{$0.fileName}).count == list.count, list.allSatisfy({safeName($0.fileName)}) else { transferError("File list is incomplete. Load it again."); return }
        deadline?.cancel()
        if retryDirectory != nil {
            retryDirectory = nil
            let durations = Dictionary(uniqueKeysWithValues:list.map { ($0.fileName, $0.duration) })
            transferQueue.removeAll { entry in
                string(entry["dir"]) == dir && durations[string(entry["name"])] != (entry["duration"] as? Int)
            }
            nextTransfer()
            return
        }
        files.append(contentsOf:list.filter { safeName($0.fileName) }.map { ["dir":dir,"name":$0.fileName,"duration":$0.duration] })
        listNext()
    }
    private func nextTransfer() {
        guard authorized, store.state().signedIn else { busy = false; phase = "idle"; return }
        if transferQueue.isEmpty {
            if ownershipReading { ownershipReading = false; do { try ownership.inventory(ownershipEntries) } catch { ownership.fail(error.localizedDescription) }; return }
            busy = false; receiving = false; phase = "idle"; recordName = ""
            if let nextDate = deferredUntil, let next = pendingFiles.values.filter({ !$0.skipped }).min(by:{ $0.retryAfter < $1.retryAfter }) {
                recoveryStage = "waiting_retry"; status = "Waiting to retry"
                if let root = try? store.directory() { received = next.stored(root); expected = next.total }
                wakeRecovery(after:nextDate.timeIntervalSinceNow)
            } else {
                recoveryStage = ""
                if cleanupFailed { status = cleanupFailureStatus }
                else if pendingFiles.values.contains(where:{ $0.skipped }) { status = "Some recorder files were skipped" }
                else { status = "Recordings saved on this phone" }
            }
            return
        }
        transferGeneration += 1
        transfer = transferQueue.removeFirst(); transferOwner = store.scope; expected = 0; received = 0; receiving = true; busy = true
        guard let entry = transfer else { return }
        do {
            let root = try store.directory()
            checkpointRoot = root
            if !ownershipReading {
                let item = try RecorderSyncTask.open(root,device:identifier,entry:entry,folder:syncFolder)
                checkpoint = item; remember(item,root)
                requestedOffset = item.offset(root); received = item.stored(root); expected = item.total
            } else { requestedOffset = 0 }
            sawEnd = false; inventoryCRC = nil
            recoveryStage = received > 0 ? "recovering" : ""
            status = "Downloading " + string(entry["name"])
            let generation = transferGeneration
            send {
                guard generation == self.transferGeneration else { return }
                if self.requestedOffset > 0 {
                    self.sdk.resumeFile(string(entry["dir"]),fileName:string(entry["name"]),breakTime:Int(self.requestedOffset))
                } else { self.sdk.importFile(string(entry["dir"]),fileName:string(entry["name"])) }
            }
            armTransferDeadline()
        } catch { transferError(error.localizedDescription) }
    }
    private func armTransferDeadline() {
        deadline?.cancel()
        let generation = transferGeneration
        let tail = sawEnd
        deadline = Task {
            try? await Task.sleep(nanoseconds:(tail ? 5 : 30) * 1_000_000_000)
            guard !Task.isCancelled, generation == transferGeneration, receiving else { return }
            if !tail {
                recoveryStage = expected > 0 && wireCursor == expected ? "waiting_end" : "waiting_data"
                try? await Task.sleep(nanoseconds:30_000_000_000)
                guard !Task.isCancelled, generation == transferGeneration, receiving else { return }
            }
            transferError("Recorder transfer timed out", fresh: requestedOffset > 0 && transferHandle == nil)
        }
    }
    func onResumeBreak(_ len: Int, fileName: String) {
        guard receiving, requestedOffset > 0, let item = checkpoint else { return }
        guard Int64(len) == requestedOffset || Int64(len) == item.total || Int64(len) == item.total - requestedOffset else {
            transferError("Unexpected resume position",fresh:true); return
        }
        openTransfer(fileName, total:item.total, start:requestedOffset)
    }
    func onTransStart(_ fileName: String, fileLen: Int) {
        openTransfer(fileName,total:Int64(fileLen),start:0)
    }
    private func openTransfer(_ fileName: String,total: Int64,start: Int64) {
        guard receiving, !verifyingTransfer, let root = checkpointRoot else { return }
        guard fileName == string(transfer?["name"]) else { return }
        if transferHandle != nil {
            if expected != total { transferError("Conflicting file header",fresh:true) }
            return
        }
        guard total > 0 else { transferError("Invalid recorder file length.",fresh:true); return }
        do {
            let url: URL
            if var task = checkpoint {
                if task.total > 0 && task.total != total { task.fullRead = true }
                task.total = total; try task.save(root); checkpoint = task; remember(task,root)
                url = task.part(root)
                if task.fullRead && start == 0 && FileManager.default.fileExists(atPath:url.path) {
                    let freshHandle = try FileHandle(forWritingTo:url)
                    try freshHandle.truncate(atOffset:0); try freshHandle.close()
                }
            } else { url = root.appendingPathComponent(UUID().uuidString + ".part") }
            if !FileManager.default.fileExists(atPath:url.path) {
                guard FileManager.default.createFile(atPath:url.path,contents:nil,attributes:[.protectionKey:FileProtectionType.completeUntilFirstUserAuthentication]) else { throw RuntimeFailure("STORAGE","Cannot save recorder file") }
            }
            transferFile = url
            let handle = try FileHandle(forUpdating:url); transferHandle = handle
            received = Int64(try handle.seekToEnd())
            guard start <= received, received <= total else { transferError("Recorder file changed",fresh:true); return }
            expected = total; wireCursor = start; try handle.seek(toOffset:UInt64(start))
            recoveryStage = wireCursor < received ? "recovering" : ""
            armTransferDeadline()
        } catch { transferError(error.localizedDescription) }
    }
    func onFileData(_ data: Data, fileName: String) {
        guard receiving, !verifyingTransfer, !data.isEmpty else { return }
        guard fileName == string(transfer?["name"]) else { return }
        guard let handle = transferHandle else { transferError("Recorder data arrived without a file header"); return }
        do {
            try RecorderSyncTask.append(data,handle:handle,cursor:&wireCursor,saved:&received,total:expected)
            recoveryStage = wireCursor < received ? "recovering" : wireCursor == expected ? "waiting_end" : ""
            armTransferDeadline(); finishIfReady()
        } catch { transferError(error.localizedDescription,fresh:true) }
    }
    func onTransEvent(_ event: Int32, crc32: String?) {
        guard receiving, !verifyingTransfer else { return }
        if (event == -1 || event == 2), !ownership.running, var item = checkpoint,
           let root = checkpointRoot, let entry = transfer, transferOwner == store.scope {
            let reply = event == -1 ? "MCU&U&ERR" : "MCU&SHUT"
            do { try item.recordCardFailure(reply,at:root) }
            catch {
                discardTransfer(); transferQueue.removeAll(); phase = "idle"; busy = false
                recoveryStage = ""; syncFailed = true; status = error.localizedDescription
                return
            }
            remember(item,root)
            discardTransfer()
            recoveryStage = ""
            if !item.skipped { transferQueue.insert(entry,at:0) }
            guard let next = transferQueue.first else { nextTransfer(); return }
            // Control and audio notifications have no attempt ID. Complete a fresh directory
            // request on this link before accepting a new header or retrying a listed file.
            let dir = string(next["dir"]), generation = transferGeneration
            retryDirectory = dir
            status = "Checking for recordings to sync"
            send {
                guard generation == self.transferGeneration, self.retryDirectory == dir else { return }
                self.sdk.getDirFiles(dir)
                self.timeout("The recorder file list did not arrive.")
            }
            return
        }
        guard event == 1 else { transferError("Recorder stopped sending data"); return }
        if sawEnd {
            if let crc32, let inventoryCRC, inventoryCRC.caseInsensitiveCompare(crc32) != .orderedSame { transferError("Conflicting recorder checksums",fresh:true) }
            return
        }
        sawEnd = true; inventoryCRC = ownershipReading ? crc32 : nil
        armTransferDeadline(); finishIfReady()
    }
    private func finishIfReady() {
        guard sawEnd, !verifyingTransfer, expected > 0, wireCursor == expected, received == expected,
              let input = transferFile, let entry = transfer, let handle = transferHandle else { return }
        let expectedInventoryCRC = inventoryCRC
        sdk.acknowledgeBLEFileEnd()
        recoveryStage = ""; deadline?.cancel()
        do {
            try handle.synchronize(); try handle.close(); transferHandle = nil
            let size = try input.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
            guard Int64(size) == expected else {
                transferError("Recorder transfer was incomplete. No upload was queued.",fresh:true,fileEnded:true); return
            }
        }
        catch { transferError(error.localizedDescription,fileEnded:true); return }
        let owner = transferOwner, deviceId = identifier, note = store.notes("jwd:" + identifier + "|" + string(entry["name"]))
        let destination = checkpoint?.folder ?? syncFolder, sourceBytes = expected
        let generation = transferGeneration
        verifyingTransfer = true
        status = "Verifying complete recording"
        Task {
            do {
                guard generation == transferGeneration, owner == store.scope else { return }
                let (localCRC,digest) = try await Task.detached(priority:.utility) { try RecorderSyncTask.integrity(input) }.value
                guard generation == transferGeneration, owner == store.scope else { return }
                if ownershipReading {
                    if let expectedInventoryCRC, !expectedInventoryCRC.isEmpty, expectedInventoryCRC.uppercased() != localCRC {
                        transferError("Recorder checksum did not match",fresh:true); return
                    }
                    ownershipEntries.append(string(entry["dir"]) + "/" + string(entry["name"]) + "|" + String((entry["duration"] as? Int) ?? 0) + "|" + digest)
                    discardTransfer(); nextTransfer(); return
                }
                // The locally computed value is part of existing draft and upload identifiers.
                let filename = string(entry["name"])
                let signature = deviceId + "|" + string(entry["dir"]) + "|" + filename + "|" + localCRC
                let stableId = "jwd-" + SHA256.hash(data:Data(signature.utf8)).map { String(format:"%02x",$0) }.joined()
                guard owner == store.scope else { throw RuntimeFailure("ACCOUNT_CHANGED","Sign in to the original account to sync.") }
                let header = try FileHandle(forReadingFrom:input)
                let first = try header.read(upToCount:12) ?? Data()
                try header.close()
                let isWave = first.starts(with:Data("RIFF".utf8))
                let isMp3 = first.starts(with:Data("ID3".utf8)) || (first.count > 1 && first[0] == 0xFF && first[1] & 0xE0 == 0xE0)
                let ext = isMp3 ? "mp3" : "wav"
                let previous = try? store.draft(stableId, owner:owner)
                var draft = try previous ?? store.newDraft(string(entry["name"]), ext:ext, id:stableId)
                let folder = try store.directory(owner)
                let output = folder.appendingPathComponent(stableId + "." + ext)
                guard output.path == string(draft["path"]), string(draft["scope"]) == owner else {
                    throw RuntimeFailure("INVALID_RECORDING","Could not verify the saved recording.")
                }
                let length = isWave || isMp3 ? sourceBytes : 44 + sourceBytes / 80 * 640
                let storedDigest = string(draft["jwd_source_sha256"])
                guard storedDigest.isEmpty || storedDigest == digest else {
                    throw RuntimeFailure("INVALID_AUDIO","The recorder file differs from the saved recording.")
                }
                let reuse = storedDigest == digest &&
                    (try? output.resourceValues(forKeys:[.fileSizeKey]).fileSize).map { Int64($0) } == length
                let staged = reuse ? output : folder.appendingPathComponent(UUID().uuidString + "." + ext)
                defer { if !reuse { try? FileManager.default.removeItem(at:staged) } }
                if !reuse {
                    if isWave || isMp3 { try FileManager.default.copyItem(at:input,to:staged) }
                    else { try await Task.detached(priority:.userInitiated) { try StrictAudio.decodeOpus(input,output:staged) }.value }
                }
                guard generation == transferGeneration, owner == store.scope else { return }
                let asset = AVURLAsset(url:staged)
                let duration = try await asset.load(.duration).seconds
                let playable = try await asset.load(.isPlayable)
                guard generation == transferGeneration, owner == store.scope else { return }
                let size = try staged.resourceValues(forKeys:[.fileSizeKey]).fileSize ?? 0
                guard playable, duration.isFinite, duration > 0, Int64(size) == length else {
                    throw RuntimeFailure("INVALID_AUDIO","Could not verify the saved recording.")
                }
                // Keep changes made by the upload worker while the local audio was being verified.
                if previous != nil {
                    draft = try store.draft(stableId, owner:owner)
                    guard output.path == string(draft["path"]) else {
                        throw RuntimeFailure("INVALID_RECORDING","Could not verify the saved recording.")
                    }
                }
                let local = try FileHandle(forUpdating:staged)
                defer { try? local.close() }
                try local.synchronize()
                if !reuse {
                    let manager = FileManager.default
                    if manager.fileExists(atPath:output.path) {
                        _ = try manager.replaceItemAt(output, withItemAt:staged, options:.usingNewMetadataOnly)
                    } else {
                        try manager.moveItem(at:staged, to:output)
                    }
                }
                if previous == nil {
                    let capture = store.recorderStart(deviceId,string(entry["name"]))
                    draft["folder_id"] = capture["folder_id"] ?? destination
                    if let started = capture["recorded_at"] { draft["recorded_at"] = started }
                    draft["duration_ms"] = Int64(duration * 1000); draft["notes"] = note
                    draft["template_id"] = store.preferences.string(forKey:"note.template." + store.scope + ".jwd:" + deviceId + "|" + string(entry["name"])) ?? "@default"
                    try store.generationOptions(&draft,from:store.recorderOptions("jwd:" + deviceId + "|" + string(entry["name"])))
                    draft["source"] = "jwd_ble"; draft["jwd_device"] = deviceId; draft["jwd_file"] = string(entry["name"])
                    if !ownership.hardware.isEmpty {
                        let identity = ownership.hardware + "\n" + string(entry["dir"]) + "\n" + string(entry["name"]) + "\n" + digest
                        draft["upload_client_id"] = "jwd-" + SHA256.hash(data:Data(identity.utf8)).map { String(format:"%02x",$0) }.joined()
                    }
                    draft["validation"] = "length + end marker + playable local copy"
                }
                draft["jwd_directory"] = string(entry["dir"])
                draft["jwd_source_sha256"] = digest
                try store.save(draft, owner:owner)
                store.recordRecorderSync(deviceId,entry,id:stableId,owner:owner)
                savedFileNames.insert(filename)
                transferQueue.removeAll { string($0["name"]) == filename }
                pendingFiles = pendingFiles.filter { $0.value.name != filename }
                if previous == nil { saved(stableId) }
                store.clearRecorderStart(deviceId,string(entry["name"]))
                if let item = checkpoint, let root = checkpointRoot { item.remove(root) }
                lastDraft = stableId; discardTransfer()
                if previous == nil { removeSavedFile(entry, owner:owner, audio:output, id:stableId, length:length) }
                else { nextTransfer() }
            } catch { if generation == transferGeneration { transferError(error.localizedDescription,fresh:true,fileEnded:true) } }
        }
    }
    private func removeSavedFile(_ entry: JSONObject, owner: String, audio: URL, id: String, length: Int64) {
        guard phase == "saving", connected, authorized, store.scope == owner else { return }
        guard !cleanupBlocked else { cleanupFailed = true; nextTransfer(); return }
        let file = string(entry["name"]), directory = string(entry["dir"])
        let link = connectionGeneration
        deletingFile = file
        status = "Removing saved recording from recorder"
        send {
            guard self.deletingFile == file, self.connectionGeneration == link,
                  self.connected, self.authorized, self.store.scope == owner else { return }
            guard (try? self.store.draft(id, owner:owner)) != nil,
                  Int64((try? audio.resourceValues(forKeys:[.fileSizeKey]).fileSize) ?? 0) == length else {
                self.finishCleanup(removed:false); return
            }
            self.deadline?.cancel()
            self.deadline = Task {
                try? await Task.sleep(nanoseconds:10_000_000_000)
                guard !Task.isCancelled, self.connectionGeneration == link, self.store.scope == owner else { return }
                // The firmware reply has no filename. Do not send another deletion on this link.
                self.cleanupBlocked = true
                self.finishCleanup(removed:false)
            }
            self.sdk.deleteFile(directory,fileName:file)
        }
    }
    func onDeletedFile(_ code: Int32, fileName: String) {
        guard connected, authorized, deletingFile == fileName, phase == "saving" else { return }
        finishCleanup(removed:code == 1)
    }
    private func finishCleanup(removed: Bool) {
        deadline?.cancel(); deletingFile = nil
        if !removed { cleanupFailed = true }
        nextTransfer()
    }
    private func transferError(_ message: String, fresh: Bool = false, fileEnded: Bool = false) {
        if var item = checkpoint, let root = checkpointRoot, !ownership.running {
            do { try item.retry(root,fresh:fresh); remember(item,root) }
            catch { status = error.localizedDescription; syncFailed = true; discardTransfer(); phase = "idle"; busy = false; return }
            if fileEnded {
                // The card finished this read. A local save failure can release the queue on this link.
                deferredUntil = min(deferredUntil ?? item.retryAfter,item.retryAfter)
                discardTransfer(); nextTransfer(); return
            }
            discardTransfer(); transferQueue.removeAll(); phase = "idle"; busy = false; syncFailed = false
            recoveryStage = item.failures >= 3 ? "waiting_retry" : "recovering"
            status = message
            // A fresh CoreBluetooth session isolates untagged notifications from the previous attempt.
            if let peripheral { central.cancelPeripheralConnection(peripheral) }
            else { wakeRecovery(after:2) }
            return
        }
        if !ownership.running && (phase == "saving" || receiving) { syncFailed = true }
        discardTransfer(); transferQueue.removeAll(); busy = false; phase = "idle"; status = message
        sdk.cancelImport()
        if ownership.running { ownershipListing = false; ownershipReading = false; ownership.fail(message) }
    }
    private func discardTransfer() {
        transferGeneration += 1
        retryDirectory = nil
        if deletingFile != nil { deletingFile = nil; cleanupBlocked = true; cleanupFailed = true }
        deadline?.cancel(); try? transferHandle?.close(); transferHandle = nil
        if checkpoint == nil, let transferFile { try? FileManager.default.removeItem(at:transferFile) }
        checkpoint = nil; checkpointRoot = nil; wireCursor = 0; sawEnd = false; inventoryCRC = nil
        transferFile = nil; receiving = false; transfer = nil; verifyingTransfer = false
    }
    func state() -> DeviceState {
        loadTasks()
        var rows = files
        for index in rows.indices where savedFileNames.contains(string(rows[index]["name"])) {
            rows[index]["sync_previously_saved"] = true
        }
        for item in pendingFiles.values {
            let match: (JSONObject) -> Bool = { string($0["dir"]) == item.directory && string($0["name"]) == item.name && ($0["duration"] as? Int) == item.duration }
            var row = rows.first(where:match) ?? ["dir":item.directory,"name":item.name,"duration":item.duration]
            row["folder_id"] = item.folder
            row["sync_waiting"] = item.retryAfter > Date()
            row["sync_task"] = true
            if let failure = item.cardFailure {
                row["sync_attempt_failures"] = failure.attempts
                row["sync_last_reply"] = failure.reply
                row["sync_failure_at"] = failure.date.timeIntervalSince1970
                row["sync_skipped"] = item.skipped
            }
            row["sync_active"] = checkpoint?.name == item.name && checkpoint?.directory == item.directory && checkpoint?.duration == item.duration
            if let index = rows.firstIndex(where:match) { rows[index] = row } else { rows.append(row) }
        }
        return DeviceState(connected:connected,authorized:authorized,scanning:central?.isScanning ?? false,busy:busy,receiving:receiving,
            receivedBytes:received,expectedBytes:expected,identifier:identifier,name:name,battery:battery,status:status,
            candidatesJson:jsonString(Array(candidates.values).sorted { ($0["rssi"] as? Int ?? -200) > ($1["rssi"] as? Int ?? -200) }),filesJson:jsonString(rows),
            rememberedIdentifier:store.recorderId,rememberedName:store.recorderName,firmwareVersion:authorized ? firmwareVersion : "",
            syncStage:verifyingTransfer ? "verifying" : !recoveryStage.isEmpty ? recoveryStage : receiving ? "receiving" : deletingFile != nil ? "cleaning" :
                phase == "saving" ? "preparing" : syncFailed ? "failed" : cleanupFailed ? "cleanup_failed" : "")
    }
}
