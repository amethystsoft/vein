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
import Logging

/// A way to observe changes to query results outside of Views.
///
/// Observation starts with the first **get** of the wrapped value
/// or ``ObservedQuery/startObserving()``.
@propertyWrapper
public struct ObservedQuery<M: PersistentModel> {
    let sortRules: [SortRule<M>]
    let context: ManagedObjectContext
    let observer: ObservedQueryObserver<M>

    @MainActor
    public var wrappedValue: [M] {
        if let results = observer.results {
            return results.sorted(using: sortRules)
        }
        if observer.results == nil && observer.primaryObserver == nil {
            observer.initialize(with: context)
        }
        return (observer.primaryObserver?.results ?? observer.results ?? [])
            .sorted(using: sortRules)
    }

    @available(macOS 14, iOS 17, tvOS 17, macCatalyst 17, *)
    public init(
        _ predicate: Predicate<M>,
        sortBy sortRules: [SortRule<M>] = [SortRule<M>(\.id)],
        context: ManagedObjectContext
    ) {
        do {
            let modelPredicate = try ModelPredicate(predicate)
            self.observer = ObservedQueryObserver(modelPredicate)
        } catch {
            fatalError(
                "Creating ModelPredicate from predicate '\(predicate.expression)' failed with: \(error.localizedDescription)"
            )
        }
        self.sortRules = sortRules
        self.context = context
    }

    #if VeinFilter
        public init(
            _ predicate: Filter1<M>,
            sortBy sortRules: [SortRule<M>] = [SortRule<M>(\.id)],
            context: ManagedObjectContext
        ) {
            do {
                let modelPredicate = try ModelPredicate(predicate)
                self.observer = ObservedQueryObserver(modelPredicate)
            } catch {
                fatalError(
                    "Creating ModelPredicate from predicate '\(predicate.expression)' failed with: \(error.localizedDescription)"
                )
            }
            self.sortRules = sortRules
            self.context = context
        }
    #endif

    public init(
        _ predicate: ModelPredicate<M>,
        sortBy sortRules: [SortRule<M>] = [SortRule<M>(\.id)],
        context: ManagedObjectContext
    ) {
        self.observer = ObservedQueryObserver(predicate)
        self.sortRules = sortRules
        self.context = context
    }

    /// Registers a new closure to be called on changes.
    ///
    /// The returned id can be used to remove the observer later.
    @MainActor
    public func registerObserver(_ callback: @escaping () -> Void) -> UUID {
        let id = UUID()
        observer.callbacks[id] = callback
        return id
    }

    /// Remove a specific observer callback.
    @MainActor
    public func stopObserving(id: UUID) {
        observer.callbacks[id] = nil
    }

    /// Start observing.
    ///
    /// Equivalent to getting wrappedValue and discarding it.
    @MainActor
    public func startObserving() {
        _ = wrappedValue
    }
}

package final class ObservedQueryObserver<M: PersistentModel> {
    let id = UUID()
    static var logger: Logger { Logger(label: "Vein.ObservedQuery<\(M.schema)>") }
    let predicate: ModelPredicate<M>
    package var usedPredicate: any AnyPredicateBuilder { predicate }
    @MainActor
    package var results: [M]? = nil
    package let enclosingObservers = Mutex([UUID: () -> Void]())
    var primaryObserver: (any QueryObserverProtocol<M>)?
    @MainActor
    var callbacks = [UUID: () -> Void]()

    init(_ predicate: ModelPredicate<M>) {
        self.predicate = predicate
    }

    @MainActor
    func initialize(with context: ManagedObjectContext) {
        guard results == nil, primaryObserver == nil else { return }
        guard let primary = context.getOrCreateQueryObserver(
            for: M.typeIdentifier,
            predicate.identity,
            createWith: {
                return self
            }
        ) as? (any QueryObserverProtocol<M>) else {
            fatalError(
                "Type mismatch: expected any QueryObserverProtocol<\(M.schema)>, got incompatible observer"
            )
        }

        if primary !== self {
            self.primaryObserver = primary
            primary.enclosingObservers.mutate { observers in
                observers[id] = { [weak self] in
                    self?.didChange()
                }
            }
        } else {
            fetchInitialResults(with: context)
        }
    }

    @MainActor
    func fetchInitialResults(with context: ManagedObjectContext) {
        do {
            let initialResults = try context.fetchAll(predicate)
            self.results = initialResults
        } catch {
            if context.modelContainer.logConfiguration.modelContextErrors == true {
                Self.logger
                    .error(
                        "Failed to fetch initial query results: \(error.localizedDescription)"
                    )
            }
            self.results = []
        }
    }

    @MainActor
    func didChange() {
        for notify in callbacks.values {
            notify()
        }
    }

    @MainActor
    private func append(_ models: [M]) {
        results?.append(contentsOf: models.filter {
            return predicate.runtimeFilter($0)
        })
        publishToEnclosingObserver()
        didChange()
    }

    @MainActor
    package func appendAny(_ models: [AnyObject]) {
        guard let typedModels = models as? [M] else { return }
        append(typedModels)
    }

    @MainActor
    package func handleUpdate(_ model: any PersistentModel, matchedBeforeChange: Bool) {
        guard let model = model as? M else { return }

        let matchesNow = predicate.runtimeFilter(model)
        guard matchesNow || matchedBeforeChange else { return }

        if matchesNow {
            if !matchedBeforeChange {
                results?.append(model)
            }
        } else if matchedBeforeChange {
            results?.removeAll(where: { $0.id == model.id })
        }

        publishToEnclosingObserver()
        didChange()
    }

    @MainActor
    package func doesMatch(_ model: any PersistentModel) -> Bool {
        guard let model = model as? M else { return false }
        return predicate.runtimeFilter(model)
    }

    @MainActor
    package func remove(_ model: any PersistentModel) {
        guard let model = model as? M else { return }
        results?.removeAll(where: { $0.id == model.id })
        publishToEnclosingObserver()
        didChange()
    }

    func publishToEnclosingObserver() {
        let observers = enclosingObservers.mutate { $0.values }
        for publish in observers {
            publish()
        }
    }

    deinit {
        primaryObserver?.enclosingObservers.mutate { observers in
            observers[id] = nil
        }
    }
}

extension ObservedQueryObserver: @MainActor QueryObserverProtocol {}
