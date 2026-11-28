#if TEST_SCUI
    import Foundation
    import Testing
    import SQLiteDB
    @testable import Vein
    @_spi(VeinTesting) @testable import VeinSCUI

    @Suite
    @MainActor
struct SCUIUntrackedTests {
    @Test
    func `changing untracked value updates ui`() async throws {
        let test = Test()

        await confirmation { confirmation in
            let cancellable = test.didChange.observe {
                confirmation()
            }

            test.flag.toggle()

            _ = cancellable
        }
    }
}

fileprivate enum V1: VersionedSchema {
    static let version = ModelVersion(1, 0, 0)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test {
        @Untracked
        var flag: Bool = true

    init() {}
    }
}

    fileprivate typealias Test = V1.Test
#endif

