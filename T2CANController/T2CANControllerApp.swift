import SwiftUI

@main
struct T2CANControllerApp: App {
    @StateObject private var ble = BLEManager()
    var body: some Scene {
        WindowGroup { ContentView().environmentObject(ble) }
    }
}
