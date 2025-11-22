//
//  FeedbackGeneratorLiveKey.swift
//  Zashi
//
//  Created by Lukáš Korba on 14.11.2022.
//

#if canImport(UIKit)
import UIKit
import ComposableArchitecture

extension FeedbackGeneratorClient: DependencyKey {
    public static let liveValue = Self(
        generateSuccessFeedback: { UINotificationFeedbackGenerator().notificationOccurred(.success) },
        generateWarningFeedback: { UINotificationFeedbackGenerator().notificationOccurred(.warning) },
        generateErrorFeedback: { UINotificationFeedbackGenerator().notificationOccurred(.error) }
    )
    public static let previewValue = liveValue
}
#else
import ComposableArchitecture

extension FeedbackGeneratorClient: DependencyKey {
    public static let liveValue = Self(
        generateSuccessFeedback: {},
        generateWarningFeedback: {},
        generateErrorFeedback: {}
    )
    public static let previewValue = liveValue
}
#endif
