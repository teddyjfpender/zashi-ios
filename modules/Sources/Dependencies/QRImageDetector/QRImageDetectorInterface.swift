//
//  QRImageDetectorInterface.swift
//  Zashi
//
//  Created by Lukáš Korba on 2024-04-18.
//

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
public typealias PlatformImage = NSImage
#endif
import SwiftUI
import ComposableArchitecture

extension DependencyValues {
    public var qrImageDetector: QRImageDetectorClient {
        get { self[QRImageDetectorClient.self] }
        set { self[QRImageDetectorClient.self] = newValue }
    }
}

// Use a platform-neutral image type so the dependency remains public.
#if canImport(UIKit)
public typealias PlatformImage = UIImage
#elseif canImport(AppKit)
// already declared above
#endif

@DependencyClient
public struct QRImageDetectorClient {
    public var check: @Sendable (PlatformImage?) -> [String]?
}
