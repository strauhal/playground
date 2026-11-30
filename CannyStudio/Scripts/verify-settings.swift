import Foundation

@main struct VerifySettings {
    @MainActor static func main() {
        let name = "CannyStudio.SettingsTest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        let canny = StudioState(defaults: defaults)
        canny.parameters.low = 37
        canny.parameters.high = 203
        canny.parameters.blur = 9
        canny.parameters.blend = 0.42
        canny.parameters.aperture = 7
        canny.parameters.l2 = true
        canny.parameters.invert = true
        canny.parameters.thickness = 12
        let grid = ImageToolsState(slice: false, defaults: defaults)
        grid.settings.columns = 13
        grid.settings.rows = 7
        grid.settings.width = 123
        grid.settings.height = 456
        grid.settings.start = 5200
        grid.settings.gridOverlay = true
        grid.settings.lineColorMode = "Custom"
        grid.settings.customRed = 0.2
        grid.settings.customGreen = 0.4
        grid.settings.customBlue = 0.6
        let slice = ImageToolsState(slice: true, defaults: defaults)
        slice.settings.columns = 6
        slice.settings.rows = 11
        slice.settings.start = 400
        let reopenedDefaults = UserDefaults(suiteName: name)!
        precondition(StudioState(defaults: reopenedDefaults).parameters == canny.parameters)
        precondition(ImageToolsState(slice: false, defaults: reopenedDefaults).settings == grid.settings)
        precondition(ImageToolsState(slice: true, defaults: reopenedDefaults).settings == slice.settings)
        canny.parameters = Parameters()
        precondition(StudioState(defaults: reopenedDefaults).parameters == Parameters())
        defaults.set(Data("invalid".utf8), forKey: "grid.settings.v1")
        precondition(ImageToolsState(slice: false, defaults: defaults).settings == GridSettings())
        let oldSettings = Data("{\"columns\":13,\"rows\":7,\"width\":123,\"height\":456,\"start\":5200}".utf8)
        defaults.set(oldSettings, forKey: "grid.settings.v1")
        let migrated = ImageToolsState(slice: false, defaults: defaults).settings
        precondition(migrated.columns == 13 && migrated.start == 5200 && !migrated.gridOverlay)
        print("PASS: Canny controls, independent Grid/Slice fields, reset persistence, invalid-data fallback")
    }
}
