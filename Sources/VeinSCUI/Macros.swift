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

#if VeinSCUI
    import SwiftCrossUI
    import Vein

    /// The macro generating everything you need for your model to work with Vein.
    @attached(member, names: arbitrary)
    @attached(
        extension,
        conformances: PersistentModel,
        Sendable,
        SwiftCrossUI.ObservableObject,
        names: named(version),
        named(schema)
    )
    @attached(memberAttribute)
    public macro Model() = #externalMacro(
        module: "VeinSCUIMacros",
        type: "ModelMacro"
    )

    @_exported import Vein

    /// A marker macro used by ``Model()`` to identify relationships.
    @attached(peer)
    public macro Relationship(
        inverse: AnyKeyPath? = nil,
        deleteRule: DeleteRule = .nullify
    ) = #externalMacro(
        module: "VeinSCUIMacros",
        type: "RelationshipMarkerMacro"
    )

    /// Excludes a variable from context tracking. It will not be persisted.
    /// You can choose to trigger UI updates on set or not.
    /// This macro can not be combined with accessors, other macros/property wrappers
    /// and requires a default value.
    @attached(accessor, names: named(willSet), named(didSet))
    public macro Untracked(notifyUI: Bool = true) = #externalMacro(
        module: "VeinSCUIMacros",
        type: "UntrackedMacro"
    )

    /// Specifies the fields that Vein uses to create one or more SQLite indexes for the associated model.
    @freestanding(declaration)
    public macro Index<T: PersistentModel>(_: [PartialKeyPath<T>]...) = #externalMacro(
        module: "VeinSCUIMacros",
        type: "IndexMacro"
    )
#endif
