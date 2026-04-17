import Foundation

struct AppEnvironment {
    let runtimeConfig: RuntimeConfig
    let lutRegistry: LUTRegistry
    let modelArtifactResolver: ModelArtifactResolver
    let diagnosticsCenter: DebugDiagnosticsCenter

    static let production = AppEnvironment(
        runtimeConfig: .v1,
        lutRegistry: .v1,
        modelArtifactResolver: ModelArtifactResolver(),
        diagnosticsCenter: DebugDiagnosticsCenter()
    )

    static func testing(bundle: Bundle) -> AppEnvironment {
        AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: bundle),
            diagnosticsCenter: DebugDiagnosticsCenter()
        )
    }
}
