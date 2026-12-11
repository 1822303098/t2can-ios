import SwiftUI

struct ContentView: View {
    @EnvironmentObject var ble: BLEManager
    @State private var custom = ""
    @FocusState private var focused: Bool

    private let presets: [(String, String)] = [
        ("ping", "ping"),
        ("who", "who"),
        ("st", "st"),
    ]

    private let actions: [(String, String, String)] = [
        ("爆闪使能 开", "set hs=1", "set hs=0"),
        ("后雾灯使能 开", "api 11 POST /api/lighting/body/set?fog=1", "api 12 POST /api/lighting/body/set?fog=0"),
        ("动态刹车 深踩", "api 13 POST /api/lighting/body/set?dynbrake=2", "api 14 POST /api/lighting/body/set?dynbrake=0"),
        ("无限召唤 开", "api 15 POST /api/summon/override/set?on=1", "api 16 POST /api/summon/override/set?on=0"),
        ("防重启 开", "api 17 POST /api/antireboot/set?on=1", "api 18 POST /api/antireboot/set?on=0"),
        ("AP 强制远光 开", "api 19 POST /api/lighting/body/set?apbeam=1", "api 20 POST /api/lighting/body/set?apbeam=0"),
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                statusBar
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(ble.log) { line in
                                HStack(alignment: .top, spacing: 8) {
                                    Text(line.time)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                    Text(line.text)
                                        .font(.system(size: 12, design: .monospaced))
                                        .foregroundStyle(line.inbound ? Color.primary : Color.green)
                                        .textSelection(.enabled)
                                    Spacer(minLength: 0)
                                }
                                .id(line.id)
                            }
                        }
                        .padding(10)
                    }
                    .onChange(of: ble.log.count) { _, _ in
                        if let last = ble.log.last { withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
                Divider()
                controls
            }
            .navigationTitle("T2CAN 控制台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(ble.isConnected ? "断开" : "连接") {
                        ble.isConnected ? ble.disconnect() : ble.startScan()
                    }
                    .font(.system(size: 14, weight: .semibold))
                }
            }
        }
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(ble.isConnected ? Color.green : Color.gray)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(ble.isConnected ? ble.deviceName : ble.stateText)
                    .font(.system(size: 13, weight: .semibold))
                Text(ble.firmware)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var controls: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                ForEach(presets, id: \.0) { item in
                    Button(item.0) { ble.send(item.1) }
                        .buttonStyle(ChipStyle())
                }
                Spacer()
                Button("取状态") {
                    ble.api("/api/lighting/body/stats", txn: 31)
                    ble.api("/api/summon/override/stats", txn: 32)
                }
                .buttonStyle(ChipStyle(tint: .blue))
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(actions, id: \.0) { a in
                        Button(a.0) { ble.send(a.1) }
                            .buttonStyle(ChipStyle(tint: .indigo))
                        Button("关") { ble.send(a.2) }
                            .buttonStyle(ChipStyle(tint: .gray))
                    }
                }
            }

            HStack(spacing: 8) {
                Button("开射频") { ble.send("radio on") }
                    .buttonStyle(ChipStyle(tint: .orange))
                Button("关射频") { ble.send("radio off") }
                    .buttonStyle(ChipStyle(tint: .gray))
                Button("SOS") { ble.send("sos") }
                    .buttonStyle(ChipStyle(tint: .red))
                Button("重启") { ble.send("reboot") }
                    .buttonStyle(ChipStyle(tint: .red))
            }

            HStack(spacing: 8) {
                TextField("自定义命令，如 api 9 GET /api/wifi/status", text: $custom)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 13, design: .monospaced))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($focused)
                    .onSubmit { sendCustom() }
                Button("发送", action: sendCustom)
                    .buttonStyle(.borderedProminent)
                    .disabled(custom.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(12)
        .background(.bar)
    }

    private func sendCustom() {
        ble.send(custom)
        custom = ""
    }
}

struct ChipStyle: ButtonStyle {
    var tint: Color = .secondary
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background(tint.opacity(configuration.isPressed ? 0.35 : 0.18), in: Capsule())
            .foregroundStyle(tint == .gray ? Color.primary : tint)
    }
}
