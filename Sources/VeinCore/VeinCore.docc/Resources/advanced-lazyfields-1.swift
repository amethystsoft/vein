import VeinCore

enum V1: VersionedSchema {
    static let version: ModelVersion = ModelVersion(1, 0, 0)
    static let models: [any PersistentModel.Type] = [Account.self]

    @Model
    final class Account {
        var name: String
        @LazyField
        var profilePicture: Data?

        init(name: String) {
            self.name = name
        }
    }
}
