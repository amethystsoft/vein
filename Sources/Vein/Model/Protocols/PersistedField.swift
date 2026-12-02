/// This is mostly an implementation detail, currently making your own fields is not supported.
public protocol PersistedField: Sendable, FieldBase {
    var wrappedValue: WrappedType { get set }

    /// Hydrate a field if it doesn't have in memory changes
    /// Default implementation is a no-op.
    func hydrateIfUntouched(raw: SQLiteValue?) throws

    /// [DO NOT CALL DIRECTLY] Remove the cached data if it doesn't have unpersisted changes.
    /// Only does something on LazyField, everything else is a no-op.
    ///
    /// Returns `true` if something was removed and `false` if not.
    /// Default implementation returns `true`.
    func _unloadIfUntouched() -> Bool
}

extension PersistedField {
    public func hydrateIfUntouched(raw: SQLiteValue?) throws {}

    public func _unloadIfUntouched() -> Bool { true }

    var typeName: SQLiteTypeName {
        WrappedType.sqliteTypeName
    }
}
