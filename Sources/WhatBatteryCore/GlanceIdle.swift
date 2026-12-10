/// Which popover readings have nothing to show, so the tile can drop to its
/// quiet idle style instead of presenting an absence as a value.
public enum GlanceIdle {
    /// No temperature reading at all. A reading of 0 °C is still a reading.
    public static func temperature(_ snapshot: BatterySnapshot) -> Bool {
        snapshot.temperatureCelsius == nil
    }

    /// Nothing flowing and no charger attached. Fully charged on a charger
    /// also reads 0.0 W, but the tile then names the charger, so it is not idle.
    public static func power(_ snapshot: BatterySnapshot) -> Bool {
        snapshot.powerWatts == 0 && snapshot.adapter == nil
    }
}
