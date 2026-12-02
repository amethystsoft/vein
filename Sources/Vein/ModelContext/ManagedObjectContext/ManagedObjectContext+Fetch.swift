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

import SQLiteDB
import ULID
import Foundation

extension ManagedObjectContext {
    /// Returns all models matching the predicate.
    nonisolated func _fetchAll<T: PersistentModel>(
        _ predicate: ModelPredicate<T>,
        sortingBy sortDescriptors: [SortRule<T>]?,
        eagerFetchingLazyFields: [T.LazyFields] = []
    ) throws(MOCError) -> [T] {
        do {
            let table = Table(T.schema).filter(predicate.sql)
            let lazyFieldNames = eagerFetchingLazyFields.map(\.rawValue)
            let eagerLoadedFields = T._fieldInformation
                .eagerLoadedIncludingOptionalLazy(lazyFieldNames)

            var fieldsToLoad = eagerLoadedFields.map(\.fetchExpressible)
            fieldsToLoad.append(SQLExpression<String>("id"))
            var select = table.select(fieldsToLoad)

            if let sortDescriptors {
                select = try select.order(sortDescriptors.map { try $0.expressible })
            }

            if modelContainer.logConfiguration.sqlQueries {
                Self.logger.info(
                    "Fetching \(T.self) with \nQuery: '\(select.expression.template)'\nBindings:\(select.expression.bindings)"
                )
            }

            var models = [T]()

            var currentlyDeleted = [ULID: any PersistentModel]()
            var currentlyInserted = [ULID: any PersistentModel]()
            var currentlyTouched = [ULID: any PersistentModel]()

            writeCache.mutate { inserted, touched, deleted, _ in
                currentlyInserted = inserted[T.typeIdentifier] ?? [:]
                currentlyTouched = touched[T.typeIdentifier] ?? [:]
                currentlyDeleted = deleted[T.typeIdentifier] ?? [:]
            }

            var results: AnySequence<Row>? = nil
            do {
                results = try connection.prepare(select)
            } catch let error as SQLiteDB.Result {
                switch error.parse() {
                    case .noSuchTable:
                        break
                    default: throw error
                }
            }
            var resultIDs = Set<ULID>()

            if let results {
                identityMap.batched { getTracked, startTracking in
                    var fields = [String: SQLiteValue]()
                    var lazyFields = [String: SQLiteValue]()
                    for row in results {
                        let id = ULID(ulidString: row[SQLExpression<String>("id")])!

                        if currentlyDeleted[id] != nil { continue }

                        if let alreadyTrackedModel = getTracked(T.self, id) {
                            if predicate.runtimeFilter(alreadyTrackedModel) {
                                models.append(alreadyTrackedModel)
                                resultIDs.insert(alreadyTrackedModel.id)

                                if !eagerFetchingLazyFields.isEmpty {
                                    alreadyTrackedModel.hydrate(
                                        with: row,
                                        fieldsToHydrate: lazyFieldNames
                                    )
                                }
                            }
                            continue
                        }

                        // Not removing values is safe, because they get overwritten anyway.
                        // It remains useful while the model initializer doesn't store the dictionary
                        // AND the function overwrites every field.
                        _sqliteValues(
                            from: row,
                            eagerLoadedFields: eagerLoadedFields,
                            fields: &fields,
                            lazyFields: &lazyFields
                        )

                        let model = T(id: id, fields: fields)
                        model.context = self
                        if !lazyFields.isEmpty {
                            model.hydrate(with: lazyFields)
                        }
                        models.append(model)
                        resultIDs.insert(model.id)
                        startTracking(model)
                    }
                }
            }

            for (_, insert) in currentlyInserted {
                if
                    !resultIDs.contains(insert.id),
                    let model = insert as? T,
                    predicate.runtimeFilter(model)
                {
                    models.append(model)
                    resultIDs.insert(model.id)
                }
            }

            for (_, touch) in currentlyTouched {
                if
                    !resultIDs.contains(touch.id),
                    let model = touch as? T,
                    predicate.runtimeFilter(model)
                { models.append(model) }
            }
            return models.sorted(using: sortDescriptors ?? [SortRule<T>(\.id)])
        } catch let error as ManagedObjectContextError {
            throw error
        } catch let error as SQLiteDB.Result {
            throw error.parse()
        } catch {
            throw .other(message: error.localizedDescription)
        }
    }

