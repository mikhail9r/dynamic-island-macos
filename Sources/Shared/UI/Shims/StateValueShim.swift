import SwiftUI
import Combine

@propertyWrapper
struct StateValue<Value>: DynamicProperty {
    final class Box: ObservableObject {
        var value: Value
        init(_ v: Value) { value = v }
    }
    @StateObject private var box: Box

    init(wrappedValue: Value) {
        _box = StateObject(wrappedValue: Box(wrappedValue))
    }

    var wrappedValue: Value {
        get { box.value }
        nonmutating set {
            box.value = newValue
            box.objectWillChange.send()
        }
    }

    var projectedValue: Binding<Value> {
        Binding(
            get: { box.value },
            set: { box.value = $0; box.objectWillChange.send() }
        )
    }
}
