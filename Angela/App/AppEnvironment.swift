import Foundation

struct AppEnvironment {
    let runtimeConfig: RuntimeConfig
    let lutRegistry: LUTRegistry
    let modelArtifactResolver: ModelArtifactResolver

    static let production = AppEnvironment(
        runtimeConfig: .v1,
        lutRegistry: .v1,
        modelArtifactResolver: ModelArtifactResolver()
    )

    static func testing(bundle: Bundle) -> AppEnvironment {
        AppEnvironment(
            runtimeConfig: .v1,
            lutRegistry: .v1,
            modelArtifactResolver: ModelArtifactResolver(bundle: bundle)
        )
    }
}
