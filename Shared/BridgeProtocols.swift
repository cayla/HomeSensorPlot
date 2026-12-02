import Foundation

/// Catalyst host → macOS plugin (status item). `MacOSControllerProxy` forwards these to
/// `MacOSController` by selector; menu actions come back through `MenuBarNotifications`.
@objc public protocol iOS2Mac: NSObjectProtocol {
    func macBridgeUpdateStatus(_ text: String, symbolName: String)
    func macBridgeUpdateExporter(_ address: String)
}