    /// Returns all models matching the predicate on DB, excludes models pending deletion
    nonisolated func _fetchAllWithoutPendingChanges<T: PersistentModel>(
        _ predicate: ModelPredicate<T>,
        sortingBy sortDescriptors: [SortRule<T>]?,
        fetchLimit: (limit: Int, offset: Int)?,
        eagerFetchingLazyFields: [T.LazyFields] = []
    ) throws(MOCError) -> [T] {
        do {
            let table = Table(T.schema).filter(predicate.sql)
            let lazyFieldNames = eagerFetchingLazyFields.map(\.rawValue)
            let eagerLoadedFields = T._fieldInformation
                .eagerLoadedIncludingOptionalLazy(lazyFieldNames)

            var fieldsToLoad = eagerLoadedFields.map(\.fetchExpressible)
            fieldsToLoad.append(SQLExpression<String>("id"))
            var select = table.select(fieldsToLoad)

            if let sortDescriptors {
                select = try select.order(sortDescriptors.map { try $0.expressible })
            }

            if let (limit, offset) = fetchLimit {
                select = select.limit(limit, offset: offset)
            }

            if modelContainer.logConfiguration.sqlQueries {
                Self.logger.info(
                    "Fetching \(T.self) with \nQuery: '\(select.expression.template)'\nBindings:\(select.expression.bindings)"
                )
            }

            var models = [T]()

            var currentlyDeleted = [ULID: any PersistentModel]()

            writeCache.mutate { _, _, deleted, _ in
                currentlyDeleted = deleted[T.typeIdentifier] ?? [:]
            }

            var results: AnySequence<Row>? = nil
            do {
                results = try connection.prepare(select)
            } catch let error as SQLiteDB.Result {
                switch error.parse() {
                    case .noSuchTable:
                        break
                    default: throw error
                }
            }
            var resultIDs = Set<ULID>()

            if let results {
                identityMap.batched { getTracked, startTracking in
                    var fields = [String: SQLiteValue]()
                    var lazyFields = [String: SQLiteValue]()

                    for row in results {
                        let id = ULID(ulidString: row[SQLExpression<String>("id")])!

                        if currentlyDeleted[id] != nil { continue }

                        if let alreadyTrackedModel = getTracked(T.self, id) {
                            models.append(alreadyTrackedModel)
                            resultIDs.insert(alreadyTrackedModel.id)

                            if !eagerFetchingLazyFields.isEmpty {
                                alreadyTrackedModel.hydrate(
                                    with: row,
                                    fieldsToHydrate: lazyFieldNames
                                )
                            }
                            continue
                        }

                        // Not removing values is safe, because they get overwritten anyway.
                        // It remains useful while the model initializer doesn't store the dictionary
                        // AND the function overwrites every field.
                        _sqliteValues(
                            from: row,
                            eagerLoadedFields: eagerLoadedFields,
                            fields: &fields,
                            lazyFields: &lazyFields
                        )

                        let model = T(id: id, fields: fields)
                        model.context = self
                        if !lazyFields.isEmpty {
                            model.hydrate(with: lazyFields)
                        }
                        models.append(model)
                        resultIDs.insert(model.id)
                        startTracking(model)
                    }
                }
            }

            return models.sorted(using: sortDescriptors ?? [SortRule<T>(\.id)])
        } catch let error as ManagedObjectContextError {
            throw error
        } catch let error as SQLiteDB.Result {
            throw error.parse()
        } catch {
            throw .other(message: error.localizedDescription)
        }
    }

    @inline(always)
    nonisolated func _sqliteValues(
        from row: SQLiteDB.Row,
        eagerLoadedFields: [FieldInformation],
        fields: inout [String: SQLiteValue],
        lazyFields: inout [String: SQLiteValue]
    ) {
        for field in eagerLoadedFields {
            let value = SQLiteValue(
                typeName: field.typeName,
                key: field.key,
                row: row
            )
            if field.eagerLoaded {
                fields[field.key] = value
            } else {
                lazyFields[field.key] = value
            }
        }
    }

    nonisolated func _fetchSingleProperty<Field: PersistedField>(field: Field) throws(MOCError)
        -> Field.WrappedType.PersistentRepresentation
    {
        typealias T = Field.WrappedType
        guard let key = field.key else {
            if let model = field.model {
                throw MOCError
                    .keyMissing(
                        message: "raised by schema \(model._getSchema()) on property of type '\(T.self)'"
                    )
            } else {
                throw MOCError
                    .keyMissing(message: "raised by unknown schema on property of type '\(T.self)'")
            }
        }
        guard let model = field.model
        else {
            throw MOCError.modelReference(message: "raised by field with property name '\(key)'")
        }

        let table = Table(model._getSchema())
            .filter(SQLExpression<String>("id") == model.id.ulidString)
        let select = table.select(distinct: [field.fetchExpressible]).limit(1)

        if modelContainer.logConfiguration.sqlQueries {
            // swiftlint:disable line_length
            Self.logger.info(
                "Fetching \(field.instanceKey) of \(model._getSchema()) with \nQuery: '\(select.expression.template)'\nBindings:\(select.expression.bindings)"
            )
            // swiftlint:enable line_length
        }

        do {
            for row in try connection.prepare(select) {
                return field.decode(row)
            }
            throw MOCError
                .unexpectedlyEmptyResult(
                    message: "raised by field with property name '\(key)' of Model '\(model._getSchema())' with id \(model.id.ulidString)"
                )
        } catch let error as ManagedObjectContextError {
            throw error
        } catch let error as SQLiteDB.Result {
            throw error.parse()
        } catch {
            throw .other(message: error.localizedDescription)
        }
    }

    nonisolated func getAllStoredSchemas() throws -> [String] {
        let tables = try connection.schema.objectDefinitions(type: .table)
        return tables.map(\.name).filter {
            [
                MigrationTable.schema,
                SystemTable.schema
            ].contains($0) == false &&
                !$0.starts(with: "sqlite_")
        }
    }

    nonisolated func getNonEmptySchemas() throws -> [String] {
        let tables = try connection.schema.objectDefinitions(type: .table)
        let filtered = tables.map(\.name).filter {
            [
                MigrationTable.schema,
                SystemTable.schema
            ].contains($0) == false &&
                !$0.starts(with: "sqlite_")
        }

        var nonEmpty = [String]()
        for table in filtered {
            guard try connection.scalar(Table(table).count) > 0 else { continue }
            nonEmpty.append(table)
        }

        return nonEmpty
    }
}
