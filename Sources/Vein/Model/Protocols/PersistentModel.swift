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

import Foundation
import SQLiteDB
@_exported import ULID

/// A protocol that defines the structure and behavior of a class as a persistable entity.
///
/// It's recommended to not conform to this yourself, the `@Model` macro will generate conformance.
///
/// Vein models are thread-safe for reads and value field writes.
/// Concurrent writes to relationships are not yet recommended.
/// Vein does not yet update in memory models in reaction to on disk changes.
public protocol PersistentModel: AnyObject, Sendable {
    associatedtype LazyFields: Sendable, RawRepresentable where LazyFields.RawValue == String
    /// The name of the SQLite table associated with this model.
    static var schema: String { get }

    /// The unique 128-bit identifier for this instance.
    ///
    /// - Important: This ID is used to resolve relationships and is immutable
    /// once the object is inserted into a context.
    var id: ULID { get set }

    /// The current schema version of this model.
    /// Used by the migration system to determine if the database matches the code.
    static var version: ModelVersion { get }

    /// Internal flag used by the context during the deletion lifecycle.
    var _isPreparedForDeletion: Bool { get set }

    /// A closure invoked whenever a field value changes, used to trigger UI updates.
    var notifyOfChanges: () -> Void { get }

    var _fields: [any FieldBase] { get }
    var _relationships: [any PersistedRelationship] { get }
    static var _fieldInformation: [FieldInformation] { get }

    func _setupFields()

    nonisolated var _observers: Mutex<_ReferenceCountedObservers> { get }

    static var _inverseFields: [ObjectIdentifier: [String: String]] { get }

    static func _predicateInformation(for keyPath: PartialKeyPath<Self>) -> FieldInformation?

    var _updatedAt: Foundation.Date? { get set }

    var _clientID: String? { get set }

    var _isDeleted: Bool? { get set }

    var _context: Mutex<Vein.ManagedObjectContext?> { get }

    static var _veinIndexes: [[String]] { get }

    init(id: ULID, fields: [String: SQLiteValue])
}

extension PersistentModel {
    /// Convenience access to the ObjectIdentifier of the model's type.
    public static var typeIdentifier: ObjectIdentifier { ObjectIdentifier(Self.self) }
    /// Convenience access to the ObjectIdentifier of the model's type.
    public var typeIdentifier: ObjectIdentifier { ObjectIdentifier(Self.self) }
    public func _getSchema() -> String { Self.schema }

    /// Indicates whether the model is already managed by a context.
    /// `false` if the context is `nil`.
    public var isManaged: Bool {
        context != nil
    }

    /// The context the model instance is managed by.
    public var context: ManagedObjectContext? {
        get {
            _context.value
        }
        set {
            _context.value = newValue
        }
    }

    func extractPrimitiveState() -> PrimitiveState {
        var data = [String: Any]()

        for field in _fields {
            data[field.instanceKey] = field._persistableValue
        }

        return PrimitiveState(values: data)
    }

    func applyPrimitiveState(_ state: PrimitiveState) {
        for field in _fields {
            field._setStoreToCapturedState(state.values[field.instanceKey]!)
        }
    }

    internal func migrate(in context: Vein.ManagedObjectContext) throws(ManagedObjectContextError) {
        var builder = context._createSchema(Self.schema)
            .id()

        // Dropping first to not create `id` twice.
        for field in _fields.dropFirst() {
            field.migrate(on: &builder)
        }

        do {
            try builder.run()
            for indexGroup in Self._veinIndexes {
                let sql = IndexHelper.sql(for: indexGroup, on: Self.schema)
                if context.modelContainer.logConfiguration.sqlQueries {
                    ManagedObjectContext.logger.info("Creating index: '\(sql)'")
                }
                try context.connection.run(sql, [])
            }
            try context.registerMigration(schema: _getSchema(), version: Self.version)
        } catch let error as ManagedObjectContextError {
            throw error
        } catch let error as SQLiteDB.Result {
            throw error.parse()
        } catch { throw .other(message: error.localizedDescription) }
    }

