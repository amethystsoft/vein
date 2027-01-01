// ===----------------------------------------------------------------------===
//
// This source file is part of the Amethyst Vein open source project
//
// Copyright (c) 2027 Mia Koring.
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

@Suite @MainActor
struct ObservedQueryTests {
    @Test(.timeLimit(.minutes(1)))
    func `query things`() async throws {
        let (container, models) = try seed()

        let modelPredicate = try ModelPredicate(#Predicate<Test> {_ in true })
        let queryObserver = ObservedQuery(modelPredicate, context: container.context)

        _ = queryObserver.wrappedValue

        #expect(
            container
                .context
                .registeredQueries
                .value[ObjectIdentifier(Test.self)]?
                .count
                == 1
        )

        #expect(queryObserver.wrappedValue == models)

        try container.context.delete(models.first!)

        await Task.yield()

        #expect(queryObserver.wrappedValue == Array(models[1...]))

        let newModel = Test(someValue: "I'm new here")

        await confirmation("Confirm observer was called on insert") { confirmed in
            let observerID = queryObserver.registerObserver {
                confirmed()
            }

            #expect(queryObserver.observer.callbacks[observerID] != nil)

            try? container.context.insert(newModel)

            await Task.yield()

            #expect(queryObserver.wrappedValue == Array(models[1...] + [newModel]))

            queryObserver.stopObserving(id: observerID)
        }

        await confirmation("Confirm observer was called on delete") { confirmed in
            let observerID = queryObserver.registerObserver {
                confirmed()
            }

            #expect(queryObserver.observer.callbacks[observerID] != nil)

            try? container.context.delete(newModel)

            await Task.yield()

            #expect(queryObserver.wrappedValue == Array(models[1...]))

            queryObserver.stopObserving(id: observerID)
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func `Nested observers work`() async throws {
        let container = try ModelContainer(
            V1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.test.ObservedQuery",
            encryptionEnabled: false
        )

        let query = try ObservedQueryObserver(ModelPredicate(#Predicate<V1.Test> { model in
            model.someValue.contains("i")
        }))
        let query2 = try ObservedQueryObserver(ModelPredicate(#Predicate<V1.Test> { model in
            model.someValue.contains("i")
        }))
        let query3 = try ObservedQueryObserver(ModelPredicate(#Predicate<V1.Test> { model in
            model.someValue.contains("i")
        }))

        query.initialize(with: container.context)
        query2.initialize(with: container.context)
        query3.initialize(with: container.context)

        guard
            let primaryOf2 = query2.primaryObserver,
            let primaryOf3 = query3.primaryObserver
        else {
            Issue.record("""
                Query 2 and 3 should have primary observers as they are created \
                after the first one. 2: \(query2.primaryObserver) \
                3: \(query3.primaryObserver)
                """)
            return
        }

        #expect(ObjectIdentifier(query) == ObjectIdentifier(primaryOf2))
        #expect(ObjectIdentifier(query) == ObjectIdentifier(primaryOf3))

        await confirmation(
            "Confirm observers were called on the wrapping observers",
            expectedCount: 2
        ) { confirmed in
            let id2 = UUID()
            let id3 = UUID()
            query2.callbacks[id2] = { confirmed() }
            query3.callbacks[id3] = { confirmed() }

            query.publishToEnclosingObserver()
        }
    }

    private func seed() throws -> (ModelContainer, [Test]) {
        let container = try ModelContainer(
            V1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ObservedQuery",
            encryptionEnabled: false
        )

        let context = container.context!

        let names = [
            "Mia Koring",
            "John Doe",
            "Alice Johnson",
            "Robert Smith",
            "Elena Rodriguez",
            "Liam Chen",
            "Sophia Müller",
            "David Park",
            "Amara Okafor",
            "Lucas Bernard",
            "Isabella Rossi",
            "Yuki Tanaka"
        ]

        let models = names.map(Test.init)

        for model in models {
            try context.insert(model)
        }

        return (container, models.sorted(by: { $0.id < $1.id }))
    }
}

fileprivate enum V1: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        var someValue: String

        init(someValue: String) {
            self.someValue = someValue
        }
    }
}

fileprivate typealias Test = V1.Test

fileprivate enum Migration: SchemaMigrationPlan {
    static var schemas: [any Vein.VersionedSchema.Type] {
        [V1.self]
    }

    static var stages: [MigrationStage] {
        []
    }
}
extension V1.Test: Equatable {
    fileprivate static func == (lhs: V1.Test, rhs: V1.Test) -> Bool {
        lhs.someValue == rhs.someValue
    }
}
