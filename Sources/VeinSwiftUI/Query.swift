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

#if canImport(SwiftUI)
    import SwiftUI
    import Combine
    import Logging
    import Vein

    /// Fetches all instances of the attached model type matching the provided Predicate.
    @MainActor
    @propertyWrapper
    public struct Query<M: PersistentModel>: DynamicProperty {
        public typealias WrappedType = [M]
        @StateObject var queryObserver: QueryObserver<M>
        #if SwiftDataCompat
            @Environment(\.veinContext) var context
        #else
            @Environment(\.modelContext) var context
        #endif

        let sortDescriptors: [SortRule<M>]

        public var wrappedValue: [M] {
            if let results = queryObserver.results {
                return results.sorted(using: sortDescriptors)
            }
            if queryObserver.results == nil && queryObserver.primaryObserver == nil {
                queryObserver.initialize(with: context)
            }
            return (queryObserver.primaryObserver?.results ?? queryObserver.results ?? [])
                .sorted(using: sortDescriptors)
        }

        @available(macOS 14, iOS 17, tvOS 17, macCatalyst 17, *)
        public init(
            _ predicate: Predicate<M>,
            sortBy descriptors: [SortRule<M>] = [SortRule<M>(\.id)]
        ) {
            do {
                let modelPredicate = try ModelPredicate(predicate)
                self._queryObserver = StateObject(wrappedValue: QueryObserver(modelPredicate))
                self.sortDescriptors = descriptors
            } catch {
                fatalError(
                    "Creating ModelPredicate from predicate '\(predicate.expression)' failed with: \(error.localizedDescription)"
                )
            }
        }

        #if VeinFilter
            public init(
                _ predicate: Filter1<M>,
                sortBy descriptors: [SortRule<M>] = [SortRule<M>(\.id)]
            ) {
                do {
                    let modelPredicate = try ModelPredicate(predicate)
                    self._queryObserver = StateObject(wrappedValue: QueryObserver(modelPredicate))
                    self.sortDescriptors = descriptors
                } catch {
                    fatalError(
                        "Creating ModelPredicate from predicate '\(predicate.expression)' failed with: \(error.localizedDescription)"
                    )
                }
            }
        #endif

        public init(
            _ predicate: ModelPredicate<M> = ModelPredicate<M>.all,
            sortBy descriptors: [SortRule<M>] = [SortRule<M>(\.id)]
        ) {
            self._queryObserver = StateObject(wrappedValue: QueryObserver<M>(predicate))
            self.sortDescriptors = descriptors
        }
    }

    package final class QueryObserver<M: PersistentModel>: ObservableObject, @unchecked Sendable {
        var id = UUID()
        typealias ModelType = M
        public let objectWillChange = PassthroughSubject<Void, Never>()
        static var logger: Logger { Logger(label: "Vein.QueryObserver<\(M.self)>") }

        package let enclosingObservers = Mutex([UUID: () -> Void]())

        var primaryObserver: (any QueryObserverProtocol<M>)?

        let predicate: ModelPredicate<M>

        public var usedPredicate: any AnyPredicateBuilder { predicate }

        @MainActor
        package var results: [M]? = nil

        @MainActor
        func initialize(with context: ManagedObjectContext) {
            guard results == nil && primaryObserver == nil else { return }

            guard let primary = context.getOrCreateQueryObserver(
                for: M.typeIdentifier,
                predicate.identity,
                createWith: {
                    return self
                }
            ) as? (any QueryObserverProtocol<M>) else {
                fatalError(
                    "Type mismatch: expected QueryObserverProtocol<\(M.self)>, got incompatible observer"
                )
            }

            if primary !== self {
                self.primaryObserver = primary
                primary.enclosingObservers.mutate { observers in
                    observers[id] = { [weak self] in
                        self?.objectWillChange.send()
                    }
                }
            } else {
                fetchInitialResults(with: context)
            }
        }

        @MainActor
        private func fetchInitialResults(with context: ManagedObjectContext) {
            do {
                let initialResults = try context.fetchAll(predicate)
                self.results = initialResults
            } catch {
                if context.modelContainer.logConfiguration.modelContextErrors {
                    Self.logger
                        .error(
                            "Failed to fetch initial query results: \(error.localizedDescription)"
                        )
                }
                self.results = []
            }
        }

        @MainActor
        package func append(_ models: [M]) {
            // there is only one Query instance kept in the context for the same filter.
            // this triggers view updates on any other Query oberservers using the registered
            // Query as their source
            publishToEnclosingObserver()
            objectWillChange.send()
            results?.append(contentsOf: models.filter {
                return predicate.runtimeFilter($0)
            })
        }

        @MainActor
        package func appendAny(_ models: [AnyObject]) {
            guard let typedModels = models as? [M] else { return }
            append(typedModels)
        }

        package init(_ predicate: ModelPredicate<M>) {
            self.predicate = predicate
        }

        @MainActor
        package func handleUpdate(_ model: any PersistentModel, matchedBeforeChange: Bool) {
            guard let model = model as? ModelType else { return }

            let matchesNow = predicate.runtimeFilter(model)
            guard matchesNow || matchedBeforeChange else { return }

            publishToEnclosingObserver()
            objectWillChange.send()

            if matchesNow {
                if !matchedBeforeChange {
                    results?.append(model)
                }
            } else if matchedBeforeChange {
                results?.removeAll(where: { $0.id == model.id })
            }
        }

        @MainActor
        package func doesMatch(_ model: any PersistentModel) -> Bool {
            guard let model = model as? ModelType else { return false }
            return predicate.runtimeFilter(model)
        }

        @MainActor
        package func remove(_ model: any PersistentModel) {
            guard let model = model as? ModelType else { return }
            publishToEnclosingObserver()
            objectWillChange.send()
            results?.removeAll(where: { $0.id == model.id })
        }

        func publishToEnclosingObserver() {
            let observers = enclosingObservers.mutate { $0.values }
            for publish in observers {
                publish()
            }
        }

        deinit {
            guard let primaryObserver else { return }
            primaryObserver.enclosingObservers.mutate { observers in
                observers[id] = nil
            }
        }
    }

    extension QueryObserver: @MainActor QueryObserverProtocol {}

    public struct ContainerKey: EnvironmentKey {
        public static let defaultValue: Vein.ModelContainer? = nil
    }

    extension EnvironmentValues {
        #if SwiftDataCompat
            public var veinContainer: Vein.ModelContainer? {
                get {
                    self[ContainerKey.self]
                }
                set { self[ContainerKey.self] = newValue }
            }
        #else
            public var modelContainer: Vein.ModelContainer? {
                get {
                    self[ContainerKey.self]
                }
                set { self[ContainerKey.self] = newValue }
            }
        #endif
    }

    extension EnvironmentValues {
        #if SwiftDataCompat
            public var veinContext: ManagedObjectContext {
                guard let container = veinContainer else {
                    fatalError(
                        "Tried to access 'EnvironmentValues.modelContainer' without it being set in the environment."
                    )
                }
                return container.context
            }
        #else
            public var modelContext: ManagedObjectContext {
                guard let container = modelContainer else {
                    fatalError(
                        "Tried to access 'EnvironmentValues.modelContainer' without it being set in the environment."
                    )
                }
                return container.context
            }
        #endif
    }

    public struct VeinContainer<Content: View>: View {
        #if SwiftDataCompat
            @Environment(\.veinContainer) private var container
        #else
            @Environment(\.modelContainer) private var container
        #endif
        @State private var isInitialized: Bool = false
        @State var error: Error?
        private let content: () -> Content
        static var logger: Logger { Logger(label: "Vein.VeinContainer") }

        public init(@ViewBuilder content: @escaping () -> Content ) {
            self.content = content
        }

        public var body: some View {
            if container != nil, isInitialized {
                content()
            } else if let container = container {
                if let error = error as? LocalizedError {
                    Text("An error occurred while migrating database:").font(.title3)
                    if let errorDescription = error.errorDescription {
                        Text(errorDescription).foregroundStyle(.red)
                    }
                    if let failureReason = error.failureReason {
                        Text(failureReason).foregroundStyle(.secondary)
                    }
                    if let recoverySuggestion = error.recoverySuggestion {
                        Text(recoverySuggestion).foregroundStyle(.secondary)
                    }
                } else if let error {
                    Text("An error occurred while migrating database:").font(.title3)
                    Text(error.localizedDescription).foregroundStyle(.red)
                } else {
                    ProgressView()
                        .task {
                            do {
                                try container.migrate()
                                isInitialized = true
                            } catch {
                                self.error = error
                                if container.logConfiguration.modelContextErrors {
                                    // swiftlint:disable line_length
                                    Self.logger
                                        .error(
                                            "An error occurred during migration of ModelContainer with version \(container.versionedSchema) and MigrationPlan \(container.migration): \(error.localizedDescription)"
                                        )
                                    // swiftlint:enable line_length
                                }
                            }
                        }
                }
            } else {
                ProgressView()
            }
        }
    }

    extension VeinContainer {
        public func modelContainer(_ container: Vein.ModelContainer) -> some View {
            #if SwiftDataCompat
                self.environment(\.veinContainer, container)
            #else
                self.environment(\.modelContainer, container)
            #endif
        }
    }
#endif