    /// Performs an automatic migration for scenarios where nothing changed on this model.
    ///
    /// This method renames the table.
    /// - Throws: `ManagedObjectContextError.notInsideMigration` if called outside an active migration,
    ///   `.baseNotOlderThanDestination` if the destination model isn't newer, or
    ///   `.fieldMismatch` if the field sets differ, or any other error propagated while
    ///   renaming the schema or registering the migration.
    @MainActor
    public static func unchangedMigration(
        to newModel: any PersistentModel.Type,
        on context: ManagedObjectContext
    ) throws {
        guard context.isInActiveMigration.value else {
            throw ManagedObjectContextError
                .notInsideMigration("PersistentModel/unchangedMigration")
        }

        guard version < newModel.version else {
            throw ManagedObjectContextError
                .baseNotOlderThanDestination(Self.self, newModel)
        }

        guard Set(Self._fieldInformation) == Set(newModel._fieldInformation) else {
            throw ManagedObjectContextError.fieldMismatch(Self.self, newModel)
        }

        do {
            try context.renameSchema(schema, to: newModel.schema)
            try updateIndexes(to: newModel, on: context)
            try context.registerMigration(schema: newModel.schema, version: newModel.version)
        } catch let error as SQLiteDB.Result {
            let parsed = error.parse()
            switch parsed {
                case .noSuchTable: return
                default: throw parsed
            }
        }
    }

    /// Performs a drop of the table without replacement. Use when a model is no longer required.
    ///
    /// - Throws: `ManagedObjectContextError.notInsideMigration` if called outside an active migration,
    ///   or any error propagated from deleting the table.
    @MainActor
    public static func deleteMigration(
        on context: ManagedObjectContext
    ) throws {
        guard context.isInActiveMigration.value else {
            throw ManagedObjectContextError
                .notInsideMigration("PersistentModel/deleteMigration")
        }

        try context.deleteTable(schema)
    }

    /// Performs an automatic migration for scenarios where only optional fields were added.
    ///
    /// This method renames the table and appends new columns to the existing SQLite schema.
    /// - Throws: `ManagedObjectContextError.notInsideMigration` if called outside an active migration,
    ///   `.baseNotOlderThanDestination` if the destination model isn't newer,
    ///   `.destinationMustHaveOnlyAddedFields` if fields were removed or changed rather than only added,
    ///   `.automaticMigrationRequiresOnlyOptionalFieldsAdded` if any of the new fields are non-optional,
    ///   or any other error propagated while renaming the schema, adding columns, or registering the migration.
    ///
    /// This may not be the right method for you if one of the existing fields holds large data.
    /// New fields can only be added *after* the existing fields, so large data in the same row before the new field
    /// may cause slowdowns on queries including it, due to page overflows. The recommended method in these cases is
    /// fetch, transfer, insert, delete old.
    @MainActor
    public static func fieldsAddedMigration(
        to newModel: any PersistentModel.Type,
        on context: ManagedObjectContext
    ) throws {
        guard context.isInActiveMigration.value else {
            throw ManagedObjectContextError
                .notInsideMigration("PersistentModel/fieldsAddedMigration")
        }

        guard version < newModel.version else {
            throw ManagedObjectContextError
                .baseNotOlderThanDestination(Self.self, newModel)
        }

        let oldInformationSet = Set(Self._fieldInformation)
        let newInformationSet = Set(newModel._fieldInformation)

        let toAddInformation = newInformationSet.subtracting(oldInformationSet)

        guard
            Self._fieldInformation.count < newModel._fieldInformation.count,
            toAddInformation.count
            ==
            newInformationSet.count - oldInformationSet.count
        else {
            throw ManagedObjectContextError
                .destinationMustHaveOnlyAddedFields(Self.self, newModel)
        }

        guard
            !toAddInformation.contains(where: {
                !$0.typeName.isNull
            })
        else {
            throw ManagedObjectContextError
                .automaticMigrationRequiresOnlyOptionalFieldsAdded(Self.self, newModel)
        }

        do {
            try context.renameSchema(schema, to: newModel.schema)

            for information in toAddInformation {
                try information.addRetroactively(to: newModel.schema, on: context)
            }

            try updateIndexes(to: newModel, on: context)
            try context.registerMigration(schema: newModel.schema, version: newModel.version)
        } catch let error as SQLiteDB.Result {
            let parsed = error.parse()
            switch parsed {
                // Returning, because schema will be created on first Model insert
                // Therefore noSuchTable is acceptable here
                case .noSuchTable: return
                default: throw parsed
            }
        }
    }

