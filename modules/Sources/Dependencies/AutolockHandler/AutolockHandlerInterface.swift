import Foundation
import Combine
import ComposableArchitecture
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

extension DependencyValues {
    public var autolockHandler: AutolockHandlerClient {
        get { self[AutolockHandlerClient.self] }
        set { self[AutolockHandlerClient.self] = newValue }
    }
}

@DependencyClient
public struct AutolockHandlerClient {
    public var value: (Bool) -> Void = { _ in }
    public var batteryStatePublisher: () -> NotificationCenter.Publisher = {
        NotificationCenter.default.publisher(for: Notification.Name("autolockPlaceholder"))
    }
}
