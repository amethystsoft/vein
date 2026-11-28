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
import SwiftDiagnostics

public struct UntrackedMacro {
    public init(frameworkName: String) {
        self.frameworkName = frameworkName
    }

    let frameworkName: String
    var allowedModifiers: [String] {[
        "private",
        "public",
        "internal",
        "weak",
        "unowned",
        "MainActor",
        "available",
        "nonisolated",
        "_spi",
        "Untracked",
        "\(frameworkName).Untracked"
    ]}

    public func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext,
        notifyBeforeChange: Bool
    ) throws -> [AccessorDeclSyntax] {
        let accessor: AccessorDeclSyntax
        let notify = "notifyOfChanges()"
        let notifyUI: Bool

        if let args = node.arguments?.as(LabeledExprListSyntax.self) {
            if
                let config = args.first (where: {
                    $0.label?.text == "notifyUI"
                })?.expression.as(BooleanLiteralExprSyntax.self)
            {
                notifyUI = config.literal.text == "true"
            } else {
                notifyUI = true

                let message = ErrorDiag(
                    message: "'@Untracked' only supports 'true' or 'false' als parameters for 'notifyUI'. Defaulting to 'true'.",
                    severity: .warning
                )
                let diagnostic = Diagnostic(
                    node: node,
                    message: message
                )
                context.diagnose(diagnostic)
            }
        } else {
            notifyUI = true
        }

        if notifyBeforeChange {
            accessor = """
                willSet {
                \(raw: notify)
                }
                """
        } else {
            accessor = """
                didSet {
                    \(raw: notify)
                }
                """
        }

        guard
            let decl = declaration.as(VariableDeclSyntax.self),
            decl.isPlainInstanceField
        else {
            let message = ErrorDiag(
                message: "'@Untracked' can only be applied to stored vars without accessor blocks.",
                severity: .error
            )
            let diagnostic = Diagnostic(
                node: node,
                message: message
            )

            context.diagnose(diagnostic)

            if notifyUI {
                return [accessor]
            } else { return [] }
        }

        if !decl.bindings.contains(where: { binding in
            binding.initializer != nil
        }) {
            let message = ErrorDiag(
                message: "'@Untracked' can only be applied to stored vars with default value.",
                severity: .error
            )
            let diagnostic = Diagnostic(
                node: node,
                message: message
            )

            context.diagnose(diagnostic)
        }

        if
            decl.attributes.count > 1,
            decl.attributes.contains(where: { element in
                guard let attr = element.as(AttributeSyntax.self) else {
                    return false
                }
                return !allowedModifiers.contains(attr.attributeName.trimmedDescription)
            })
        {
            let message = ErrorDiag(
                message: "'@Untracked' cannot be combined with other macros or property wrappers on the same property.",
                severity: .error
            )
            let diagnostic = Diagnostic(node: node, message: message)

            context.diagnose(diagnostic)
        }

        if notifyUI {
            return [accessor]
        } else { return [] }
    }
}
