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
struct IndexTests {
    @Test
    func `Query generation`() async throws {
        let columns = ["name", "lastName"]
        let table = "V1.User"

        let sql = IndexHelper.sql(for: columns, on: table)
        #expect(sql ==
            "CREATE INDEX IF NOT EXISTS 'index-name-lastName-on-V1.User' ON 'V1.User' ('name', 'lastName');")

        let sql2 = IndexHelper.sql(for: columns.reversed(), on: table)
        #expect(sql2 ==
            "CREATE INDEX IF NOT EXISTS 'index-lastName-name-on-V1.User' ON 'V1.User' ('lastName', 'name');")

        let removeSQL = IndexHelper.removeSQL(for: columns, on: table)
        #expect(removeSQL == "DROP INDEX IF EXISTS 'index-name-lastName-on-V1.User';")

        let removeSQL2 = IndexHelper.removeSQL(for: columns.reversed(), on: table)
        #expect(removeSQL2 == "DROP INDEX IF EXISTS 'index-lastName-name-on-V1.User';")
    }

    @Test
    func `on db`() async throws {
        let container = try ModelContainer(
            V1.self,
            migration: Migration.self,
            at: nil,
            appID: "de.amethystsoft.vein.tests.Index",
            encryptionEnabled: false
        )

        let model = V1.Test(name: "Mia", lastName: "Koring", number: 787)
        try container.context.insert(model)
        try container.context.save()

        var indexNames = Set<String>()
        for row in try container.context.connection.prepare("PRAGMA index_list('V1.Test');") {
            let name = row[1] as! String
            if name.hasSuffix("-on-V1.Test") {
                indexNames.insert(name)
            }
        }

        #expect(indexNames.count == 2)
        #expect(indexNames.contains("index-name-lastName-on-V1.Test"))
        #expect(indexNames.contains("index-number-on-V1.Test"))

        var columns = [String: [String]]()

        for indexName in indexNames {
            for columnRow in try container.context.connection
                .prepare("PRAGMA index_info('\(indexName)')")
            {
                columns[indexName, default: []].append(columnRow[2] as! String)
            }
        }

        let nameLastName = columns["index-name-lastName-on-V1.Test"]
        #expect(nameLastName?.contains("name") == true)
        #expect(nameLastName?.contains("lastName") == true)
        let number = columns["index-number-on-V1.Test"]
        #expect(number?.contains("number") == true)
    }
}

fileprivate enum V1: VersionedSchema {
    static let version: Vein.ModelVersion = ModelVersion(1, 0, 0)
    static let models: [any Vein.PersistentModel.Type] = [Test.self]

    @Model
    final class Test {
        #Index<Test>([\.name, \.lastName], [\.number])

        var name: String
        var lastName: String
        var number: Int

        init(name: String, lastName: String, number: Int) {
            self.name = name
            self.lastName = lastName
            self.number = number
        }
    }
}

fileprivate enum Migration: SchemaMigrationPlan {
    static let stages: [Vein.MigrationStage] = []
    static let schemas: [any Vein.VersionedSchema.Type] = [V1.self]
}
