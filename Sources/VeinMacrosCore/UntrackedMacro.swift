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

            return [accessor]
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

        return [accessor]
    }
}