    /// Automatically migrates a schema where only indexes changed.
    @MainActor
    @_spi(VeinTesting) public static func updateIndexes(
        to newModel: any PersistentModel.Type,
        on context: ManagedObjectContext
    ) throws {
        let oldIndexes = Set(Self._veinIndexes)
        let newIndexes = Set(newModel._veinIndexes)

        do {
            for index in oldIndexes {
                try context.connection
                    .run(IndexHelper.removeSQL(for: index, on: Self.schema))
            }

            for index in newIndexes {
                try context.connection
                    .run(IndexHelper.sql(for: index, on: newModel.schema))
            }
        } catch let error as SQLiteDB.Result {
            let parsed = error.parse()
            switch parsed {
                // Returning, because schema will be created on first Model insert
                // Therefore noSuchTable is acceptable here
                case .noSuchTable: return
                default: throw parsed
            }
        }
    }

    /// Populates lazy fields with pre-fetched data.
    func hydrate(with row: SQLiteDB.Row, fieldsToHydrate: [String]) {
        for field in self._fields
            where field.isLazy && fieldsToHydrate.contains(field.instanceKey)
        {
            guard let field = field as? any PersistedField else { continue }
            let sqliteValue = SQLiteValue(
                typeName: field.typeName,
                key: field.instanceKey,
                row: row
            )
            do {
                try field.hydrateIfUntouched(raw: sqliteValue)
            } catch {
                ManagedObjectContext.logger.warning(
                    """
                    Failed to hydrate lazy '\(field.instanceKey)' of '\(field._model?._getSchema() ?? "")' \
                    with error: \(error.localizedDescription)
                    """
                )
            }
        }
    }

    /// Populates lazy fields with prefetched data
    func hydrate(with data: [String: SQLiteValue]) {
        for field in self._fields where field.isLazy {
            guard let field = field as? any PersistedField else { continue }
            do {
                try field.hydrateIfUntouched(raw: data[field.instanceKey])
            } catch {
                ManagedObjectContext.logger.warning(
                    """
                    Failed to hydrate lazy '\(field.instanceKey)' of '\(field._model?._getSchema() ?? "")' \
                    with error: \(error.localizedDescription)
                    """
                )
            }
        }
    }

    /// Unloads a `LazyField`'s cached value unless it has unpersisted changes.
    /// Only works on managed models.
    ///
    /// Returns `true` if the value was removed, `false` if not, due to pending changes
    /// or `nil` if the model is unmanaged.
    public func unloadCache(of field: LazyFields) -> Bool? {
        let rawValue = field.rawValue
        // No-op on an unmanaged model, there's no cache from disc so there's nothing to unload.
        guard _context.mutate({ $0 != nil }) else { return nil }
        guard
            let target = _fields.first(where: { lazyField in lazyField.instanceKey == rawValue }),
            let persistedField = target as? any PersistedField
        else {
            // Should never happen for a managed model.
            #if DEBUG
                ManagedObjectContext.logger.warning(
                    """
                    Tried to unload '\(rawValue)' of \(_getSchema()), but couldn't find field. \
                    Please report this issue on GitHub: amethystsoft/vein
                    """
                )
            #endif
            return false
        }

        return persistedField._unloadIfUntouched()
    }
}

/// An interface for describing a specific version of a schema, including the models it contains.
public protocol VersionedSchema: Sendable {
    /// The version identifier for this specific schema snapshot.
    static var version: ModelVersion { get }

    /// The list of models included in this version.
    static var models: [any PersistentModel.Type] { get }
}

/// An interface for describing the evolution of a schema and how to migrate between specific versions.
public protocol SchemaMigrationPlan: Sendable {
    /// The migration stages, ordered chronologically from oldest to newest schema version.
    @MainActor
    static var stages: [MigrationStage] { get }

    /// The historical schemas, ordered chronologically from oldest to newest version.
    static var schemas: [VersionedSchema.Type] { get }
}
