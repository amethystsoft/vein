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

#if TEST_SWIFTUI
    import Foundation
    import Testing
    import SQLiteDB
    import SwiftUI
    @testable import Vein
    @_spi(VeinTesting) @testable import VeinSwiftUI

    struct SwiftUIUntrackedTests {
        @Test
        func `changing untracked value updates ui`() async throws {
            let test = Test()

            await confirmation { confirmation in
                let cancellable = test.objectWillChange.sink {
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
