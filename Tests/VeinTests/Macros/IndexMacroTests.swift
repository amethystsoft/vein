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

import Foundation
import Testing
import SwiftSyntaxMacrosGenericTestSupport
import SwiftSyntaxMacros
import SwiftSyntaxMacroExpansion
#if TEST_SWIFTUI
    @_spi(VeinTesting) @testable import VeinSwiftUIMacros
#elseif TEST_SCUI
    @_spi(VeinTesting) @testable import VeinSCUIMacros
#else
    @_spi(VeinTesting) @testable import VeinCoreMacros
#endif

fileprivate let testMacros: [String: MacroSpec] = [
    "Model": MacroSpec(type: ModelMacro.self),
    "Index": MacroSpec(type: IndexMacro.self),
    "Relationship": MacroSpec(type: RelationshipMarkerMacro.self)
]

@Suite
struct IndexMacroTests {
    var sharedSuffix: String {
        MacrosTests._sharedSuffix
    }

    @Test
    func `index expands correctly`() async throws {
        assertMacroExpansion(
            #"""
            @Model
            final class Test {
                #Index<Test>(
                    [\.test],
                    [\.test, \.child],
                    [\.child, \.test],
                    [\.test2, \.test1],
                    [\.child],
                    [\.references], 
                    [],
                    [\.test],
                    [\.test1, \.test1],
                    [\.test, \.child]
                )
                var test: String
                @Field
                var test1: Int
                @LazyField
                var test2: Data?
                @Relationship(inverse: \Child.parent)
                var child: Child?
                @Relationship
                var references: [Reference]
            }
            """#,
            expandedSource: #"""
                final class Test {
                    @Vein.Field
                    var test: String
                    @Field
                    var test1: Int
                    @LazyField
                    var test2: Data?
                    @Vein._OneRelationship(inverse: "parent")
                    var child: Child?
                    @Vein._ManyRelationship()
                    var references: [Reference]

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
                        self.test1 = try! Int.init(
                            fromPersistent: Int.PersistentRepresentation.decode(
                                sqliteValue: fields["test1"]!
                            )
                        )!
                        self._child._persistableValue = try! ULID?.init(
                            fromPersistent: ULID?.PersistentRepresentation.decode(
                                sqliteValue: fields["child"]!
                            )
                        )!
                        self._references._persistableValue = try! [ULID].init(
                            fromPersistent: [ULID].PersistentRepresentation.decode(
                                sqliteValue: fields["references"]!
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
                        self._test1._model = self
                        self._test1._key = "test1"
                        self._child._model = self
                        self._child._key = "child"
                        self._references._model = self
                        self._references._key = "references"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._test2._model = self
                        self._test2._key = "test2"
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
                            self._test1,
                            self._child,
                            self._references,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt,
                            self._test2
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            self._child,
                            self._references
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        map[ObjectIdentifier(Child.self), default: [:]]["parent"] = "child"
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test2: Vein.FieldInformation(Data?.sqliteTypeName, "test2", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.test1: Vein.FieldInformation(Int.sqliteTypeName, "test1", true)
                            case \.child: Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one)
                            case \.references: Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(Data?.sqliteTypeName, "test2", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true),
                        Vein.FieldInformation(Int.sqliteTypeName, "test1", true),
                        Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one),
                        Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                    ]

                    static let _veinIndexes: [[String]] = [
                        ["child"],
                        ["child", "test"],
                        ["references"],
                        ["test"],
                        ["test", "child"],
                        ["test1"],
                        ["test2", "test1"]
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                        case test2
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "'test1' was repeated, this is not allowed.",
                    line: 12,
                    column: 21
                ),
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
    func `multiple index declarations fail`() async throws {
        assertMacroExpansion(
            #"""
            @Model
            final class Test {
                #Index<Test>()
                #Index<Test>()
                var test: String
                @Field
                var test1: Int
                @LazyField
                var test2: Data?
                @Relationship(inverse: \Child.parent)
                var child: Child?
                @Relationship
                var references: [Reference]
            }
            """#,
            expandedSource: #"""
                final class Test {
                    @Vein.Field
                    var test: String
                    @Field
                    var test1: Int
                    @LazyField
                    var test2: Data?
                    @Vein._OneRelationship(inverse: "parent")
                    var child: Child?
                    @Vein._ManyRelationship()
                    var references: [Reference]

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
                        self.test1 = try! Int.init(
                            fromPersistent: Int.PersistentRepresentation.decode(
                                sqliteValue: fields["test1"]!
                            )
                        )!
                        self._child._persistableValue = try! ULID?.init(
                            fromPersistent: ULID?.PersistentRepresentation.decode(
                                sqliteValue: fields["child"]!
                            )
                        )!
                        self._references._persistableValue = try! [ULID].init(
                            fromPersistent: [ULID].PersistentRepresentation.decode(
                                sqliteValue: fields["references"]!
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
                        self._test1._model = self
                        self._test1._key = "test1"
                        self._child._model = self
                        self._child._key = "child"
                        self._references._model = self
                        self._references._key = "references"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._test2._model = self
                        self._test2._key = "test2"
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
                            self._test1,
                            self._child,
                            self._references,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt,
                            self._test2
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            self._child,
                            self._references
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        map[ObjectIdentifier(Child.self), default: [:]]["parent"] = "child"
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test2: Vein.FieldInformation(Data?.sqliteTypeName, "test2", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.test1: Vein.FieldInformation(Int.sqliteTypeName, "test1", true)
                            case \.child: Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one)
                            case \.references: Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(Data?.sqliteTypeName, "test2", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true),
                        Vein.FieldInformation(Int.sqliteTypeName, "test1", true),
                        Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one),
                        Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                        case test2
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "Macro 'Model' doesn't support multiple index declaration macros.",
                    line: 4,
                    column: 5
                ),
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
    func `Reference to other model fails`() async throws {
        assertMacroExpansion(
            #"""
            @Model
            final class Test {
                #Index<Test1>()
                var test: String
                @Field
                var test1: Int
                @LazyField
                var test2: Data?
                @Relationship(inverse: \Child.parent)
                var child: Child?
                @Relationship
                var references: [Reference]
            }
            """#,
            expandedSource: #"""
                final class Test {
                    @Vein.Field
                    var test: String
                    @Field
                    var test1: Int
                    @LazyField
                    var test2: Data?
                    @Vein._OneRelationship(inverse: "parent")
                    var child: Child?
                    @Vein._ManyRelationship()
                    var references: [Reference]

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
                        self.test1 = try! Int.init(
                            fromPersistent: Int.PersistentRepresentation.decode(
                                sqliteValue: fields["test1"]!
                            )
                        )!
                        self._child._persistableValue = try! ULID?.init(
                            fromPersistent: ULID?.PersistentRepresentation.decode(
                                sqliteValue: fields["child"]!
                            )
                        )!
                        self._references._persistableValue = try! [ULID].init(
                            fromPersistent: [ULID].PersistentRepresentation.decode(
                                sqliteValue: fields["references"]!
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
                        self._test1._model = self
                        self._test1._key = "test1"
                        self._child._model = self
                        self._child._key = "child"
                        self._references._model = self
                        self._references._key = "references"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._test2._model = self
                        self._test2._key = "test2"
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
                            self._test1,
                            self._child,
                            self._references,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt,
                            self._test2
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            self._child,
                            self._references
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        map[ObjectIdentifier(Child.self), default: [:]]["parent"] = "child"
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test2: Vein.FieldInformation(Data?.sqliteTypeName, "test2", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.test1: Vein.FieldInformation(Int.sqliteTypeName, "test1", true)
                            case \.child: Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one)
                            case \.references: Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(Data?.sqliteTypeName, "test2", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true),
                        Vein.FieldInformation(Int.sqliteTypeName, "test1", true),
                        Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one),
                        Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                        case test2
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "Generic argument must match enclosing model type.",
                    line: 3,
                    column: 5
                ),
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
    func `reference to non-field property fails`() async throws {
        assertMacroExpansion(
            #"""
            @Model
            final class Test {
                #Index<Test>([\.wow, \.thing])
                let thing = UUID()
                var test: String
                @Field
                var test1: Int
                @LazyField
                var test2: Data?
                @Relationship(inverse: \Child.parent)
                var child: Child?
                @Relationship
                var references: [Reference]
            }
            """#,
            expandedSource: #"""
                final class Test {
                    let thing = UUID()
                    @Vein.Field
                    var test: String
                    @Field
                    var test1: Int
                    @LazyField
                    var test2: Data?
                    @Vein._OneRelationship(inverse: "parent")
                    var child: Child?
                    @Vein._ManyRelationship()
                    var references: [Reference]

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
                        self.test1 = try! Int.init(
                            fromPersistent: Int.PersistentRepresentation.decode(
                                sqliteValue: fields["test1"]!
                            )
                        )!
                        self._child._persistableValue = try! ULID?.init(
                            fromPersistent: ULID?.PersistentRepresentation.decode(
                                sqliteValue: fields["child"]!
                            )
                        )!
                        self._references._persistableValue = try! [ULID].init(
                            fromPersistent: [ULID].PersistentRepresentation.decode(
                                sqliteValue: fields["references"]!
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
                        self._test1._model = self
                        self._test1._key = "test1"
                        self._child._model = self
                        self._child._key = "child"
                        self._references._model = self
                        self._references._key = "references"
                        self.__clientID._model = self
                        self.__clientID._key = "_clientID"
                        self.__isDeleted._model = self
                        self.__isDeleted._key = "_isDeleted"
                        self.__isSynced._model = self
                        self.__isSynced._key = "_isSynced"
                        self.__updatedAt._model = self
                        self.__updatedAt._key = "_updatedAt"
                        self._test2._model = self
                        self._test2._key = "test2"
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
                            self._test1,
                            self._child,
                            self._references,
                            self.__clientID,
                            self.__isDeleted,
                            self.__isSynced,
                            self.__updatedAt,
                            self._test2
                        ]
                    }

                    var _relationships: [any Vein.PersistedRelationship] {
                        [
                            self._child,
                            self._references
                        ]
                    }

                    static let _inverseFields = {
                        var map = [ObjectIdentifier: [String: String]]()
                        map[ObjectIdentifier(Child.self), default: [:]]["parent"] = "child"
                        return map
                    }()

                    static func _predicateInformation(for keyPath: PartialKeyPath<Test>) -> Vein.FieldInformation? {
                        switch keyPath {
                            case \._clientID: Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false)
                            case \._isDeleted: Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false)
                            case \._isSynced: Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false)
                            case \._updatedAt: Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false)
                            case \.test2: Vein.FieldInformation(Data?.sqliteTypeName, "test2", false)
                            case \.test: Vein.FieldInformation(String.sqliteTypeName, "test", true)
                            case \.test1: Vein.FieldInformation(Int.sqliteTypeName, "test1", true)
                            case \.child: Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one)
                            case \.references: Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                            case \.id: Vein.FieldInformation(ULID.sqliteTypeName, "id", true)
                            default: nil
                        }
                    }

                    static let _fieldInformation: [Vein.FieldInformation] = [
                        Vein.FieldInformation(String?.sqliteTypeName, "_clientID", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isDeleted", false),
                        Vein.FieldInformation(Bool?.sqliteTypeName, "_isSynced", false),
                        Vein.FieldInformation(Foundation.Date?.sqliteTypeName, "_updatedAt", false),
                        Vein.FieldInformation(Data?.sqliteTypeName, "test2", false),
                        Vein.FieldInformation(String.sqliteTypeName, "test", true),
                        Vein.FieldInformation(Int.sqliteTypeName, "test1", true),
                        Vein.FieldInformation(ULID?.sqliteTypeName, "child", true, Child.self, .one),
                        Vein.FieldInformation([ULID].sqliteTypeName, "references", true, Reference.self, .many)
                    ]

                    static let _veinIndexes: [[String]] = [
                        
                    ]

                    typealias LazyFields = _LazyFields

                    enum _LazyFields: String {
                        case _clientID
                        case _isDeleted
                        case _isSynced
                        case _updatedAt
                        case test2
                    }

                    \#(sharedSuffix)
                """#,
            diagnostics: [
                DiagnosticSpec(
                    message: "'wow' is not a valid field of 'Test'.",
                    line: 3,
                    column: 21
                ),
                DiagnosticSpec(
                    message: "'thing' is not a valid field of 'Test'.",
                    line: 3,
                    column: 28
                ),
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
}
