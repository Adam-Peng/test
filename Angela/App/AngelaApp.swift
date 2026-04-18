import SwiftUI
import UIKit

enum AppIdentity {
    static let displayName = "Angela"
}

private enum DeviceIdentity {
    static func hardwareIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)

        return withUnsafePointer(to: &systemInfo.machine) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: Int(_SYS_NAMELEN)) { cString in
                String(cString: cString)
            }
        }
    }
}

@main
struct AngelaApp: App {
    init() {
        let infoDictionary = Bundle.main.infoDictionary ?? [:]
        let appVersion = infoDictionary["CFBundleShortVersionString"] as? String ?? ""
        let buildNumber = infoDictionary["CFBundleVersion"] as? String ?? ""
        let systemVersion = UIDevice.current.systemVersion
        let deviceModel = DeviceIdentity.hardwareIdentifier()

        Task {
            await DiagnosticsBootstrapper.bootstrap(
                environment: .production,
                appVersion: appVersion,
                buildNumber: buildNumber,
                systemVersion: systemVersion,
                deviceModel: deviceModel
            )
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}
