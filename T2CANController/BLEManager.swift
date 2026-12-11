import Foundation
import CoreBluetooth

/// T2CAN 的 PCAN 服务（与固件 ble_console.h 一致）
enum UUIDs {
    static let service = CBUUID(string: "5043414E-0001-1000-8000-00805F9B34FB")
    static let cmd     = CBUUID(string: "5043414E-0002-1000-8000-00805F9B34FB")
    static let rsp     = CBUUID(string: "5043414E-0003-1000-8000-00805F9B34FB")
    static let info    = CBUUID(string: "5043414E-0005-1000-8000-00805F9B34FB")
}

final class BLEManager: NSObject, ObservableObject {
    @Published var stateText = "未连接"
    @Published var deviceName = "—"
    @Published var firmware = "—"
    @Published var log: [LogLine] = []
    @Published var isConnected = false

    struct LogLine: Identifiable {
        let id = UUID()
        let time: String
        let text: String
        let inbound: Bool
    }

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var cmdChar: CBCharacteristic?
    private var rspChar: CBCharacteristic?
    private var pending: [String] = []
    private var scanTimer: Timer?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: - 对外操作

    func startScan() {
        guard central.state == .poweredOn else {
            append("蓝牙不可用：\(stateName(central.state))", inbound: true)
            return
        }
        log.removeAll()
        append("开始扫描 T2CAN…", inbound: true)
        central.scanForPeripherals(withServices: [UUIDs.service],
                                   options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        scanTimer?.invalidate()
        scanTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.peripheral == nil {
                self.central.stopScan()
                self.append("8 秒内没扫到。确认板子「BLE 控制台」已开启、且「蓝牙总开关」是关的。", inbound: true)
            }
        }
    }

    func disconnect() {
        if let p = peripheral { central.cancelPeripheralConnection(p) }
    }

    /// 发送一行命令（自动补换行）
    func send(_ command: String) {
        let trimmed = command.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let p = peripheral, let c = cmdChar, p.state == .connected else {
            append("未连接，无法发送", inbound: true); return
        }
        append(trimmed, inbound: false)
        let data = (trimmed + "\n").data(using: .utf8)!
        p.writeValue(data, for: c, type: .withResponse)
    }

    /// 走 HTTP-over-BLE 隧道：api <id> <METHOD> <path>
    func api(_ path: String, method: String = "GET", txn: Int = Int.random(in: 1...900)) {
        send("api \(txn) \(method) \(path)")
    }

    private func append(_ text: String, inbound: Bool) {
        let f = DateFormatter(); f.dateFormat = "HH:mm:ss"
        log.append(LogLine(time: f.string(from: Date()), text: text, inbound: inbound))
        if log.count > 300 { log.removeFirst(log.count - 300) }
    }

    private func stateName(_ s: CBManagerState) -> String {
        switch s {
        case .poweredOn: return "已就绪"
        case .poweredOff: return "蓝牙关闭"
        case .unauthorized: return "未授权"
        case .unsupported: return "不支持"
        case .resetting: return "重置中"
        default: return "未知"
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        stateText = stateName(central.state)
        if central.state == .poweredOn && peripheral == nil {
            startScan()
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String
            ?? peripheral.name ?? ""
        guard name.hasPrefix("T2CAN") else { return }
        scanTimer?.invalidate()
        central.stopScan()
        self.peripheral = peripheral
        deviceName = name
        peripheral.delegate = self
        append("发现 \(name) (RSSI \(RSSI))，连接中…", inbound: true)
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        isConnected = true
        stateText = "已连接"
        append("已连接，发现服务…", inbound: true)
        peripheral.discoverServices([UUIDs.service])
        // 记住最后一次设备，方便重连
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: "lastPeripheral")
    }

    func centralManager(_ central: CBCentralManager,
                        didFailToConnect peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        stateText = "连接失败"
        append("连接失败：\(error?.localizedDescription ?? "未知")", inbound: true)
        self.peripheral = nil
    }

    func centralManager(_ central: CBCentralManager,
                        didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        isConnected = false
        stateText = "已断开"
        cmdChar = nil; rspChar = nil
        append("连接断开\(error.map { "：\($0.localizedDescription)" } ?? "")", inbound: true)
        self.peripheral = nil
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let svc = peripheral.services?.first(where: { $0.uuid == UUIDs.service }) else {
            append("没找到 PCAN 服务：\(error?.localizedDescription ?? "服务缺失")", inbound: true)
            return
        }
        peripheral.discoverCharacteristics([UUIDs.cmd, UUIDs.rsp, UUIDs.info], for: svc)
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil else {
            append("发现特征失败：\(error!.localizedDescription)", inbound: true); return
        }
        for ch in service.characteristics ?? [] {
            switch ch.uuid {
            case UUIDs.cmd:
                cmdChar = ch
            case UUIDs.rsp:
                rspChar = ch
                peripheral.setNotifyValue(true, for: ch)   // 必须先订阅，否则收不到应答
            case UUIDs.info:
                peripheral.readValue(for: ch)
            default:
                break
            }
        }
        if cmdChar != nil {
            append("就绪：可以发命令了", inbound: true)
            pending.forEach { send($0) }
            pending.removeAll()
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let data = characteristic.value else { return }
        let text = String(data: data, encoding: .utf8) ?? "<\(data.count) 字节非文本>"
        if characteristic.uuid == UUIDs.info {
            firmware = text
            append("固件：\(text)", inbound: true)
        } else if characteristic.uuid == UUIDs.rsp {
            append(text, inbound: true)
        }
    }

    func peripheral(_ peripheral: CBPeripheral,
                    didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { append("写入失败：\(error.localizedDescription)", inbound: true) }
    }
}
