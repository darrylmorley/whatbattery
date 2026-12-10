import CoreBluetooth

/// Whether the Bluetooth accessory watcher should start at app launch. Pure so
/// the truth table is unit-testable.
///
/// Only when permission is already granted. IOBluetooth registration waits on
/// the main thread until an undecided prompt is answered, which froze the app
/// at launch, so launch never prompts. Undecided users grant access from the
/// Accessories tab or the readout setting (`BluetoothPermission.request()`).
public enum AccessoryWatchLaunchPolicy {
    public static func shouldStartAtLaunch(authorization: CBManagerAuthorization) -> Bool {
        authorization == .allowedAlways
    }
}
