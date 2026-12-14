import Foundation

/// A short-lived message shown in the speech bubble (e.g. "That tab is closed").
struct Notice: Equatable {
    let id = UUID()
    let title: String
    let subtitle: String
}

@MainActor
final class NoticeCenter: ObservableObject {
    @Published private(set) var current: Notice?
    private var clearTask: Task<Void, Never>?

    func show(_ title: String, _ subtitle: String, seconds: Double = 3.5) {
        let notice = Notice(title: title, subtitle: subtitle)
        current = notice
        clearTask?.cancel()
        clearTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, self?.current == notice else { return }
            self?.current = nil
        }
    }
}
