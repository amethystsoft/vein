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

import SQLiteDB

enum IndexHelper {
    /// This is an internal helper and should only be run on validated identifiers.
    static func sql(for columns: [String], on table: String) -> String {
        let indexName = indexName(for: columns, on: table)
        let columnString = columns.map { "'\($0)'" }.joined(separator: ", ")

        return "CREATE INDEX IF NOT EXISTS '\(indexName)' ON '\(table)' (\(columnString));"
    }

    static func removeSQL(for columns: [String], on table: String) -> String {
        let indexName = indexName(for: columns, on: table)
        return "DROP INDEX IF EXISTS '\(indexName)';"
    }

    private static func indexName(for columns: [String], on table: String) -> String {
        return "index-" + columns.joined(separator: "-") + "-on-" + table
    }
}
