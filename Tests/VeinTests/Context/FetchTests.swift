// ===----------------------------------------------------------------------===
//
// This source file is part of the Amethyst Vein open source project
//
// Copyright (c) 2026 Mia Koring.
//
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.
//
// ===----------------------------------------------------------------------===

import Foundation
import Testing
@testable @_spi(VeinTesting) import Vein
#if TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUI
#elseif TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUI
#else
    @_spi(VeinTesting) @testable import VeinCore
#endif

@Suite
struct Fetch {
    @Test
    func fetchCountIsCorrect() async throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.Fetch",
            encryptionEnabled: false
        )

        for i in 0..<100 {
            let model = V0_0_1.Test(flag: i % 2 == 0)
            try container.context.insert(model)
        }
        try container.context.save()

        let descriptor = try FetchDescriptor(
            predicate: #Predicate<V0_0_1.Test> { model in model.flag }
        )

        let count = try container.context.fetchCount(descriptor)

        #expect(count == 50)

        for i in 0..<100 {
            let model = V0_0_1.Test(flag: i % 2 == 0)
            try container.context.insert(model)
        }

        let count2 = try container.context.fetchCount(descriptor)
        #expect(count2 == 50)

        try container.context.save()

        let count3 = try container.context.fetchCount(descriptor)
        #expect(count3 == 100)

        let count4 = try container.context.fetchCount(FetchDescriptor(model: V0_0_1.Test.self))
        #expect(count4 == 200)
    }

    @Test
    func `PaginatedFetchDescriptor with limit 0 returns empty result`() throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.Fetch",
            encryptionEnabled: false
        )

        for i in 0..<100 {
            let model = V0_0_1.Test(flag: i % 2 == 0)
            try container.context.insert(model)
        }
        try container.context.save()

        let result = try container.context.fetch(
            PaginatedFetchDescriptor(model: V0_0_1.Test.self, limit: 0, offset: 0)
        )
        let result1 = try container.context.fetchAll(V0_0_1.Test.self)

        #expect(result.isEmpty)
        #expect(result1.count == 100)
    }

    @Test
    func `PaginatedFetchDescriptor with offset larger than count returns empty result`() throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.Fetch",
            encryptionEnabled: false
        )

        for i in 0..<100 {
            let model = V0_0_1.Test(flag: i % 2 == 0)
            try container.context.insert(model)
        }
        try container.context.save()

        let result = try container.context.fetch(
            PaginatedFetchDescriptor(model: V0_0_1.Test.self, limit: 100, offset: 150)
        )
        let result1 = try container.context.fetchAll(V0_0_1.Test.self)

        #expect(result.isEmpty)
        #expect(result1.count == 100)
    }

    @Test
    func `FetchDescriptor lazyfield hydration`() async throws {
        let container = try ModelContainer(
            V2.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        let model = V2.Test(flag: true, lazy: 12)
        try container.context.insert(model)
        try container.context.save()

        let container2 = try ModelContainer(
            V2.self,
            migration: Migration.self,
            connection: container.getConnection(),
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        let fetchDescriptor = FetchDescriptor(
            model: V2.Test.self,
            prefetchFields: [.lazy]
        )

        // Model instance doesn't exist in memory yet.
        let resultModel = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel?.flag == true)
        #expect(resultModel?.lazyField.readFromStore == true)
        #expect(resultModel?.lazyField.storeState == 12)
        #expect(resultModel?.lazyField.wasTouched == false)

        // Model instance was mutated in memory and doesn't get overwritten with db state
        model.lazy = 42
        model.flag = false
        #expect(model.lazyField.wasTouched)
        let resultModel2 = try container.context.fetch(fetchDescriptor).first
        #expect(resultModel2 === model)
        #expect(resultModel2?.lazyField.storeState == 42)
        #expect(resultModel2?.lazy == 42)
        #expect(resultModel2?.flag == false)
        #expect(resultModel2?.lazyField.wasTouched == true)

        // In memory model that wasn't written to gets updated.
        try container.context.save()
        let resultModel3 = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel3 === resultModel)
        #expect(resultModel3?.lazyField.storeState == 42)
        #expect(resultModel3?.flag == true)
        #expect(resultModel3?.lazyField.wasTouched == false)
    }

    @Test
    func `FetchDescriptor lazyfield hydration with includePendingChanges false`() async throws {
        let container = try ModelContainer(
            V2.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        let model = V2.Test(flag: true, lazy: 12)
        try container.context.insert(model)
        try container.context.save()

        let container2 = try ModelContainer(
            V2.self,
            migration: Migration.self,
            connection: container.getConnection(),
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        var fetchDescriptor = FetchDescriptor(
            model: V2.Test.self,
            prefetchFields: [.lazy]
        )
        fetchDescriptor.includePendingChanges = false

        // Model instance doesn't exist in memory yet.
        let resultModel = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel?.flag == true)
        #expect(resultModel?.lazyField.readFromStore == true)
        #expect(resultModel?.lazyField.storeState == 12)
        #expect(resultModel?.lazyField.wasTouched == false)

        // Model instance was mutated in memory and doesn't get overwritten with db state
        model.lazy = 42
        model.flag = false
        #expect(model.lazyField.wasTouched)
        let resultModel2 = try container.context.fetch(fetchDescriptor).first
        #expect(resultModel2 === model)
        #expect(resultModel2?.lazyField.storeState == 42)
        #expect(resultModel2?.lazy == 42)
        #expect(resultModel2?.flag == false)
        #expect(resultModel2?.lazyField.wasTouched == true)

        // In memory model that wasn't written to gets updated.
        try container.context.save()
        let resultModel3 = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel3 === resultModel)
        #expect(resultModel3?.lazyField.storeState == 42)
        #expect(resultModel3?.flag == true)
        #expect(resultModel3?.lazyField.wasTouched == false)
    }

    @Test
    func `PaginatedFetchDescriptor lazyfield hydration`() async throws {
        let container = try ModelContainer(
            V2.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        let model = V2.Test(flag: true, lazy: 12)
        try container.context.insert(model)
        try container.context.save()

        let container2 = try ModelContainer(
            V2.self,
            migration: Migration.self,
            connection: container.getConnection(),
            appID: "de.amethystsoft.vein.fetch",
            encryptionEnabled: false
        )

        let fetchDescriptor = PaginatedFetchDescriptor(
            model: V2.Test.self,
            limit: 1,
            offset: 0,
            prefetchFields: [.lazy]
        )

        // Model instance doesn't exist in memory yet.
        let resultModel = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel?.flag == true)
        #expect(resultModel?.lazyField.storeState == 12)
        #expect(resultModel?.lazyField.wasTouched == false)

        // Model instance was mutated in memory and doesn't get overwritten with db state
        model.lazy = 42
        model.flag = false
        #expect(model.lazyField.wasTouched)
        let resultModel2 = try container.context.fetch(fetchDescriptor).first
        #expect(resultModel2 === model)
        #expect(resultModel2?.lazyField.storeState == 42)
        #expect(resultModel2?.lazy == 42)
        #expect(resultModel2?.flag == false)
        #expect(resultModel2?.lazyField.wasTouched == true)

        // In memory model that wasn't written to gets updated.
        try container.context.save()
        let resultModel3 = try container2.context.fetch(fetchDescriptor).first
        #expect(resultModel3 === resultModel)
        #expect(resultModel3?.lazyField.storeState == 42)
        #expect(resultModel3?.flag == true)
        #expect(resultModel3?.lazyField.wasTouched == false)
    }
}

fileprivate enum V0_0_1: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        var flag: Bool

        init(flag: Bool) {
            self.flag = flag
        }
    }
}

fileprivate enum V2: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        var flag: Bool
        @LazyField
        var lazy: Int?

        var lazyField: LazyField<Int> {
            _lazy
        }

        init(flag: Bool, lazy: Int) {
            self.flag = flag
            self.lazy = lazy
        }
    }
}

fileprivate enum Migration: SchemaMigrationPlan {
    static var schemas: [any Vein.VersionedSchema.Type] {
        [V0_0_1.self, V2.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
