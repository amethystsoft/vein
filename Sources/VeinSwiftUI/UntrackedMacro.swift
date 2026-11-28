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

/// Excludes a variable from context tracking. It will not be persisted.
/// You can choose to trigger UI updates on set or not.
/// This macro can not be combined with accessors, other macros/property wrappers
/// and requires a defaut value.
@attached(accessor, names: named(willSet), named(didSet))
public macro Untracked(notifyUI: Bool = true) = #externalMacro(
    module: "VeinSwiftUIMacros",
    type: "UntrackedMacro"
)
