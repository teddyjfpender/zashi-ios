//
//  AutolockHandlerTestKey.swift
//  Zashi
//
//  Created by Lukáš Korba on 06-10-2024.
//

import Foundation
import Combine
import ComposableArchitecture
import XCTestDynamicOverlay

extension AutolockHandlerClient: TestDependencyKey {
    public static let testValue = Self(
        value: unimplemented("\(Self.self).value", placeholder: {}()),
        batteryStatePublisher: unimplemented(
            "\(Self.self).batteryStatePublisher",
            placeholder: NotificationCenter.default.publisher(for: Notification.Name("placeholder"))
        )
    )
}

extension AutolockHandlerClient {
    public static let noOp = Self(
        value: { _ in },
        batteryStatePublisher: { NotificationCenter.default.publisher(for: Notification.Name("noOp")) }
    )
}
