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
        try VeinMacrosCore.UntrackedMacro.expansion(
            of: node,
            providingAccessorsOf: declaration,
            in: context,
            notifyBeforeChange: false
        )
    }
}
