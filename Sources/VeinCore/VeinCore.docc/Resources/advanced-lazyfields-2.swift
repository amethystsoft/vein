import VeinCore

func doThings(context: ManagedObjectContext) throws {
    let fetchDescriptor = FetchDescriptor(
        model: V1.Account.self,
        prefetchFields: [.profilePicture]
    )

    let results = try context.fetch(fetchDescriptor)
    // All profile pictures are preloaded in the results!
    // The profile pictures of instances already existing in memory recieved the latest
    // in-db version if they didn't have unpersisted changes.

    // You can do the same with PaginatedFetchDescriptor
    let paginatedFetchDescriptor = PaginatedFetchDescriptor(
        model: V1.Account.self, 
        limit: 50,
        offset: 0,
        prefetchFields: [.profilePicture]
    )
    
    let paginatedResults = try context.fetch(paginatedFetchDescriptor)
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
