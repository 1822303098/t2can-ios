# T2CAN iOS 控制台（BLE）

工程已经建好，直接打开就能用。

## 一、一次性准备（约 15 分钟）

1. App Store 安装 **Xcode**（约 10GB，需要 Apple ID 登录）
2. Xcode → 菜单 **Xcode → Settings → Accounts** → 左下 `+` 添加你的 Apple ID
   （免费个人账号即可，无需付费开发者账号）

## 二、装到手机

1. **双击** `T2CANController.xcodeproj` 打开工程
2. 左侧点蓝色工程图标 → `TARGETS: T2CANController` → **Signing & Capabilities**
   - **Team** 选你的 Apple ID（工程里 `DEVELOPMENT_TEAM` 目前是空的）
   - 若提示 Bundle ID 冲突，把 `com.t2can.controller` 改成 `com.你的名字.t2can`
3. iPhone 用**数据线**连 Mac（插 Mac 的 USB 口）
4. Xcode 顶部设备选择器选你的 iPhone，点 ▶️ Run
5. 手机首次提示"不受信任的开发者"：
   **设置 → 通用 → VPN 与设备管理 → 你的 Apple ID → 信任**

## 三、使用前提

- 板子「**BLE 控制台**」必须开着（设置 → 无线）
- 「**蓝牙总开关**」必须关着（两者共用一套 BLE 主机，互斥）
- App 首次运行请求蓝牙权限，必须允许

## 四、界面说明

```
● T2CAN-2855                          [断开]
  T2CAN|v3.40.3|proto=1|api=1|ota=1
──────────────────────────────────────
10:32:05  ping
10:32:05  ok ping
10:32:07  set hs=1
10:32:07  ok set
──────────────────────────────────────
[ ping ][ who ][ st ][ 取状态 ]
[爆闪使能 开/关] [后雾灯 开/关] [动态刹车 深踩]
[无限召唤 开/关] [防重启 开/关] [AP 强制远光 开/关]
[开射频] [关射频] [SOS] [重启]
[ 自定义命令…                      ][发送]
```

- 绿色 = 你发出的命令，黑色 = 板子回的
- 「取状态」一次拉回灯光与召唤两组实时状态
- 「自定义命令」支持任意协议命令，例如 `api 9 GET /api/wifi/status`

## 五、已知限制

- **免费 Apple ID 签名的 App 7 天过期**，到期后重新 Run 一次（不是重装）
- 换电脑或换手机需要重新签名
- 只连板子，不联网、不上传任何数据

## 六、如果编译报错

把 Xcode 左侧红色报错截图发我，我改代码。

## 目录结构

```
T2CAN-iOS/
├── T2CANController.xcodeproj/       ← 双击这个
│   ├── project.pbxproj
│   └── xcshareddata/xcschemes/T2CANController.xcscheme
├── T2CANController/
│   ├── T2CANControllerApp.swift     ← 入口
│   ├── BLEManager.swift             ← CoreBluetooth 层
│   └── ContentView.swift            ← 界面
└── README.md
```
