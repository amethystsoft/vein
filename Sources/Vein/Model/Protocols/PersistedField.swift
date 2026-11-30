/// This is mostly an implementation detail, currently making your own fields is not supported.
public protocol PersistedField: Sendable, FieldBase {
    var wrappedValue: WrappedType { get set }

    /// Hydrate a field if it doesn't have in memory changes
    /// Default implementation is a no-op.
    func hydrateIfUntouched(raw: SQLiteValue?) throws
}

extension PersistedField {
    public func hydrateIfUntouched(raw: SQLiteValue?) throws {}

    var typeName: SQLiteTypeName {
        WrappedType.sqliteTypeName
    }
}
