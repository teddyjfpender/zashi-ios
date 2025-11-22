//
//  AutolockHandlerLiveKey.swift
//  Zashi
//
//  Created by Lukáš Korba on 06-10-2024.
//

#if canImport(UIKit)
import ComposableArchitecture
import Combine
import UIKit

extension AutolockHandlerClient: DependencyKey {
    public static let liveValue = Self(
        value: { isRestoring in
            UIDevice.current.isBatteryMonitoringEnabled = true
            AutolockHandlerClient.handleAutolock(isRestoring)
        },
        batteryStatePublisher: {
            NotificationCenter.default.publisher(for: UIDevice.batteryStateDidChangeNotification)
        }
    )
    
    public static let previewValue = liveValue
}

private extension AutolockHandlerClient {
    static func handleAutolock(_ isRestoring: Bool) -> Void {
        switch UIDevice.current.batteryState {
        case .charging, .full:
            UIApplication.shared.isIdleTimerDisabled = isRestoring
        case .unplugged, .unknown:
            UIApplication.shared.isIdleTimerDisabled = false
        @unknown default:
            UIApplication.shared.isIdleTimerDisabled = false
        }
    }
}
#else
import Foundation
import Combine
import ComposableArchitecture

extension AutolockHandlerClient: DependencyKey {
    public static let liveValue = Self(
        value: { _ in },
        batteryStatePublisher: {
            NotificationCenter.default.publisher(for: Notification.Name("autolockPlaceholder"))
        }
    )
    public static let previewValue = liveValue
}
#endif
