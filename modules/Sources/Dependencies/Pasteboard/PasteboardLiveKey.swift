//
//  PasteboardLiveKey.swift
//  Zashi
//
//  Created by Lukáš Korba on 13.11.2022.
//

import ComposableArchitecture
#if canImport(UIKit)
import UIKit
#endif

extension PasteboardClient: DependencyKey {
    #if canImport(UIKit)
    public static let liveValue = Self(
        setString: { UIPasteboard.general.string = $0.data },
        getString: { UIPasteboard.general.string?.redacted }
    )
    #else
    public static let liveValue = Self(
        setString: { _ in },
        getString: { nil }
    )
    #endif
}
