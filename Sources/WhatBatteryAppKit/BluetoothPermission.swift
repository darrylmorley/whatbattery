import Foundation
import Combine
import CoreBluetooth

/// The one owner of the Bluetooth permission state, shared by the free
/// Accessories tab and the Pro Menu Bar settings section.
///
/// Reading the state (`refresh()`) never prompts. Only `request()` can, and it
/// must only ever run from a direct user action: creating a CBCentralManager
/// while the state is undecided IS the prompt. CoreBluetooth asks
/// asynchronously; IOBluetooth registration waits on the main thread until
/// the prompt is answered, which is why the watcher only starts once granted.
@MainActor
public final class BluetoothPermission: NSObject, ObservableObject {
    public static let shared = BluetoothPermission()

    @Published public private(set) var authorization: CBManagerAuthorization

    /// Fires once each time the state moves INTO .allowedAlways. The value
    /// current at subscription is dropped, so a launch that is already granted
    /// does not trigger a second accessory read.
    public var becameGranted: AnyPublisher<Void, Never> {
        Self.grants(from: $authorization.eraseToAnyPublisher())
    }

    nonisolated static func grants(
        from states: AnyPublisher<CBManagerAuthorization, Never>
    ) -> AnyPublisher<Void, Never> {
        states.removeDuplicates().dropFirst()
            .filter { $0 == .allowedAlways }
            .map { _ in () }
            .eraseToAnyPublisher()
    }

    private let readAuthorization: () -> CBManagerAuthorization
    private let canPrompt: () -> Bool
    private let makeManager: (CBCentralManagerDelegate) -> AnyObject
    /// Held only while the prompt is outstanding.
    private(set) var manager: AnyObject?

    override convenience init() {
        self.init(
            readAuthorization: { CBCentralManager.authorization },
            // Without NSBluetoothAlwaysUsageDescription macOS kills the
            // process (swift run), so this guard is not optional.
            canPrompt: {
                Bundle.main.bundleIdentifier != nil
                    && Bundle.main.object(forInfoDictionaryKey: "NSBluetoothAlwaysUsageDescription") != nil
            },
            makeManager: { delegate in
                CBCentralManager(
                    delegate: delegate,
                    queue: .main,
                    options: [CBCentralManagerOptionShowPowerAlertKey: false]
                )
            }
        )
    }

    init(
        readAuthorization: @escaping () -> CBManagerAuthorization,
        canPrompt: @escaping () -> Bool,
        makeManager: @escaping (CBCentralManagerDelegate) -> AnyObject
    ) {
        self.readAuthorization = readAuthorization
        self.canPrompt = canPrompt
        self.makeManager = makeManager
        self.authorization = readAuthorization()
        super.init()
    }

    /// Re-reads the class property. Never prompts.
    public func refresh() {
        let current = readAuthorization()
        if current != authorization { authorization = current }
        if current != .notDetermined { manager = nil }
    }

    /// User actions only. Never call at launch or on tab open.
    public func request() {
        refresh()
        guard authorization == .notDetermined, manager == nil, canPrompt() else { return }
        manager = makeManager(self)
    }
}

extension BluetoothPermission: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        // The manager is created with queue: .main.
        MainActor.assumeIsolated { refresh() }
    }
}

/// What the user is told about Bluetooth access, per permission state. Pure,
/// so the free card and the Pro status line show the same thing.
public enum BluetoothAccessNotice: Equatable, CaseIterable {
    case none, undecided, denied, restricted

    public init(_ authorization: CBManagerAuthorization) {
        switch authorization {
        case .allowedAlways: self = .none
        case .notDetermined: self = .undecided
        case .denied: self = .denied
        case .restricted: self = .restricted
        // No button for a state we do not know.
        @unknown default: self = .restricted
        }
    }

    public var message: String? {
        switch self {
        case .none: return nil
        case .undecided:
            return "Allow Bluetooth access to see accessories connect and disconnect straight away, and to read battery levels from Bluetooth LE devices such as some mice and keyboards."
        case .denied:
            return "Bluetooth access is off, so connection updates and Bluetooth LE battery levels are unavailable. You can turn it on in System Settings."
        case .restricted:
            return "Bluetooth access is managed by this Mac's administrator, so connection updates and Bluetooth LE battery levels are unavailable."
        }
    }

    public var showsAllowButton: Bool { self == .undecided }
    public var showsSettingsButton: Bool { self == .denied }

    public static let allowButtonTitle = "Allow Bluetooth Access"
    public static let settingsButtonTitle = "Open Bluetooth Settings"
    public static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth"
    )!
}
