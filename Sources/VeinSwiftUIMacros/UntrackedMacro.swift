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

import SwiftSyntax
import SwiftSyntaxMacros
import SwiftSyntaxMacroExpansion
import VeinMacrosCore

struct UntrackedMacro: AccessorMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext
    ) throws -> [AccessorDeclSyntax] {
        try VeinMacrosCore.UntrackedMacro(frameworkName: "VeinSwiftUI").expansion(
            of: node,
            providingAccessorsOf: declaration,
            in: context,
            notifyBeforeChange: true
        )
    }
}
