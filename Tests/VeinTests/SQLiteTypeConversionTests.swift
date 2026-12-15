import Foundation
import Testing
import SQLiteDB
@testable @_spi(VeinTesting) import Vein
#if TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUI
#elseif TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUI
#else
    @_spi(VeinTesting) @testable import VeinCore
#endif

@Suite
struct SQLiteTypeConversionTests {
    @Test
    func `not null of otional returns inner`() {
        #expect(SQLiteTypeName.notNull(.null(.text)) == .text)
    }
}
