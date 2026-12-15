import Foundation
import Synchronization

/// Keeps this device's AQ writes under the AQ service's anti-flood ban (#1066, HFR-PROTOCOL §8).
///
/// The server deletes every recent AQ of an address and blacklists it for good once 3 AQs from it are under 60 s old
/// (`addAlerte.php:68-90`, `T67`), and an addition can set the ban off too (#369). Behind a shared address (a mobile
/// carrier's NAT) every subscriber then loses the service. At most `maximumWrites` writes, creations and additions alike, in
/// any `window`, keeps this device one AQ short of the ban. A write counts when it is handed to the network, whatever its
/// answer: an unconfirmed one may have been recorded.
public final class AQWriteLimit: Sendable {
    /// Writes allowed in any `window`.
    public static let maximumWrites = 2
    /// Length of the window, in seconds: the server's own (`addAlerte.php:68-69`).
    public static let window: Double = 60
    /// The device's limit: every `AQClient` shares it unless a test injects its own.
    public static let shared = AQWriteLimit()

    private let sent = Mutex<[Date]>([])
    private let now: @Sendable () -> Date

    /// Creates a limit; `now` is an injection point for tests.
    public init(now: @escaping @Sendable () -> Date = { Date() }) {
        self.now = now
    }

    /// Records a write about to leave and returns nil, or, over the limit, returns the seconds until one is allowed and
    /// records nothing.
    func reserve() -> Double? {
        let instant = now()
        return sent.withLock { times -> Double? in
            // A clock set back keeps the earlier writes: an earlier write is dropped only once a whole window is behind it.
            times.removeAll { instant.timeIntervalSince($0) >= Self.window }
            if times.count >= Self.maximumWrites, let oldest = times.min() {
                return max(Self.window - instant.timeIntervalSince(oldest), 0)
            }
            times.append(instant)
            return nil
        }
    }
}
