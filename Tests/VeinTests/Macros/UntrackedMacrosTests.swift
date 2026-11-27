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

@Suite
struct UntrackedMacrosTests {
    
}
