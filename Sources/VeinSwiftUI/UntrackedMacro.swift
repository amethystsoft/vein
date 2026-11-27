@attached(accessor, names: named(willSet), named(didSet))
public macro Untracked(notifyUI: Bool = true) = #externalMacro(
    module: "VeinSwiftUIMacros",
    type: "UntrackedMacro"
)
