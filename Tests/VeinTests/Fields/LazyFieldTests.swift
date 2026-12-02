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
import SQLiteDB
@testable @_spi(VeinTesting) import Vein
#if TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUI
#elseif TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUI
#else
    @_spi(VeinTesting) @testable import VeinCore
#endif

@Suite
struct LazyFieldTests {
    @Test
    func testLazyFieldReturnsStoreWithoutContext() async throws {
        let field = LazyField(wrappedValue: "Test")
        #expect(field.wrappedValue == "Test")
    }

    @Test
    func `@LazyField doesn't get fetched initially`() async throws {
        let expectedText = "Wow, what a beautiful text that is"
        let connection = try await prepareContainer()
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            connection: connection,
            appID: "de.amethystsoft.vein.tests.LazyFieldTests",
            encryptionEnabled: ProcessInfo.shouldEnableEncryption
        )

        guard let model = try container.context.fetchAll(V0_0_1.Test.self).first else {
            Issue.record("Unexpectedly didn't find model")
            return
        }

        let lazyField = model.getLazyField()

        #expect(lazyField.testingStoreSnapshot.isNil)
        #expect(model.text == expectedText)
        #expect(lazyField.testingStoreSnapshot == expectedText)

        func prepareContainer() async throws -> Connection {
            let container = try ModelContainer(
                V0_0_1.self,
                migration: Migration.self,
                at: nil,
                appID: "de.amethystsoft.vein.tests.LazyFieldTests",
                encryptionEnabled: ProcessInfo.shouldEnableEncryption
            )
            let model = V0_0_1.Test(someValue: "Test")
            model.text = expectedText
            try container.context.insert(model)
            try container.context.save()

            return container.getConnection()
        }
    }

    @Test("unsaved LazyField returns nil")
    func unsavedLazyFieldReturnsNil() throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        let creationModel = V0_0_1.Test(someValue: "")
        try container.context.insert(creationModel)
        try container.context.save()

        let model = V0_0_1.Test(someValue: "")
        try container.context.insert(model)

        let field = model.getLazyField()
        #expect(field.wrappedValue == nil)
    }

    @Test("LazyField with noSuchTable returns nil")
    func lazyFieldWithNoSuchTableReturnsNil() throws {
        let connection = try Connection()
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            connection: connection,
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        let model = V0_0_1.Test(someValue: "")
        try container.context.insert(model)
        try container.context.save()

        let table = Table(V0_0_1.Test.schema)
            .drop()

        try connection.run(table)

        let field = model.getLazyField()
        #expect(field.wrappedValue == nil)
    }

    @Test("LazyField with unexpectedlyEmptyResult returns nil")
    func lazyFieldWithUnexpectedlyEmptyResult() throws {
        let connection = try Connection()
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            connection: connection,
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        let model = V0_0_1.Test(someValue: "")
        try container.context.insert(model)
        try container.context.save()

        let table = Table(V0_0_1.Test.schema)
            .filter(SQLExpression<String>("id") == model.id.ulidString)
            .delete()

        try connection.run(table)

        let field = model.getLazyField()
        #expect(field.wrappedValue == nil)
    }

    @Test
    func `doesn't unload unmanaged LazyField`() async throws {
        let text = "Whoa what an interesting text!"
        let model = V0_0_1.Test(someValue: "")
        model.text = text

        #expect(model.unloadCache(of: .text) == nil)
        #expect(model.getLazyField().storeState == text)
        #expect(model.getLazyField().wasTouched == false)
    }

    @Test
    func `unloads cached LazyField without changes`() async throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        let text = "Das war einfach wunderbar"
        let model = V0_0_1.Test(someValue: "")
        model.text = text

        try container.context.insert(model)
        try container.context.save()

        let newContainer = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            connection: container.getConnection(),
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        guard let fetchedModel = try newContainer.context.fetchAll(V0_0_1.Test.self).first else {
            Issue.record("Unexpectedly didn't find a model instane.")
            return
        }
        _ = fetchedModel.text

        #expect(fetchedModel.getLazyField().storeState == text)
        #expect(fetchedModel.unloadCache(of: .text) == true)
        #expect(fetchedModel.getLazyField().storeState == nil)
        #expect(fetchedModel.getLazyField().wasTouched == false)
    }

    @Test
    func `doesn't unload LazyField with pending changes`() async throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.LazyFieldTests",
            encryptionEnabled: false
        )

        let text = "Was zum Geier ist Minecraft?"
        let model = V0_0_1.Test(someValue: "")
        try container.context.insert(model)
        try container.context.save()

        model.text = text
        #expect(model.getLazyField().storeState == text)
        #expect(model.unloadCache(of: .text) == false)
        #expect(model.getLazyField().storeState == text)
        #expect(model.getLazyField().wasTouched == true)
    }

    @Test
    func `doesn't unload field of unmanaged model when accessing it directly`() async throws {
        let text = "Ich hab Hausschuhe - mit Fröschchen"
        let model = V0_0_1.Test(someValue: "")
        model.text = text
        #expect(model.getLazyField()._unloadIfUntouched() == false)
        #expect(model.getLazyField().storeState == text)
        #expect(model.getLazyField().wasTouched == false)
    }
}

fileprivate enum V0_0_1: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        var someValue: String

        @LazyField
        var text: String?

        init(someValue: String) {
            self.someValue = someValue
        }

        func getLazyField() -> LazyField<String> {
            _text
        }
    }
}

fileprivate enum V0_0_2: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        var someValue: String

        @LazyField
        var text: String? = "default"

        init(someValue: String) {
            self.someValue = someValue
        }

        func getLazyField() -> LazyField<String> {
            _text
        }
    }
}

fileprivate enum Migration: SchemaMigrationPlan {
    static var schemas: [any Vein.VersionedSchema.Type] {
        [V0_0_1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
