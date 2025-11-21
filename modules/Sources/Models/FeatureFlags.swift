//
//  FeatureFlags.swift
//  Zashi
//
//  Created by Lukáš Korba on 10-15-2024.
//

public struct FeatureFlags: Equatable {
    public let addUAtoMemo: Bool
    public let appLaunchBiometric: Bool
    public let flexa: Bool
    public let selectText: Bool
    public let sendingScreen: Bool
    public let starknet: Bool

    public init(
        addUAtoMemo: Bool = false,
        appLaunchBiometric: Bool = true,
        flexa: Bool = true,
        selectText: Bool = true,
        sendingScreen: Bool = true,
        starknet: Bool = false
    ) {
        self.addUAtoMemo = addUAtoMemo
        self.appLaunchBiometric = appLaunchBiometric
        self.flexa = flexa
        self.selectText = selectText
        self.sendingScreen = sendingScreen
        self.starknet = starknet
    }
}

public extension FeatureFlags {
    static let initial = FeatureFlags()
}
