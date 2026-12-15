import Testing
import SwiftSyntaxMacrosGenericTestSupport
import SwiftSyntaxMacros
import SwiftSyntaxMacroExpansion
#if TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUIMacros
#elseif TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUIMacros
#else
    @_spi(VeinTesting) @testable import VeinCoreMacros
#endif

fileprivate let testMacros: [String: MacroSpec] = [
    "Model": MacroSpec(type: ModelMacro.self),
    "Relationship": MacroSpec(type: RelationshipMarkerMacro.self)
]

@Suite
struct MacroDiagnosticsTests {
    var sharedSuffix: String { MacrosTests._sharedSuffix }

    @Test func `applying to struct produces error`() {
        assertMacroExpansion(
            """
            @Model
            struct Test {
                var test: String
            }
            """,
            expandedSource: """
            struct Test {
                var test: String
            }
            """,
            diagnostics: Array(
                repeating: DiagnosticSpec(
                    message: "onlyApplicableToClasses",
                    line: 1,
                    column: 1,
                    severity: .error
                ),
                count: 3
            ),
            macroSpecs: testMacros,
            failureHandler: { spec in
                Issue.record("\(spec.message)")
            }
        )
    }
}
