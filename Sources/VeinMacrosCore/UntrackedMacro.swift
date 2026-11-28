import SwiftSyntax
import SwiftSyntaxMacros
import SwiftSyntaxMacroExpansion
import SwiftDiagnostics

public struct UntrackedMacro {
    public static func expansion(
        of node: AttributeSyntax,
        providingAccessorsOf declaration: some DeclSyntaxProtocol,
        in context: some MacroExpansionContext,
        notifyBeforeChange: Bool
    ) throws -> [AccessorDeclSyntax] {
        let accessor: AccessorDeclSyntax
        let notify = "notifyOfChanges()"
        let notifyUI: Bool

        if let args = node.arguments?.as(LabeledExprListSyntax.self) {
            let config = args.first {
                $0.label?.text == "notifyUI"
            }?.expression.as(BooleanLiteralExprSyntax.self)
            notifyUI = config?.literal.text ?? "true" == "true"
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

        if decl.attributes.count > 1 {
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
