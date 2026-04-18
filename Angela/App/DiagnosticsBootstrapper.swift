import Foundation

enum DiagnosticsBootstrapper {
    static func bootstrap(
        environment: AppEnvironment,
        appVersion: String,
        buildNumber: String,
        systemVersion: String,
        deviceModel: String
    ) async {
        await environment.diagnosticsCenter.recordAppLaunched(
            appVersion: appVersion,
            buildNumber: buildNumber,
            systemVersion: systemVersion,
            deviceModel: deviceModel
        )
        await environment.diagnosticsCenter.updateRuntimeConfig(environment.runtimeConfig)
    }
}
