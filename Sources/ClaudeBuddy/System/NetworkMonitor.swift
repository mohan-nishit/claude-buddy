import Foundation
import Network

/// Whether the Mac has a network connection at all, from `NWPathMonitor` (Wi-Fi off, out of range or
/// a cable unplugged), told as it changes. It doesn't send anything to find out, so a connection
/// without internet (a captive portal, the router's line down) still counts as online.
@MainActor
final class NetworkMonitor {
    private let monitor = NWPathMonitor()
    private(set) var isOnline = true
    var onChange: ((Bool) -> Void)?

    func start() {
        monitor.pathUpdateHandler = { [weak self] path in
            let online = path.status == .satisfied
            MainActor.assumeIsolated {
                guard let self, online != self.isOnline else { return }
                self.isOnline = online
                self.onChange?(online)
            }
        }
        monitor.start(queue: .main)
    }
}
