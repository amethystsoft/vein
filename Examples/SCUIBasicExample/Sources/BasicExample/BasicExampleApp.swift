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
import SwiftCrossUI
import DefaultBackend
import VeinSCUI

@main
struct VeinTestEnvironmentApp: App {
    @State var toggleQueries = false
    let modelContainer: ModelContainer

    init() {
        #if os(Linux)
            Keyring.appIdentifier.withLock { identifier in
                identifier = "de.amethystsoft.vein-scui.BasicExample"
            }
        #endif
        do {
            let containerPath = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first!

            let dbDirURL = containerPath
                .appendingPathComponent("VeinSCUI")
                .appendingPathComponent("BasicExample")
                .appendingPathComponent("InternalData")

            let dbURL = dbDirURL.appendingPathComponent("db.sqlite3")
            print(dbDirURL.path)
            try FileManager.default.createDirectory(
                at: dbDirURL,
                withIntermediateDirectories: true
            )

            self.modelContainer = try ModelContainer(
                TestSchemaV0_0_1.self,
                migration: TestMigration.self,
                at: dbURL.path(),
                appID: Bundle.main.bundleIdentifier ?? "de.amethystsoft.vein-scui.BasicExample"
            )
        } catch {
            fatalError(error.localizedDescription)
        }
    }

    var body: some Scene {
        WindowGroup("VeinTest") {
            VeinContainer {
                HStack {
                    ContentView(context: modelContainer.context)
                    #if !canImport(UIKit)
                        ContentView(
                            predicate: #Filter<Test> { test in
                                test.randomValue >= 500 && test.flag == true
                            },
                            context: modelContainer.context
                        )
                    #endif
                }
            }
            .modelContainer(modelContainer)
        }.defaultSize(width: 800, height: 600)
    }
}
