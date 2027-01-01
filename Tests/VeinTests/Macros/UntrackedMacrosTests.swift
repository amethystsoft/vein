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
    "Relationship": MacroSpec(type: RelationshipMarkerMacro.self),
    "Untracked": MacroSpec(type: UntrackedMacro.self)
]

@Suite
struct UntrackedMacrosTests {
    var sharedSuffix: String {
        MacrosTests._sharedSuffix
    }
    #if TEST_SWIFTUI
        let accessor = """
            willSet {
                        notifyOfChanges()
                    }
            """
    #else
        let accessor = """
            didSet {
                        notifyOfChanges()
                    }
            """
    #endif

    @Test
    func `untracked is not tracked`() async throws {
        assertMacroExpansion(
            """
            @Model
            final class Test {
                @Untracked
                var untrackedCounter = 1
                var test: String
            }
            """,
            expandedSource: #"""
                final class Test {
                    var untrackedCounter = 1 {
                        \#(accessor)
                    }
                    @Vein.Field
                    var test: String

                    /// The primary ID of the object.
                    /// Gets  used to reference models in relationships.
                    /// Immutable after insertion into the context.
                    @Vein.PrimaryKey
                    var id: Vein.ULID = ULID()

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _updatedAt: Foundation.Date?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _clientID: String?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isDeleted: Bool? = false

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isSynced: Bool? = false

                    required init(id: Vein.ULID, fields: [String: Vein.SQLiteValue]) {
                        self.id = id
                        self.test = try! String.init(
                            fromPersistent: String.PersistentRepresentation.decode(
                                sqliteValue: fields["test"]!
                            )
                        )!
                        
                        _setupFields()
                    }

                    let _observers = Vein.Mutex(Vein._ReferenceCountedObservers())

                    /// Sets required properties for @Field values.
                    /// Gets generated automatically by @Model.
                    public func _setupFields() {
                        self._test._model = self
                        self._test._key = "test"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._id._model = self
                    }

                    let _context = Vein.Mutex<Vein.ManagedObjectContext?>(nil)

                    /// Whether a model is prepared to be deleted.
                    ///
                    /// Reading this variable is safe, but it should never be set outside of Vein.
                    var _isPreparedForDeletion = false

                    var _fields: [any Vein.FieldBase] {
                        [
                            self._id,
                            self._test,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "Models need to be enclosed in a VersionedSchema enum. Otherwise they will not function correctly.",
                    line: 1,
                    column: 1
                )
            ],
            macroSpecs: testMacros,
            failureHandler: { spec in
                Issue.record("\(spec.message)")
            }
        )
    }

    @Test
    func `diagnostics work as expected`() async throws {
        assertMacroExpansion(
            """
            @Model
            final class Test {
                @Field
                @Untracked
                var untrackedCounter = 1

                @MainActor
                @_spi(Test)
                @available(macOS 13.0, *)
                @Untracked
                public var mainActorUntracked = 1

                @Untracked(notifyUI: (false))
                private nonisolated var weirdNotifyUI = 1
                var test: String
            }
            """,
            expandedSource: #"""
                final class Test {
                    @Field
                    var untrackedCounter = 1 {
                        \#(accessor)
                    }

                    @MainActor
                    @_spi(Test)
                    @available(macOS 13.0, *)
                    public var mainActorUntracked = 1 {
                        \#(accessor)
                    }
                    private nonisolated var weirdNotifyUI = 1 {
                        \#(accessor)
                    }
                    @Vein.Field
                    var test: String

                    /// The primary ID of the object.
                    /// Gets  used to reference models in relationships.
                    /// Immutable after insertion into the context.
                    @Vein.PrimaryKey
                    var id: Vein.ULID = ULID()

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _updatedAt: Foundation.Date?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _clientID: String?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isDeleted: Bool? = false

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isSynced: Bool? = false

                    required init(id: Vein.ULID, fields: [String: Vein.SQLiteValue]) {
                        self.id = id
                        self.test = try! String.init(
                            fromPersistent: String.PersistentRepresentation.decode(
                                sqliteValue: fields["test"]!
                            )
                        )!
                        
                        _setupFields()
                    }

                    let _observers = Vein.Mutex(Vein._ReferenceCountedObservers())

                    /// Sets required properties for @Field values.
                    /// Gets generated automatically by @Model.
                    public func _setupFields() {
                        self._test._model = self
                        self._test._key = "test"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._id._model = self
                    }

                    let _context = Vein.Mutex<Vein.ManagedObjectContext?>(nil)

                    /// Whether a model is prepared to be deleted.
                    ///
                    /// Reading this variable is safe, but it should never be set outside of Vein.
                    var _isPreparedForDeletion = false

                    var _fields: [any Vein.FieldBase] {
                        [
                            self._id,
                            self._test,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "'@Untracked' cannot be combined with other macros or property wrappers on the same property.",
                    line: 4,
                    column: 5
                ),
                DiagnosticSpec(
                    message: "'@Untracked' only supports 'true' or 'false' as parameters for 'notifyUI'. Defaulting to 'true'.",
                    line: 13,
                    column: 5,
                    severity: .warning
                ),
                DiagnosticSpec(
                    message: "Models need to be enclosed in a VersionedSchema enum. Otherwise they will not function correctly.",
                    line: 1,
                    column: 1
                ),
            ],
            macroSpecs: testMacros,
            failureHandler: { spec in
                Issue.record("\(spec.message)")
            }
        )
    }

    @Test
    func `notifyUI parameter is respected`() async throws {
        assertMacroExpansion(
            """
            @Model
            final class Test {
                @Untracked(notifyUI: false)
                var untrackedNotNotifying = 1
                @Untracked(notifyUI: true)
                var untrackedNotifying = 1
                var test: String
            }
            """,
            expandedSource: #"""
                final class Test {
                    var untrackedNotNotifying = 1
                    var untrackedNotifying = 1 {
                        \#(accessor)
                    }
                    @Vein.Field
                    var test: String

                    /// The primary ID of the object.
                    /// Gets  used to reference models in relationships.
                    /// Immutable after insertion into the context.
                    @Vein.PrimaryKey
                    var id: Vein.ULID = ULID()

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _updatedAt: Foundation.Date?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _clientID: String?

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isDeleted: Bool? = false

                    @Vein.LazyField(suppressUIUpdates: true)
                    var _isSynced: Bool? = false

                    required init(id: Vein.ULID, fields: [String: Vein.SQLiteValue]) {
                        self.id = id
                        self.test = try! String.init(
                            fromPersistent: String.PersistentRepresentation.decode(
                                sqliteValue: fields["test"]!
                            )
                        )!
                        
                        _setupFields()
                    }

                    let _observers = Vein.Mutex(Vein._ReferenceCountedObservers())

                    /// Sets required properties for @Field values.
                    /// Gets generated automatically by @Model.
                    public func _setupFields() {
                        self._test._model = self
                        self._test._key = "test"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._id._model = self
                    }

                    let _context = Vein.Mutex<Vein.ManagedObjectContext?>(nil)

                    /// Whether a model is prepared to be deleted.
                    ///
                    /// Reading this variable is safe, but it should never be set outside of Vein.
                    var _isPreparedForDeletion = false

                    var _fields: [any Vein.FieldBase] {
                        [
                            self._id,
                            self._test,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "Models need to be enclosed in a VersionedSchema enum. Otherwise they will not function correctly.",
                    line: 1,
                    column: 1
                ),
            ],
            macroSpecs: testMacros,
            failureHandler: { spec in
                Issue.record("\(spec.message)")
            }
        )
    }
}
