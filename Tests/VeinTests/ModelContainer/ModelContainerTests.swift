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
@testable import Vein
#if TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUI
#elseif TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUI
#else
    @_spi(VeinTesting) @testable import VeinCore
#endif

@MainActor
@Suite(.serialized)
struct ModelContainerTests {
    private func setupContainer() throws -> ModelContainer {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: ProcessInfo.shouldEnableEncryption
        )
        return container
    }

    @Test("DB newer version than container throws")
    func dbNewerThanContainer() throws {
        let container = try ModelContainer(
            V0_0_2.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: ProcessInfo.shouldEnableEncryption
        )
        let model = V0_0_2.Test(flag: false, someValue: "xyz", securityCode: "zyx")
        try container.context.insert(model)
        try container.context.save()

        let newContainer = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            connection: container.getConnection(),
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: ProcessInfo.shouldEnableEncryption
        )

        do {
            try newContainer.migrate()
        } catch let error as ManagedObjectContextError{
            switch error {
                case .dbNewerThanCode(let db, let container):
                    #expect(db == V0_0_2.version)
                    #expect(container == V0_0_1.version)
                default:
                    Issue.record("Unexpected error thrown")
            }
            return
        } catch {
            Issue.record("Unexpected error thrown")
            return
        }
        Issue.record("Unexpectedly no error was thrown")
    }

    @Test("Invalid path throws")
    func invalidPathThrows() async throws {
        let sillyPath = "https://soSilly%2Ede"

        do {
            _ = try ModelContainer(
                V0_0_1.self,
                migration: Migration.self,
                at: sillyPath,
                appID: "de.amethystsoft.vein.ModelContainerTests",
                encryptionEnabled: false
            )
            Issue.record("Should have thrown error.")
        } catch let error {
            switch error {
                case .other(let message):
                    #expect(message ==
                        "Failed to create database file at path: \(sillyPath.removingPercentEncoding!)")
                default:
                    throw error
            }
        }
    }

    @Test("Schema not registered on migrationplan throws")
    func schemaNotRegisteredOnMigrationPlanThrows() async throws {
        do {
            _ = try ModelContainer(
                UnregisteredSchema.self,
                migration: Migration.self,
                at: nil,
                appID: "de.amethystsoft.vein.ModelContainerTests",
                encryptionEnabled: false
            )
            Issue.record("Should have thrown error.")
        } catch {
            switch error {
                case .schemaNotRegisteredOnMigrationPlan(let schema, let migration):
                    #expect("\(schema)" == "UnregisteredSchema")
                    #expect("\(migration)" == "Migration")
                default:
                    throw error
            }
        }
    }

    @Test("Connection based init throws on schema not registered on migration plans")
    func connectionBasedInitThrowsOnSchemaNotRegisteredOnMigrationPlans() async throws {
        let connection = try Connection()
        do {
            _ = try ModelContainer(
                UnregisteredSchema.self,
                migration: Migration.self,
                connection: connection,
                appID: "de.amethystsoft.vein.ModelContainerTests",
                encryptionEnabled: false
            )
            Issue.record("Should have thrown error.")
        } catch {
            switch error {
                case .schemaNotRegisteredOnMigrationPlan(let schema, let migration):
                    #expect("\(schema)" == "UnregisteredSchema")
                    #expect("\(migration)" == "Migration")
                default:
                    throw error
            }
        }
    }

    @Test("Custom LogConfiguration is applied")
    func customLogConfigurationIsApplied() async throws {
        var config = LogConfiguration.debug
        config.sqlQueries = true

        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: false,
            logConfiguration: config
        )

        #expect(container.logConfiguration == config)
    }

    @Test
    func `Client ID is the same for 2 containers pointing to the same db`() async throws {
        let container = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: false
        )

        let container2 = try ModelContainer(
            V0_0_1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.ModelContainerTests",
            encryptionEnabled: false
        )

        #expect(container.context.clientID == container2.context.clientID)
    }
}

fileprivate enum V0_0_1: VersionedSchema {
    static let version = ModelVersion(0, 0, 1)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        @Field
        var flag: Bool

        @Field
        var someValue: String

        @Field
        var randomValue: Int

        init(flag: Bool, someValue: String, randomValue: Int) {
            self.flag = flag
            self.someValue = someValue
            self.randomValue = randomValue
        }
    }
}

fileprivate enum V0_0_2: VersionedSchema {
    static let version = ModelVersion(0, 0, 2)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        @Field
        var flag: Bool

        @Field
        var someValue: String

        // Renamed and transformed from randomValue
        @Field
        var securityCode: String

        init(flag: Bool, someValue: String, securityCode: String) {
            self.flag = flag
            self.someValue = someValue
            self.securityCode = securityCode
        }
    }
}

fileprivate enum UnregisteredSchema: VersionedSchema {
    static let version = ModelVersion(0, 0, 3)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test: Identifiable {
        @Field
        var flag: Bool

        @Field
        var someValue: String

        // Renamed and transformed from randomValue
        @Field
        var securityCode: String

        init(flag: Bool, someValue: String, securityCode: String) {
            self.flag = flag
            self.someValue = someValue
            self.securityCode = securityCode
        }
    }
}

fileprivate enum Migration: SchemaMigrationPlan {
    static var schemas: [any Vein.VersionedSchema.Type] {
        [V0_0_1.self, V0_0_2.self]
    }

    static var stages: [MigrationStage] {
        [
            migrateV1toV2
        ]
    }

    static let migrateV1toV2 = MigrationStage.complex(
        fromVersion: V0_0_1.self,
        toVersion: V0_0_2.self,
        willMigrate: { context in
            // Fetch V1 models
            let tests = try context.fetchAll(V0_0_1.Test.self)

            for test in tests {
                if test.randomValue < 0 {
                    test.randomValue = 0
                }
                let new = V0_0_2.Test(
                    flag: test.flag,
                    someValue: test.someValue,
                    securityCode: "SEC-\(test.randomValue)"
                )
                try context.insert(new)
                try context.delete(test)
            }
        },
        didMigrate: nil
    )
}
