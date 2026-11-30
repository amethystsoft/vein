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

#if canImport(Combine)
    @_exported import Combine
    import Vein

    /// The macro generating everything you need for your model to work with Vein.
    @attached(member, names: arbitrary)
    @attached(
        extension,
        conformances: PersistentModel,
        Sendable,
        Combine.ObservableObject,
        names: named(version),
        named(schema)
    )
    @attached(memberAttribute)
    public macro Model() = #externalMacro(
        module: "VeinSwiftUIMacros",
        type: "ModelMacro"
    )
#endif
