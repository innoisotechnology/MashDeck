import Foundation

struct MappingDescriptor {
    let label: String
    let detail: String
}

enum ControllerMappings {
    static func descriptors(using store: MappingStore) -> [MappingDescriptor] {
        store.mappingSummary()
    }
}
