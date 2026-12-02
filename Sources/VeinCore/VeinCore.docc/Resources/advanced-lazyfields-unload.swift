import VeinCore

func unloadProfilePicture(of model: V1.Account) {
    let wasUnloaded = model.unloadCache(of: .profilePicture)
    // If model was not managed by a context: 
    // wasUnloaded is nil
    // nothing happened
    //
    // If model was managed and profilePicture not edited since last save:
    // wasUnloaded is true
    // profilePicture's cache was unloaded, hurray!
    //
    // If model was managed and profilePicture was edited
    // wasUnloaded is false
    // nothing happened
}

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
