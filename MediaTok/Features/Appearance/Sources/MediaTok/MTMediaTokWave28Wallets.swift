import Foundation
import UIKit
import CryptoKit
import Security
import SwiftSignalKit
import Postbox
import TelegramCore
import TelegramPresentationData
import AccountContext
import Display
import ItemListUI
import ContextUI
import MTCore
import MTHooks
import MTSettingsUI
import MTAppearanceSettings

// ============================================================================
// MediaTok Wave 28 — Visual + Real Multi-Wallets Hub & Profile ••• Integration:
//   • Gram (@gram)       — Visual (GRAM/TON/USDT + UQ... + 1:1 via @gram cheques)
//                          + Real (TonAPI v2 On-Chain TON/GRAM/USDT + Bio ton://transfer + @gram)
//   • CryptoBot (@send)  — Visual (USDT/TON/BTC/ETH/GRAM/NOT + P2P 99.8% + 1:1 via @send cheques)
//                          + Real (Official Crypto Pay API Keychain getBalance & createCheck + @send)
//   • xRocket (@xrocket) — Visual (TON/USDT/XROCK/GRAM/TRX + Multi-cheque stats + 1:1 via @xrocket)
//                          + Real (Official xRocket Pay API Keychain app/info & multi-cheque + @xrocket)
// ============================================================================

private final class MTWave28Box<T>: @unchecked Sendable {
    private let lock = NSLock()
    private var value: T

    init(_ value: T) {
        self.value = value
    }

    func withLock<R>(_ body: (inout T) -> R) -> R {
        self.lock.lock()
        defer { self.lock.unlock() }
        return body(&self.value)
    }
}

// MARK: - Public Models & Enums

public enum MTWalletProviderKind: String, Codable, Equatable, CaseIterable {
    case gram = "gram"
    case cryptoBot = "cryptobot"
    case xRocket = "xrocket"

    public var botUsername: String {
        switch self {
        case .gram: return "gram"
        case .cryptoBot: return "send"
        case .xRocket: return "xrocket"
        }
    }

    public var emoji: String {
        switch self {
        case .gram: return "💎"
        case .cryptoBot: return "🦋"
        case .xRocket: return "🚀"
        }
    }

    public var shortBrand: String {
        switch self {
        case .gram: return "Gram"
        case .cryptoBot: return "CryptoBot"
        case .xRocket: return "xRocket"
        }
    }

    public var screenTitle: String {
        switch self {
        case .gram: return "💎 Gram (@gram)"
        case .cryptoBot: return "🦋 CryptoBot (@send)"
        case .xRocket: return "🚀 xRocket (@xrocket)"
        }
    }

    public func peerMenuTitle(isOwnProfile: Bool) -> String {
        if isOwnProfile {
            switch self {
            case .gram: return "Кошелёк Gram (Визуал + Рил)"
            case .cryptoBot: return "CryptoBot @send (Визуал + Рил)"
            case .xRocket: return "xRocket @xrocket (Визуал + Рил)"
            }
        }
        switch self {
        case .gram: return "Отправить Gram (@gram)"
        case .cryptoBot: return "Отправить CryptoBot (@send)"
        case .xRocket: return "Отправить xRocket (@xrocket)"
        }
    }

    public var peerMenuTitle: String {
        return self.peerMenuTitle(isOwnProfile: true)
    }

    public var menuSymbolName: String {
        switch self {
        case .gram: return "diamond.fill"
        case .cryptoBot: return "paperplane.circle.fill"
        case .xRocket: return "flame.circle.fill"
        }
    }

    /// Original-style full-color vector brand badge (Gram crystal, CryptoBot butterfly, xRocket rocket).
    public func brandBadgeIcon(size: CGFloat = 24.0) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.opaque = false
        format.scale = 3.0
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: format)
        let img = renderer.image { ctx in
            let cg = ctx.cgContext
            let rect = CGRect(x: 0, y: 0, width: size, height: size)
            let s = size / 24.0

            // Circular brand gradient background
            cg.saveGState()
            UIBezierPath(ovalIn: rect.insetBy(dx: 0.4 * s, dy: 0.4 * s)).addClip()
            let colors: [CGColor]
            switch self {
            case .gram:
                colors = [
                    UIColor(red: 0.00, green: 0.65, blue: 1.00, alpha: 1.0).cgColor,
                    UIColor(red: 0.00, green: 0.48, blue: 0.85, alpha: 1.0).cgColor
                ]
            case .cryptoBot:
                colors = [
                    UIColor(red: 0.18, green: 0.72, blue: 1.00, alpha: 1.0).cgColor,
                    UIColor(red: 0.08, green: 0.49, blue: 0.90, alpha: 1.0).cgColor
                ]
            case .xRocket:
                colors = [
                    UIColor(red: 0.43, green: 0.30, blue: 1.00, alpha: 1.0).cgColor,
                    UIColor(red: 0.13, green: 0.59, blue: 0.96, alpha: 1.0).cgColor
                ]
            }
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0.0, 1.0]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size, y: size), options: [])
            }
            cg.restoreGState()

            switch self {
            case .gram:
                // Authentic TON / Gram geometric crystal emblem
                let crystal = UIBezierPath()
                crystal.move(to: CGPoint(x: 7.4 * s, y: 7.3 * s))
                crystal.addLine(to: CGPoint(x: 16.6 * s, y: 7.3 * s))
                crystal.addQuadCurve(to: CGPoint(x: 18.0 * s, y: 9.4 * s), controlPoint: CGPoint(x: 18.4 * s, y: 7.3 * s))
                crystal.addLine(to: CGPoint(x: 12.6 * s, y: 18.3 * s))
                crystal.addQuadCurve(to: CGPoint(x: 11.4 * s, y: 18.3 * s), controlPoint: CGPoint(x: 12.0 * s, y: 19.2 * s))
                crystal.addLine(to: CGPoint(x: 6.0 * s, y: 9.4 * s))
                crystal.addQuadCurve(to: CGPoint(x: 7.4 * s, y: 7.3 * s), controlPoint: CGPoint(x: 5.6 * s, y: 7.3 * s))
                crystal.close()
                UIColor.white.setStroke()
                crystal.lineWidth = 1.75 * s
                crystal.lineJoinStyle = .round
                crystal.lineCapStyle = .round
                crystal.stroke()

                let ridge = UIBezierPath()
                ridge.move(to: CGPoint(x: 12.0 * s, y: 7.5 * s))
                ridge.addLine(to: CGPoint(x: 12.0 * s, y: 18.2 * s))
                ridge.lineWidth = 1.45 * s
                ridge.lineCapStyle = .round
                ridge.stroke()

            case .cryptoBot:
                // Authentic CryptoBot (@send) symmetrical butterfly emblem
                UIColor.white.setFill()
                // Left upper wing
                let lu = UIBezierPath()
                lu.move(to: CGPoint(x: 11.4 * s, y: 11.6 * s))
                lu.addCurve(to: CGPoint(x: 5.5 * s, y: 7.4 * s), controlPoint1: CGPoint(x: 9.8 * s, y: 7.6 * s), controlPoint2: CGPoint(x: 6.8 * s, y: 6.4 * s))
                lu.addCurve(to: CGPoint(x: 6.7 * s, y: 12.9 * s), controlPoint1: CGPoint(x: 4.5 * s, y: 8.6 * s), controlPoint2: CGPoint(x: 4.9 * s, y: 12.1 * s))
                lu.addQuadCurve(to: CGPoint(x: 11.4 * s, y: 12.7 * s), controlPoint: CGPoint(x: 9.0 * s, y: 13.4 * s))
                lu.close()
                lu.fill()

                // Right upper wing
                let ru = UIBezierPath()
                ru.move(to: CGPoint(x: 12.6 * s, y: 11.6 * s))
                ru.addCurve(to: CGPoint(x: 18.5 * s, y: 7.4 * s), controlPoint1: CGPoint(x: 14.2 * s, y: 7.6 * s), controlPoint2: CGPoint(x: 17.2 * s, y: 6.4 * s))
                ru.addCurve(to: CGPoint(x: 17.3 * s, y: 12.9 * s), controlPoint1: CGPoint(x: 19.5 * s, y: 8.6 * s), controlPoint2: CGPoint(x: 19.1 * s, y: 12.1 * s))
                ru.addQuadCurve(to: CGPoint(x: 12.6 * s, y: 12.7 * s), controlPoint: CGPoint(x: 15.0 * s, y: 13.4 * s))
                ru.close()
                ru.fill()

                // Left lower wing
                let ll = UIBezierPath()
                ll.move(to: CGPoint(x: 11.4 * s, y: 13.2 * s))
                ll.addCurve(to: CGPoint(x: 7.4 * s, y: 16.9 * s), controlPoint1: CGPoint(x: 8.8 * s, y: 13.4 * s), controlPoint2: CGPoint(x: 6.8 * s, y: 15.2 * s))
                ll.addCurve(to: CGPoint(x: 11.4 * s, y: 15.6 * s), controlPoint1: CGPoint(x: 8.3 * s, y: 18.2 * s), controlPoint2: CGPoint(x: 10.6 * s, y: 17.4 * s))
                ll.close()
                ll.fill()

                // Right lower wing
                let rl = UIBezierPath()
                rl.move(to: CGPoint(x: 12.6 * s, y: 13.2 * s))
                rl.addCurve(to: CGPoint(x: 16.6 * s, y: 16.9 * s), controlPoint1: CGPoint(x: 15.2 * s, y: 13.4 * s), controlPoint2: CGPoint(x: 17.2 * s, y: 15.2 * s))
                rl.addCurve(to: CGPoint(x: 12.6 * s, y: 15.6 * s), controlPoint1: CGPoint(x: 15.7 * s, y: 18.2 * s), controlPoint2: CGPoint(x: 13.4 * s, y: 17.4 * s))
                rl.close()
                rl.fill()

                // Central butterfly body
                let body = UIBezierPath(roundedRect: CGRect(x: 11.45 * s, y: 9.2 * s, width: 1.1 * s, height: 7.2 * s), cornerRadius: 0.55 * s)
                body.fill()

            case .xRocket:
                // Authentic xRocket diagonal rocket emblem
                UIColor.white.setFill()
                // Rocket body pointing top-right
                let hull = UIBezierPath()
                hull.move(to: CGPoint(x: 17.6 * s, y: 6.4 * s))
                hull.addCurve(to: CGPoint(x: 11.0 * s, y: 15.4 * s), controlPoint1: CGPoint(x: 17.4 * s, y: 10.2 * s), controlPoint2: CGPoint(x: 14.8 * s, y: 13.6 * s))
                hull.addLine(to: CGPoint(x: 8.6 * s, y: 13.0 * s))
                hull.addCurve(to: CGPoint(x: 17.6 * s, y: 6.4 * s), controlPoint1: CGPoint(x: 10.4 * s, y: 9.2 * s), controlPoint2: CGPoint(x: 13.8 * s, y: 6.6 * s))
                hull.close()
                hull.fill()

                // Top-left fin
                let finL = UIBezierPath()
                finL.move(to: CGPoint(x: 10.0 * s, y: 10.4 * s))
                finL.addLine(to: CGPoint(x: 6.8 * s, y: 11.0 * s))
                finL.addLine(to: CGPoint(x: 8.5 * s, y: 12.7 * s))
                finL.close()
                finL.fill()

                // Bottom-right fin
                let finR = UIBezierPath()
                finR.move(to: CGPoint(x: 13.6 * s, y: 14.0 * s))
                finR.addLine(to: CGPoint(x: 13.0 * s, y: 17.2 * s))
                finR.addLine(to: CGPoint(x: 11.3 * s, y: 15.5 * s))
                finR.close()
                finR.fill()

                // Exhaust flame
                UIColor(red: 0.72, green: 0.94, blue: 1.0, alpha: 0.95).setFill()
                let flame = UIBezierPath()
                flame.move(to: CGPoint(x: 8.5 * s, y: 13.7 * s))
                flame.addLine(to: CGPoint(x: 6.1 * s, y: 17.9 * s))
                flame.addLine(to: CGPoint(x: 10.3 * s, y: 15.5 * s))
                flame.close()
                flame.fill()

                // Porthole window
                UIColor(red: 0.28, green: 0.42, blue: 0.98, alpha: 1.0).setFill()
                UIBezierPath(ovalIn: CGRect(x: 12.5 * s, y: 9.5 * s, width: 2.3 * s, height: 2.3 * s)).fill()
            }
        }
        return img.withRenderingMode(.alwaysOriginal)
    }

    public var supportedAssets: [String] {
        switch self {
        case .gram: return ["GRAM", "TON", "USDT"]
        case .cryptoBot: return ["USDT", "TON", "BTC", "ETH", "GRAM", "NOT"]
        case .xRocket: return ["TON", "USDT", "XROCK", "GRAM", "TRX"]
        }
    }

    public var defaultChequeAsset: String {
        switch self {
        case .gram: return "GRAM"
        case .cryptoBot: return "USDT"
        case .xRocket: return "TON"
        }
    }

    public var defaultChequeAmount: Double {
        switch self {
        case .gram: return 5000.0
        case .cryptoBot: return 50.0
        case .xRocket: return 10.0
        }
    }
}

public enum MTWalletChequeDirection: String, Codable, Equatable, CaseIterable {
    case outgoingFromMe = "outgoing"
    case incomingFromPeer = "incoming"

    public var displayTitle: String {
        switch self {
        case .outgoingFromMe: return "Исходящий чек от меня"
        case .incomingFromPeer: return "Входящий чек от собеседника"
        }
    }

    public var shortBadge: String {
        switch self {
        case .outgoingFromMe: return "↑ Исходящий"
        case .incomingFromPeer: return "↓ Входящий"
        }
    }
}

public struct MTWalletSpotRates: Codable, Equatable {
    public var tonUsd: Double
    public var tonRub: Double
    public var gramUsd: Double
    public var gramRub: Double
    public var usdtUsd: Double
    public var usdtRub: Double
    public var btcUsd: Double
    public var btcRub: Double
    public var ethUsd: Double
    public var ethRub: Double
    public var notUsd: Double
    public var notRub: Double
    public var trxUsd: Double
    public var trxRub: Double
    public var xrockUsd: Double
    public var xrockRub: Double
    public var fetchedAt: TimeInterval

    private enum CodingKeys: String, CodingKey {
        case tonUsd, tonRub, gramUsd, gramRub, usdtUsd, usdtRub
        case btcUsd, btcRub, ethUsd, ethRub, notUsd, notRub
        case trxUsd, trxRub, xrockUsd, xrockRub, fetchedAt
    }

    public static let fallback = MTWalletSpotRates(
        tonUsd: 5.25,
        tonRub: 506.10,
        gramUsd: 0.0042,
        gramRub: 0.405,
        usdtUsd: 1.00,
        usdtRub: 96.40,
        btcUsd: 94500.0,
        btcRub: 9109800.0,
        ethUsd: 3320.0,
        ethRub: 320048.0,
        notUsd: 0.0074,
        notRub: 0.713,
        trxUsd: 0.242,
        trxRub: 23.33,
        xrockUsd: 0.048,
        xrockRub: 4.63,
        fetchedAt: 0
    )

    public func unitPrice(for asset: String) -> (usd: Double, rub: Double) {
        switch asset.uppercased() {
        case "TON", "TONCOIN":
            return (tonUsd, tonRub)
        case "GRAM":
            return (gramUsd, gramRub)
        case "USDT", "USD₮", "JUSDT":
            return (usdtUsd, usdtRub)
        case "BTC", "BITCOIN":
            return (btcUsd, btcRub)
        case "ETH", "ETHEREUM":
            return (ethUsd, ethRub)
        case "NOT", "NOTCOIN":
            return (notUsd, notRub)
        case "TRX", "TRON":
            return (trxUsd, trxRub)
        case "XROCK":
            return (xrockUsd, xrockRub)
        default:
            return (0.0, 0.0)
        }
    }

    public func convert(amount: Double, asset: String) -> (usd: Double, rub: Double) {
        let p = unitPrice(for: asset)
        return (amount * p.usd, amount * p.rub)
    }

    public func sumPortfolio(_ balances: [String: Double]) -> (usd: Double, rub: Double) {
        var totalUsd = 0.0
        var totalRub = 0.0
        for (asset, qty) in balances where qty > 0 {
            let v = convert(amount: qty, asset: asset)
            totalUsd += v.usd
            totalRub += v.rub
        }
        return (totalUsd, totalRub)
    }
}

public struct MTWalletOnChainSnapshot: Codable, Equatable {
    public var address: String
    public var accountStatus: String
    public var tonBalance: Double
    public var gramBalance: Double
    public var usdtBalance: Double
    public var extraJettons: [String: Double]
    public var fetchedAt: TimeInterval

    private enum CodingKeys: String, CodingKey {
        case address, accountStatus, tonBalance, gramBalance, usdtBalance, extraJettons, fetchedAt
    }

    public init(
        address: String,
        accountStatus: String,
        tonBalance: Double,
        gramBalance: Double,
        usdtBalance: Double,
        extraJettons: [String: Double] = [:],
        fetchedAt: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.address = address
        self.accountStatus = accountStatus
        self.tonBalance = tonBalance
        self.gramBalance = gramBalance
        self.usdtBalance = usdtBalance
        self.extraJettons = extraJettons
        self.fetchedAt = fetchedAt
    }
}

public struct MTWalletHistoryEntry: Codable, Equatable {
    public let id: String
    public let timestamp: Int64
    public let provider: MTWalletProviderKind
    public let isRealMode: Bool
    public let direction: MTWalletChequeDirection
    public let asset: String
    public let amount: Double
    public let activations: Int
    public let usdValue: Double
    public let rubValue: Double
    public let peerIdRaw: Int64
    public let peerTitle: String
    public let chequeCode: String
    public let comment: String

    private enum CodingKeys: String, CodingKey {
        case id, timestamp, provider, isRealMode, direction, asset, amount
        case activations, usdValue, rubValue, peerIdRaw, peerTitle, chequeCode, comment
    }

    public init(
        id: String = UUID().uuidString,
        timestamp: Int64 = Int64(Date().timeIntervalSince1970),
        provider: MTWalletProviderKind,
        isRealMode: Bool,
        direction: MTWalletChequeDirection,
        asset: String,
        amount: Double,
        activations: Int,
        usdValue: Double,
        rubValue: Double,
        peerIdRaw: Int64,
        peerTitle: String,
        chequeCode: String,
        comment: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.provider = provider
        self.isRealMode = isRealMode
        self.direction = direction
        self.asset = asset
        self.amount = amount
        self.activations = activations
        self.usdValue = usdValue
        self.rubValue = rubValue
        self.peerIdRaw = peerIdRaw
        self.peerTitle = peerTitle
        self.chequeCode = chequeCode
        self.comment = comment
    }
}

public struct MTWave28WalletsConfig: Codable, Equatable {
    public var showPortfolioRowInAllProfiles: Bool = false

    // 1. Gram (@gram) Visual State
    public var gramBalances: [String: Double] = [
        "GRAM": 250000.0,
        "TON": 42.5,
        "USDT": 350.0
    ]
    public var gramVisualAddress: String = "UQB47093oX5Xhb0xuk2lCr2RhS8rj-vul61u4W2UH5ORmGram"

    // 2. CryptoBot (@send) Visual State
    public var cryptoBotBalances: [String: Double] = [
        "USDT": 1850.0,
        "TON": 120.0,
        "BTC": 0.015,
        "ETH": 0.35,
        "GRAM": 150000.0,
        "NOT": 45000.0
    ]
    public var cryptoBotP2PDeals: Int = 348
    public var cryptoBotP2PRating: Double = 99.8

    // 3. xRocket (@xrocket) Visual State
    public var xRocketBalances: [String: Double] = [
        "TON": 85.0,
        "USDT": 640.0,
        "XROCK": 12500.0,
        "GRAM": 90000.0,
        "TRX": 1500.0
    ]
    public var xRocketMultiChequesCount: Int = 64
    public var xRocketMultiChequesActivations: Int = 1280

    // 4. Visual Cheque Composer Drafts
    public var chequeDirection: MTWalletChequeDirection = .outgoingFromMe
    public var chequeAssetByProvider: [String: String] = [
        "gram": "GRAM",
        "cryptobot": "USDT",
        "xrocket": "TON"
    ]
    public var chequeAmountByProvider: [String: Double] = [
        "gram": 5000.0,
        "cryptobot": 50.0,
        "xrocket": 10.0
    ]
    public var chequeActivations: Int = 1
    public var chequeComment: String = ""
    public var chequePassword: String = ""

    // 5. Real Mode State (On-Chain + Cached Custodial Summaries; API tokens live in Keychain)
    public var realBoundTonAddress: String = ""
    public var manualRecipientTonAddress: String = ""
    public var lastOnChainSnapshot: MTWalletOnChainSnapshot? = nil
    public var realCryptoBotBalances: [String: Double] = [:]
    public var realCryptoBotFetchedAt: TimeInterval = 0
    public var realXRocketBalances: [String: Double] = [:]
    public var realXRocketAppName: String = ""
    public var realXRocketFetchedAt: TimeInterval = 0

    // 6. Local Operation History
    public var history: [MTWalletHistoryEntry] = []

    private enum CodingKeys: String, CodingKey {
        case showPortfolioRowInAllProfiles
        case gramBalances, gramVisualAddress
        case cryptoBotBalances, cryptoBotP2PDeals, cryptoBotP2PRating
        case xRocketBalances, xRocketMultiChequesCount, xRocketMultiChequesActivations
        case chequeDirection, chequeAssetByProvider, chequeAmountByProvider
        case chequeActivations, chequeComment, chequePassword
        case realBoundTonAddress, manualRecipientTonAddress, lastOnChainSnapshot
        case realCryptoBotBalances, realCryptoBotFetchedAt
        case realXRocketBalances, realXRocketAppName, realXRocketFetchedAt
        case history
    }

    public static let `default` = MTWave28WalletsConfig()

    public func visualBalances(for provider: MTWalletProviderKind) -> [String: Double] {
        switch provider {
        case .gram: return gramBalances
        case .cryptoBot: return cryptoBotBalances
        case .xRocket: return xRocketBalances
        }
    }

    public mutating func setVisualBalance(_ value: Double, asset: String, provider: MTWalletProviderKind) {
        let clamped = max(0.0, value)
        let key = asset.uppercased()
        switch provider {
        case .gram: gramBalances[key] = clamped
        case .cryptoBot: cryptoBotBalances[key] = clamped
        case .xRocket: xRocketBalances[key] = clamped
        }
    }

    public func selectedChequeAsset(for provider: MTWalletProviderKind) -> String {
        return chequeAssetByProvider[provider.rawValue] ?? provider.defaultChequeAsset
    }

    public func selectedChequeAmount(for provider: MTWalletProviderKind) -> Double {
        let val = chequeAmountByProvider[provider.rawValue] ?? provider.defaultChequeAmount
        return val > 0 ? val : provider.defaultChequeAmount
    }
}

// MARK: - Main Wave 28 Wallets Module

public enum MTMediaTokWave28Wallets {
    private static let configStorageKey = "mediatok.wave28.wallets.config.v1"
    private static let ratesStorageKey = "mediatok.wave28.wallets.rates.v1"

    private static let keychainService = "com.mediatok.wave28.wallets"
    private static let cryptoPayKeychainAccount = "crypto_pay_api_token_v1"
    private static let rocketPayKeychainAccount = "xrocket_pay_api_key_v1"

    // Official GRAM Jetton Master on TON Mainnet
    public static let gramJettonMasterFriendly = "EQC47093oX5Xhb0xuk2lCr2RhS8rj-vul61u4W2UH5ORmG_O"
    private static let gramJettonMasterRawPrefix = "0:b4ef4f77a17e5785b"

    fileprivate static let stateBox = MTWave28Box<(
        config: MTWave28WalletsConfig,
        rates: MTWalletSpotRates,
        ratesInFlight: Bool,
        ratesWaiters: [(MTWalletSpotRates) -> Void],
        lastContext: AccountContext?,
        cachedBioAddresses: [Int64: String]
    )>((
        .default,
        .fallback,
        false,
        [],
        nil,
        [:]
    ))

    // MARK: - Registration

    public static func register() {
        let loadedCfg: MTWave28WalletsConfig
        if let raw = UserDefaults.standard.data(forKey: configStorageKey),
           let decoded = try? JSONDecoder().decode(MTWave28WalletsConfig.self, from: raw) {
            loadedCfg = decoded
        } else {
            loadedCfg = .default
        }

        let loadedRates: MTWalletSpotRates
        if let rawRates = UserDefaults.standard.data(forKey: ratesStorageKey),
           let decodedRates = try? JSONDecoder().decode(MTWalletSpotRates.self, from: rawRates) {
            loadedRates = decodedRates
        } else {
            loadedRates = .fallback
        }

        stateBox.withLock { st in
            st.config = loadedCfg
            st.rates = loadedRates
        }

        // 1. Direct 3-item injection into ••• menu of ANY profile (order: 135)
        MTPeerInfoHooks.menuItems.register({ infoCtx in
            return MTMediaTokWave28Wallets.buildPeerInfoMenuItems(infoCtx)
        }, order: 135)

        // 2. Live portfolio row in own profile (or all profiles if enabled) (order: 135)
        MTPeerInfoHooks.infoRows.register({ infoCtx in
            return MTMediaTokWave28Wallets.buildPeerInfoRows(infoCtx)
        }, order: 135)

        // 3. Outgoing chat commands (.gram, .send, .cryptobot, .xrocket, .wallets) (order: 84)
        MTChatScreenHooks.willSendText.register({ request, _ in
            return MTMediaTokWave28Wallets.interceptChatCommands(request)
        }, order: 84)

        // 4. Refresh live CoinGecko rates on root load & URL scheme support
        MTLifecycleHooks.rootControllersDidLoad.register({ context, _ in
            MTMediaTokWave28Wallets.stateBox.withLock { $0.lastContext = context }
            MTMediaTokWave28Wallets.refreshSpotRatesIfNeeded(force: false, completion: nil)
        }, order: 52)

        MTLifecycleHooks.openURL.register({ url, context, _ in
            return MTMediaTokWave28Wallets.handleCustomURL(url, context: context)
        }, order: 52)
    }

    // MARK: - Slash Command Reference (.help integration)

    public static func helpCommands() -> [(String, String)] {
        return [
            (".wallets", "Единый мульти-хаб кошельков Gram • CryptoBot • xRocket (Визуал + Рил)"),
            (".gram", "Кошелёк Gram (@gram) или .gram <сумма> [GRAM|TON|USDT] [коммент] — чек в чат"),
            (".send", "Кошелёк CryptoBot (@send) или .send <сумма> [USDT|TON|BTC|GRAM] [коммент] — чек в чат"),
            (".cryptobot", "Открыть кошелёк CryptoBot (@send) или мгновенно кинуть визуал-чек"),
            (".xrocket", "Кошелёк xRocket (@xrocket) или .xrocket <сумма> [TON|USDT|XROCK|GRAM] [коммент]")
        ]
    }

    // MARK: - Thread-Safe Config & Rates Persistence

    public static func loadConfig() -> MTWave28WalletsConfig {
        return stateBox.withLock { $0.config }
    }

    public static func saveConfig(_ updated: MTWave28WalletsConfig) {
        var normalized = updated
        if normalized.history.count > 150 {
            normalized.history = Array(normalized.history.prefix(150))
        }
        stateBox.withLock { $0.config = normalized }
        if let data = try? JSONEncoder().encode(normalized) {
            UserDefaults.standard.set(data, forKey: configStorageKey)
        }
    }

    public static func updateConfig(_ mutate: (inout MTWave28WalletsConfig) -> Void) {
        let next = stateBox.withLock { st -> MTWave28WalletsConfig in
            mutate(&st.config)
            if st.config.history.count > 150 {
                st.config.history = Array(st.config.history.prefix(150))
            }
            return st.config
        }
        if let data = try? JSONEncoder().encode(next) {
            UserDefaults.standard.set(data, forKey: configStorageKey)
        }
    }

    public static func currentRates() -> MTWalletSpotRates {
        return stateBox.withLock { $0.rates }
    }

    public static func totalCombinedVisualPortfolio() -> (usd: Double, rub: Double) {
        let (cfg, rates) = stateBox.withLock { ($0.config, $0.rates) }
        let g = rates.sumPortfolio(cfg.gramBalances)
        let c = rates.sumPortfolio(cfg.cryptoBotBalances)
        let x = rates.sumPortfolio(cfg.xRocketBalances)
        return (g.usd + c.usd + x.usd, g.rub + c.rub + x.rub)
    }

    // MARK: - Keychain Storage (SecItemAdd / SecItemCopyMatching + Sideload -34018 Protected Fallback)

    private static func sideloadFallbackURL(account: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let dir = base.appendingPathComponent("MTWave28Keychain", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [
            .protectionKey: FileProtectionType.completeUntilFirstUserAuthentication
        ])
        let digest = SHA256.hash(data: Data("\(keychainService):\(account)".utf8)).map { String(format: "%02x", $0) }.joined()
        return dir.appendingPathComponent("\(digest).bin")
    }

    private static func sideloadCipherKey() -> SymmetricKey {
        let vendor = UIDevice.current.identifierForVendor?.uuidString ?? "mt-wave28-device"
        let hash = SHA256.hash(data: Data("mediatok.wave28.kc.v1:\(vendor)".utf8))
        return SymmetricKey(data: hash)
    }

    private static func keychainSaveString(_ value: String, account: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            keychainDelete(account: account)
            return true
        }
        let rawData = Data(trimmed.utf8)
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(baseQuery as CFDictionary)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = rawData
        addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(addQuery as CFDictionary, nil)
        if status == errSecSuccess {
            return true
        }

        // Sideload certificate fallback (-34018 errSecMissingEntitlement)
        if let sealed = try? AES.GCM.seal(rawData, using: sideloadCipherKey()),
           let combined = sealed.combined {
            let fileUrl = sideloadFallbackURL(account: account)
            if (try? combined.write(to: fileUrl, options: .atomic)) != nil {
                try? FileManager.default.setAttributes(
                    [.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                    ofItemAtPath: fileUrl.path
                )
                return true
            }
        }
        return false
    }

    private static func keychainLoadString(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data, let str = String(data: data, encoding: .utf8), !str.isEmpty {
            return str
        }
        let fileUrl = sideloadFallbackURL(account: account)
        if let combined = try? Data(contentsOf: fileUrl),
           let box = try? AES.GCM.SealedBox(combined: combined),
           let opened = try? AES.GCM.open(box, using: sideloadCipherKey()),
           let str = String(data: opened, encoding: .utf8), !str.isEmpty {
            return str
        }
        return nil
    }

    private static func keychainDelete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: keychainService,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        try? FileManager.default.removeItem(at: sideloadFallbackURL(account: account))
    }

    public static var cryptoPayApiToken: String? {
        get { keychainLoadString(account: cryptoPayKeychainAccount) }
        set { _ = keychainSaveString(newValue ?? "", account: cryptoPayKeychainAccount) }
    }

    public static var xRocketPayApiKey: String? {
        get { keychainLoadString(account: rocketPayKeychainAccount) }
        set { _ = keychainSaveString(newValue ?? "", account: rocketPayKeychainAccount) }
    }

    public static func maskedTokenSummary(_ token: String?) -> String {
        guard let t = token, !t.isEmpty else { return "Не задан" }
        if t.count <= 10 {
            return "Сохранён в Keychain"
        }
        return "\(t.prefix(5))…\(t.suffix(4)) (Keychain)"
    }

    // MARK: - Live CoinGecko USD ($) & RUB (₽) Spot Rates

    public static func refreshSpotRatesIfNeeded(force: Bool = false, completion: ((MTWalletSpotRates) -> Void)? = nil) {
        let now = Date().timeIntervalSince1970
        enum FetchDecision {
            case cacheHit(MTWalletSpotRates)
            case joinedInFlight
            case startFetch
        }
        let decision = stateBox.withLock { st -> FetchDecision in
            if !force && (now - st.rates.fetchedAt) < 45.0 {
                return .cacheHit(st.rates)
            }
            if st.ratesInFlight {
                if let completion {
                    st.ratesWaiters.append(completion)
                }
                return .joinedInFlight
            }
            st.ratesInFlight = true
            if let completion {
                st.ratesWaiters.append(completion)
            }
            return .startFetch
        }
        switch decision {
        case let .cacheHit(cached):
            if let completion {
                DispatchQueue.main.async {
                    completion(cached)
                }
            }
            return
        case .joinedInFlight:
            return
        case .startFetch:
            break
        }

        let endpoint = "https://api.coingecko.com/api/v3/simple/price?ids=the-open-network,gram,tether,bitcoin,ethereum,notcoin,tron&vs_currencies=usd,rub"
        guard let url = URL(string: endpoint) else {
            let (cached, waiters) = stateBox.withLock { st -> (MTWalletSpotRates, [(MTWalletSpotRates) -> Void]) in
                st.ratesInFlight = false
                let pending = st.ratesWaiters
                st.ratesWaiters.removeAll()
                return (st.rates, pending)
            }
            DispatchQueue.main.async {
                for cb in waiters { cb(cached) }
            }
            return
        }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8.0)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let prev = stateBox.withLock { $0.rates }
            var next = prev

            if let data,
               let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                func readPair(_ id: String, defUsd: Double, defRub: Double) -> (Double, Double) {
                    guard let obj = root[id] as? [String: Any] else { return (defUsd, defRub) }
                    let u = (obj["usd"] as? NSNumber)?.doubleValue ?? defUsd
                    let r = (obj["rub"] as? NSNumber)?.doubleValue ?? defRub
                    return (u > 0 ? u : defUsd, r > 0 ? r : defRub)
                }

                let ton = readPair("the-open-network", defUsd: prev.tonUsd, defRub: prev.tonRub)
                let gram = readPair("gram", defUsd: prev.gramUsd, defRub: prev.gramRub)
                let usdt = readPair("tether", defUsd: prev.usdtUsd, defRub: prev.usdtRub)
                let btc = readPair("bitcoin", defUsd: prev.btcUsd, defRub: prev.btcRub)
                let eth = readPair("ethereum", defUsd: prev.ethUsd, defRub: prev.ethRub)
                let notc = readPair("notcoin", defUsd: prev.notUsd, defRub: prev.notRub)
                let trx = readPair("tron", defUsd: prev.trxUsd, defRub: prev.trxRub)

                let fxRubPerUsd = usdt.0 > 0 ? (usdt.1 / usdt.0) : 96.4
                let xrockUsd = max(0.005, (ton.0 * 0.00915 * 10000.0).rounded() / 10000.0)
                let xrockRub = (xrockUsd * fxRubPerUsd * 100.0).rounded() / 100.0

                next = MTWalletSpotRates(
                    tonUsd: ton.0,
                    tonRub: ton.1,
                    gramUsd: gram.0,
                    gramRub: gram.1,
                    usdtUsd: usdt.0,
                    usdtRub: usdt.1,
                    btcUsd: btc.0,
                    btcRub: btc.1,
                    ethUsd: eth.0,
                    ethRub: eth.1,
                    notUsd: notc.0,
                    notRub: notc.1,
                    trxUsd: trx.0,
                    trxRub: trx.1,
                    xrockUsd: xrockUsd,
                    xrockRub: xrockRub,
                    fetchedAt: Date().timeIntervalSince1970
                )
                if let encoded = try? JSONEncoder().encode(next) {
                    UserDefaults.standard.set(encoded, forKey: ratesStorageKey)
                }
            }

            let waiters = stateBox.withLock { st -> [(MTWalletSpotRates) -> Void] in
                st.rates = next
                st.ratesInFlight = false
                let pending = st.ratesWaiters
                st.ratesWaiters.removeAll()
                return pending
            }
            DispatchQueue.main.async {
                for cb in waiters { cb(next) }
            }
        }.resume()
    }

    // MARK: - Formatting Helpers

    fileprivate static func formatCryptoAmount(_ value: Double, asset: String? = nil) -> String {
        let absVal = abs(value)
        if absVal == 0 {
            return "0"
        }
        let upper = (asset ?? "").uppercased()
        if upper == "BTC" || upper == "ETH" {
            let s = String(format: "%.6f", value)
            return trimTrailingDecimalZeros(s)
        }
        if absVal >= 1000.0 && abs(value.rounded() - value) < 0.0001 {
            let nf = NumberFormatter()
            nf.numberStyle = .decimal
            nf.groupingSeparator = " "
            nf.maximumFractionDigits = 0
            return nf.string(from: NSNumber(value: value.rounded())) ?? String(format: "%.0f", value)
        }
        if absVal >= 1.0 {
            return trimTrailingDecimalZeros(String(format: "%.2f", value))
        }
        return trimTrailingDecimalZeros(String(format: "%.4f", value))
    }

    private static func trimTrailingDecimalZeros(_ raw: String) -> String {
        guard raw.contains(".") else { return raw }
        var s = raw
        while s.hasSuffix("0") {
            s.removeLast()
        }
        if s.hasSuffix(".") {
            s.removeLast()
        }
        return s.isEmpty ? "0" : s
    }

    fileprivate static func formatFiatPair(usd: Double, rub: Double) -> String {
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.groupingSeparator = " "
        nf.decimalSeparator = "."
        nf.minimumFractionDigits = usd >= 100 ? 0 : 2
        nf.maximumFractionDigits = usd >= 100 ? 0 : 2
        let usdStr = nf.string(from: NSNumber(value: usd)) ?? String(format: "%.2f", usd)

        let rf = NumberFormatter()
        rf.numberStyle = .decimal
        rf.groupingSeparator = " "
        rf.maximumFractionDigits = 0
        let rubStr = rf.string(from: NSNumber(value: rub.rounded())) ?? String(format: "%.0f", rub)
        return "$\(usdStr) • \(rubStr) ₽"
    }

    fileprivate static func parseFlexibleAmount(_ raw: String) -> Double? {
        var cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .lowercased()
        guard !cleaned.isEmpty else { return nil }
        var multiplier = 1.0
        if cleaned.hasSuffix("k") || cleaned.hasSuffix("к") {
            multiplier = 1_000.0
            cleaned.removeLast()
        } else if cleaned.hasSuffix("m") || cleaned.hasSuffix("м") {
            multiplier = 1_000_000.0
            cleaned.removeLast()
        }
        guard let base = Double(cleaned), base.isFinite, base >= 0 else { return nil }
        return base * multiplier
    }

    private static func randomAlphanumeric(_ count: Int) -> String {
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789")
        var out = ""
        out.reserveCapacity(count)
        for _ in 0 ..< count {
            if let c = chars.randomElement() {
                out.append(c)
            }
        }
        return out
    }

    // MARK: - Profile Bio TON/Gram Address Auto-Discovery

    public static func extractTonWalletAddress(from text: String?) -> String? {
        guard let text, !text.isEmpty else { return nil }
        let pattern = "(?:EQ|UQ)[A-Za-z0-9_-]{46}"
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)),
              match.range.location != NSNotFound else {
            return nil
        }
        return ns.substring(with: match.range)
    }

    private static func extractAboutText(from cachedData: CachedPeerData?) -> String? {
        if let u = cachedData as? CachedUserData {
            return u.about
        }
        if let c = cachedData as? CachedChannelData {
            return c.about
        }
        if let g = cachedData as? CachedGroupData {
            return g.about
        }
        if let cm = cachedData as? CachedCommunityData {
            return cm.about
        }
        return nil
    }

    public static func inspectPeerBioTonAddress(context: AccountContext, peerId: PeerId, completion: @escaping (String?, String?) -> Void) {
        let _ = (context.account.postbox.transaction { tx -> (String?, String?) in
            let title = tx.getPeer(peerId).map { EnginePeer($0).compactDisplayTitle }
            let about = extractAboutText(from: tx.getPeerCachedData(peerId: peerId))
            let found = extractTonWalletAddress(from: about)
            return (found, title)
        } |> deliverOnMainQueue).startStandalone(next: { found, title in
            if let found {
                stateBox.withLock { $0.cachedBioAddresses[peerId.toInt64()] = found }
            }
            completion(found, title)
        })
    }

    // MARK: - PeerInfo ••• Menu & Profile Info Rows Hooks (order: 135)

    private static func buildPeerInfoMenuItems(_ infoCtx: MTPeerInfoContext) -> [ContextMenuItem] {
        let context = infoCtx.context
        let peerId = infoCtx.peer.id
        if let bioAddr = extractTonWalletAddress(from: extractAboutText(from: infoCtx.cachedData)) {
            stateBox.withLock { $0.cachedBioAddresses[peerId.toInt64()] = bioAddr }
        }

        let isOwnProfile = (peerId == context.account.peerId)
        return MTWalletProviderKind.allCases.map { provider in
            .action(ContextMenuActionItem(
                text: provider.peerMenuTitle(isOwnProfile: isOwnProfile),
                icon: { _ in
                    return provider.brandBadgeIcon(size: 24.0)
                },
                action: { [weak controller = infoCtx.controller] _, f in
                    f(.default)
                    presentProviderWallet(context: context, provider: provider, peerId: peerId, from: controller)
                }
            ))
        }
    }

    private static func buildPeerInfoRows(_ infoCtx: MTPeerInfoContext) -> [MTPeerInfoRow] {
        let context = infoCtx.context
        let peerId = infoCtx.peer.id
        let isOwnProfile = (peerId == context.account.peerId)
        let cfg = loadConfig()

        let bioAddr = extractTonWalletAddress(from: extractAboutText(from: infoCtx.cachedData))
        if let bioAddr {
            stateBox.withLock { $0.cachedBioAddresses[peerId.toInt64()] = bioAddr }
        }

        guard isOwnProfile || cfg.showPortfolioRowInAllProfiles || bioAddr != nil else {
            return []
        }

        let totals = totalCombinedVisualPortfolio()
        let rates = currentRates()
        var realUsd = 0.0
        var realRub = 0.0
        if let onChain = cfg.lastOnChainSnapshot {
            let t = rates.convert(amount: onChain.tonBalance, asset: "TON")
            let g = rates.convert(amount: onChain.gramBalance, asset: "GRAM")
            let u = rates.convert(amount: onChain.usdtBalance, asset: "USDT")
            realUsd += t.usd + g.usd + u.usd
            realRub += t.rub + g.rub + u.rub
        }
        let cbReal = rates.sumPortfolio(cfg.realCryptoBotBalances)
        let xrReal = rates.sumPortfolio(cfg.realXRocketBalances)
        realUsd += cbReal.usd + xrReal.usd
        realRub += cbReal.rub + xrReal.rub

        let valueText: String
        if !isOwnProfile, let bioAddr {
            let shortAddr = "\(bioAddr.prefix(6))…\(bioAddr.suffix(6))"
            valueText = "Портфель: \(formatFiatPair(usd: totals.usd, rub: totals.rub)) • В БИО: \(shortAddr)"
        } else if realUsd > 0.001 {
            valueText = "Визуал: \(formatFiatPair(usd: totals.usd, rub: totals.rub)) • Рил: \(formatFiatPair(usd: realUsd, rub: realRub))"
        } else {
            valueText = "Портфель: \(formatFiatPair(usd: totals.usd, rub: totals.rub))"
        }

        return [
            MTPeerInfoRow(
                id: "wave28.profile.multiwallets",
                label: "Gram • CryptoBot • xRocket",
                text: valueText,
                action: { [weak controller = infoCtx.controller] in
                    presentMultiWalletsHub(context: context, peerId: peerId, from: controller)
                },
                longTapAction: { [weak controller = infoCtx.controller] in
                    let buttons: [(String, Bool, () -> Void)] = MTWalletProviderKind.allCases.map { prov in
                        (prov.peerMenuTitle, false, {
                            presentProviderWallet(context: context, provider: prov, peerId: peerId, from: controller)
                        })
                    }
                    mtPresentNativeActionSheet(
                        context: context,
                        from: controller,
                        title: "Быстрый выбор кошелька",
                        buttons: buttons
                    )
                }
            )
        ]
    }

    private static func handleCustomURL(_ url: URL, context: AccountContext) -> Bool {
        guard url.scheme?.lowercased() == "mediatok" else { return false }
        let host = (url.host ?? "").lowercased()
        switch host {
        case "wallets":
            presentMultiWalletsHub(context: context, peerId: nil)
            return true
        case "gram":
            presentProviderWallet(context: context, provider: .gram, peerId: nil)
            return true
        case "cryptobot", "send":
            presentProviderWallet(context: context, provider: .cryptoBot, peerId: nil)
            return true
        case "xrocket":
            presentProviderWallet(context: context, provider: .xRocket, peerId: nil)
            return true
        default:
            return false
        }
    }

    // MARK: - Outgoing Chat Commands (.gram, .send, .cryptobot, .xrocket, .wallets)

    private static func interceptChatCommands(_ request: MTComposedTextRequest) -> Bool {
        let raw = request.state.inputText.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.hasPrefix(".") else { return false }
        let parts = raw.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
        guard let cmd = parts.first?.lowercased() else { return false }
        let peerId = request.chatLocation.peerId
        let context = request.context

        if cmd == ".wallets" || cmd == ".wallet" {
            request.replace(ChatTextInputState())
            DispatchQueue.main.async {
                presentMultiWalletsHub(context: context, peerId: peerId)
            }
            return true
        }

        let matchedProvider: MTWalletProviderKind?
        switch cmd {
        case ".gram":
            matchedProvider = .gram
        case ".send", ".cryptobot":
            matchedProvider = .cryptoBot
        case ".xrocket":
            matchedProvider = .xRocket
        default:
            matchedProvider = nil
        }

        guard let provider = matchedProvider else {
            return false
        }

        request.replace(ChatTextInputState())

        // Bare command (.gram / .send / .cryptobot / .xrocket) -> open provider wallet screen
        if parts.count == 1 {
            DispatchQueue.main.async {
                presentProviderWallet(context: context, provider: provider, peerId: peerId)
            }
            return true
        }

        // Quick cheque injection: .gram <amount> [ASSET] [comment...]
        guard let targetPeerId = peerId else {
            DispatchQueue.main.async {
                presentProviderWallet(context: context, provider: provider, peerId: nil)
            }
            return true
        }

        guard let parsedAmount = parseFlexibleAmount(parts[1]), parsedAmount > 0 else {
            DispatchQueue.main.async {
                mtPresentNativeToast(context: context, text: "Формат: \(cmd) <сумма> [\(provider.supportedAssets.joined(separator: "|"))] [коммент]")
            }
            return true
        }

        let knownAssets: Set<String> = ["GRAM", "TON", "USDT", "BTC", "ETH", "NOT", "XROCK", "TRX"]
        var chosenAsset = provider.defaultChequeAsset
        var commentStartIndex = 2
        if parts.count >= 3 {
            let candidate = parts[2].uppercased()
            if knownAssets.contains(candidate) {
                chosenAsset = candidate
                commentStartIndex = 3
            }
        }
        let comment = parts.count > commentStartIndex
            ? parts[commentStartIndex...].joined(separator: " ")
            : ""

        DispatchQueue.main.async {
            sendVisualChequeToPeer(
                context: context,
                targetPeerId: targetPeerId,
                provider: provider,
                direction: .outgoingFromMe,
                asset: chosenAsset,
                amount: parsedAmount,
                activations: 1,
                comment: comment,
                password: "",
                from: nil,
                completion: nil
            )
        }
        return true
    }

    // MARK: - 1:1 Native Visual Cheque Injection into Postbox (StoreMessage + via @bot + Inline Button)

    private struct MTUTF16MessageBuilder {
        private(set) var text: String = ""
        private(set) var entities: [MessageTextEntity] = []

        private var utf16Length: Int {
            return (self.text as NSString).length
        }

        mutating func appendPlain(_ str: String) {
            self.text += str
        }

        mutating func appendStyled(_ str: String, type: MessageTextEntityType) {
            guard !str.isEmpty else { return }
            let start = self.utf16Length
            self.text += str
            let end = self.utf16Length
            if end > start {
                self.entities.append(MessageTextEntity(range: start ..< end, type: type))
            }
        }
    }

    public static func sendVisualChequeToPeer(
        context: AccountContext,
        targetPeerId: PeerId,
        provider: MTWalletProviderKind,
        direction: MTWalletChequeDirection,
        asset: String,
        amount: Double,
        activations: Int,
        comment: String,
        password: String,
        from sourceController: ViewController? = nil,
        completion: ((String) -> Void)? = nil
    ) {
        let cleanAsset = asset.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let safeAmount = max(0.000001, amount)
        let safeActivations = max(1, min(10_000, activations))
        let totalAmount = safeAmount * Double(safeActivations)
        let cleanComment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)

        let rates = currentRates()
        let singleFiat = rates.convert(amount: safeAmount, asset: cleanAsset)
        let totalFiat = rates.convert(amount: totalAmount, asset: cleanAsset)

        let rawToken = randomAlphanumeric(10)
        let chequeCode: String
        let checkUrl: String
        let buttonTitle: String
        let fmtSingle = formatCryptoAmount(safeAmount, asset: cleanAsset)
        let fmtTotal = formatCryptoAmount(totalAmount, asset: cleanAsset)
        let fmtSingleUsd = String(format: singleFiat.usd >= 100 ? "%.0f" : "%.2f", singleFiat.usd)

        switch provider {
        case .gram:
            chequeCode = "GRM-\(rawToken)"
            checkUrl = "https://t.me/gram?start=check_\(rawToken)"
            buttonTitle = "💎 Получить \(fmtSingle) \(cleanAsset)"
        case .cryptoBot:
            chequeCode = "CQ\(rawToken)"
            checkUrl = "https://t.me/send?start=CQ\(rawToken)"
            buttonTitle = "🦋 Получить \(fmtSingle) \(cleanAsset) ($\(fmtSingleUsd))"
        case .xRocket:
            chequeCode = "mc_\(rawToken)"
            checkUrl = "https://t.me/xrocket?start=mc_\(rawToken)"
            buttonTitle = "🚀 Активировать чек \(fmtSingle) \(cleanAsset)"
        }

        var builder = MTUTF16MessageBuilder()
        if safeActivations > 1 {
            builder.appendStyled("\(provider.emoji) Мульти-чек на \(fmtSingle) \(cleanAsset) × \(safeActivations)", type: .Bold)
            builder.appendPlain("\nОбщий пул: ")
            builder.appendStyled("\(fmtTotal) \(cleanAsset)", type: .Bold)
            builder.appendPlain(" (")
            builder.appendStyled(formatFiatPair(usd: totalFiat.usd, rub: totalFiat.rub), type: .Italic)
            builder.appendPlain(")")
        } else {
            builder.appendStyled("\(provider.emoji) Чек на \(fmtSingle) \(cleanAsset)", type: .Bold)
            builder.appendPlain("\nСумма в валюте: ")
            builder.appendStyled(formatFiatPair(usd: singleFiat.usd, rub: singleFiat.rub), type: .Bold)
        }

        builder.appendPlain("\nАктиваций: ")
        builder.appendStyled("0/\(safeActivations)", type: .Code)
        builder.appendPlain(" • Чек: ")
        builder.appendStyled(chequeCode, type: .Code)

        if !cleanPassword.isEmpty {
            builder.appendPlain("\n")
            builder.appendStyled("🔒 Чек защищён паролем", type: .Italic)
        }
        if !cleanComment.isEmpty {
            builder.appendPlain("\n\n")
            builder.appendStyled("💬 \(cleanComment)", type: .BlockQuote(isCollapsed: false))
        }

        let builtText = builder.text
        let builtEntities = builder.entities
        let botUsername = provider.botUsername

        // Resolve real bot (@gram / @send / @xrocket) with fast 2.0s offline fallback so "via @bot" ALWAYS renders
        let resolveSignal = context.engine.peers.resolvePeerByName(name: botUsername, referrer: nil)
            |> filter { res in
                if case .progress = res { return false }
                return true
            }
            |> take(1)
            |> timeout(2.0, queue: .mainQueue(), alternate: .single(.result(nil)))

        let _ = (resolveSignal |> deliverOnMainQueue).startStandalone(next: { resolveResult in
            var resolvedBotPeerId: PeerId?
            if case let .result(maybePeer) = resolveResult, let botPeer = maybePeer {
                resolvedBotPeerId = botPeer.id
            }

            let isIncoming = (direction == .incomingFromPeer)
            let authorPeerId = isIncoming ? targetPeerId : context.account.peerId
            let flags: StoreMessageFlags = isIncoming ? [.Incoming] : []

            let replyMarkup = ReplyMarkupMessageAttribute(
                rows: [
                    ReplyMarkupRow(buttons: [
                        ReplyMarkupButton(
                            title: buttonTitle,
                            titleWhenForwarded: nil,
                            action: .url(checkUrl),
                            style: ReplyMarkupButton.Style(color: .primary, iconFileId: nil)
                        )
                    ])
                ],
                flags: [.inline],
                placeholder: nil
            )

            let attributes: [MessageAttribute] = [
                TextEntitiesMessageAttribute(entities: builtEntities),
                InlineBotMessageAttribute(peerId: resolvedBotPeerId, title: botUsername),
                replyMarkup
            ]

            let randomGlobalId = Int64.random(in: Int64.min ... Int64.max)
            let nowTs = Int32(Date().timeIntervalSince1970)

            let _ = (context.account.postbox.transaction { transaction -> String in
                let peerTitle = transaction.getPeer(targetPeerId).map { EnginePeer($0).compactDisplayTitle }
                    ?? "ID \(targetPeerId.id._internalGetInt64Value())"
                let topTs = transaction.getTopPeerMessageIndex(peerId: targetPeerId)?.timestamp ?? 0
                let effectiveTs = max(nowTs, topTs + 1)
                let (tags, globalTags) = tagsForStoreMessage(
                    incoming: isIncoming,
                    attributes: attributes,
                    media: [],
                    textEntities: builtEntities,
                    isPinned: false
                )

                let storeMessage = StoreMessage(
                    peerId: targetPeerId,
                    namespace: Namespaces.Message.Local,
                    customStableId: nil,
                    globallyUniqueId: randomGlobalId,
                    groupingKey: nil,
                    threadId: nil,
                    timestamp: effectiveTs,
                    flags: flags,
                    tags: tags,
                    globalTags: globalTags,
                    localTags: [],
                    forwardInfo: nil,
                    authorId: authorPeerId,
                    text: builtText,
                    attributes: attributes,
                    media: []
                )
                let _ = transaction.addMessages([storeMessage], location: .Random)
                return peerTitle
            } |> deliverOnMainQueue).startStandalone(next: { peerTitle in
                updateConfig { cfg in
                    let cur = cfg.visualBalances(for: provider)[cleanAsset] ?? 0.0
                    if isIncoming {
                        cfg.setVisualBalance(cur + totalAmount, asset: cleanAsset, provider: provider)
                    } else {
                        cfg.setVisualBalance(max(0.0, cur - totalAmount), asset: cleanAsset, provider: provider)
                    }
                    if provider == .xRocket && safeActivations > 1 && !isIncoming {
                        cfg.xRocketMultiChequesCount += 1
                        cfg.xRocketMultiChequesActivations += safeActivations
                    }
                    let entry = MTWalletHistoryEntry(
                        provider: provider,
                        isRealMode: false,
                        direction: direction,
                        asset: cleanAsset,
                        amount: totalAmount,
                        activations: safeActivations,
                        usdValue: totalFiat.usd,
                        rubValue: totalFiat.rub,
                        peerIdRaw: targetPeerId.toInt64(),
                        peerTitle: peerTitle,
                        chequeCode: chequeCode,
                        comment: cleanComment
                    )
                    cfg.history.insert(entry, at: 0)
                }

                let toastMsg = isIncoming
                    ? "Входящий чек +\(fmtTotal) \(cleanAsset) via @\(botUsername) добавлен в «\(peerTitle)»"
                    : "Чек \(fmtTotal) \(cleanAsset) via @\(botUsername) отправлен в «\(peerTitle)»"
                mtPresentNativeToast(
                    context: context,
                    from: sourceController,
                    text: toastMsg,
                    actionTitle: "Открыть чат",
                    action: {
                        openChatWithPeer(context: context, peerId: targetPeerId, prefillText: nil, from: sourceController)
                    }
                )
                completion?(chequeCode)
            })
        })
    }

    // MARK: - REAL Mode 1: TonAPI v2 On-Chain TON + GRAM Jetton + USDT Jetton

    private static func encodeTonAddressPathSegment(_ address: String) -> String? {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/+?")
        return address.addingPercentEncoding(withAllowedCharacters: allowed)
    }

    public static func fetchRealOnChainBalances(
        address: String,
        completion: @escaping (Result<MTWalletOnChainSnapshot, Error>) -> Void
    ) {
        let cleanAddr = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleanAddr.count >= 32 else {
            let err = NSError(domain: "MTWave28", code: 400, userInfo: [NSLocalizedDescriptionKey: "Укажите корректный TON-адрес (UQ... или EQ...)"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }
        guard let encodedAddr = encodeTonAddressPathSegment(cleanAddr),
              let accUrl = URL(string: "https://tonapi.io/v2/accounts/\(encodedAddr)"),
              let jetUrl = URL(string: "https://tonapi.io/v2/accounts/\(encodedAddr)/jettons") else {
            let err = NSError(domain: "MTWave28", code: 400, userInfo: [NSLocalizedDescriptionKey: "Неверный формат адреса для TonAPI v2"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }

        let group = DispatchGroup()
        let resultBox = MTWave28Box<(
            tonNano: Double?,
            status: String,
            gram: Double,
            usdt: Double,
            extras: [String: Double],
            netError: Error?
        )>((nil, "unknown", 0.0, 0.0, [:], nil))

        group.enter()
        var accReq = URLRequest(url: accUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        accReq.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: accReq) { data, resp, err in
            defer { group.leave() }
            if let err {
                resultBox.withLock { $0.netError = err }
                return
            }
            let statusCode = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let parseErr = NSError(domain: "MTWave28", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "TonAPI вернул пустой ответ (HTTP \(statusCode))"])
                resultBox.withLock { $0.netError = parseErr }
                return
            }
            if statusCode >= 400 {
                let msg = (json["error"] as? String) ?? "Ошибка TonAPI (HTTP \(statusCode))"
                let apiErr = NSError(domain: "MTWave28", code: statusCode, userInfo: [NSLocalizedDescriptionKey: msg])
                resultBox.withLock { $0.netError = apiErr }
                return
            }
            let rawBal: Double
            if let n = json["balance"] as? NSNumber {
                rawBal = n.doubleValue
            } else if let s = json["balance"] as? String, let parsed = Double(s) {
                rawBal = parsed
            } else {
                rawBal = 0.0
            }
            let st = (json["status"] as? String) ?? "active"
            resultBox.withLock { box in
                box.tonNano = rawBal
                box.status = st
            }
        }.resume()

        group.enter()
        var jetReq = URLRequest(url: jetUrl, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        jetReq.setValue("application/json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: jetReq) { data, _, _ in
            defer { group.leave() }
            guard let data,
                  let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let balances = json["balances"] as? [[String: Any]] else {
                return
            }
            var gramTotal = 0.0
            var usdtTotal = 0.0
            var extras: [String: Double] = [:]

            for item in balances {
                let rawStr: String
                if let s = item["balance"] as? String {
                    rawStr = s
                } else if let n = item["balance"] as? NSNumber {
                    rawStr = n.stringValue
                } else {
                    continue
                }
                guard let rawUnits = Double(rawStr), rawUnits > 0 else { continue }
                let jetton = (item["jetton"] as? [String: Any]) ?? [:]
                let symbol = ((jetton["symbol"] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let symbolUpper = symbol.uppercased()
                let masterAddr = (jetton["address"] as? String) ?? ""
                let masterLower = masterAddr.lowercased()

                let isGram = symbolUpper == "GRAM"
                    || masterLower.hasPrefix(gramJettonMasterRawPrefix)
                    || masterAddr == gramJettonMasterFriendly
                let isUsdt = symbolUpper == "USDT" || symbolUpper == "USD₮" || symbolUpper == "JUSDT"

                let defaultDec = isUsdt ? 6 : 9
                let decimals = (jetton["decimals"] as? NSNumber)?.intValue ?? defaultDec
                let humanAmount = rawUnits / pow(10.0, Double(max(0, min(18, decimals))))
                guard humanAmount > 0 else { continue }

                if isGram {
                    gramTotal += humanAmount
                } else if isUsdt {
                    usdtTotal += humanAmount
                } else if !symbolUpper.isEmpty && extras.count < 8 {
                    extras[symbolUpper, default: 0.0] += humanAmount
                }
            }

            resultBox.withLock { box in
                box.gram = gramTotal
                box.usdt = usdtTotal
                box.extras = extras
            }
        }.resume()

        group.notify(queue: .main) {
            let final = resultBox.withLock { $0 }
            guard let nano = final.tonNano else {
                let err = final.netError ?? NSError(domain: "MTWave28", code: -1, userInfo: [NSLocalizedDescriptionKey: "Не удалось получить баланс из TonAPI v2"])
                completion(.failure(err))
                return
            }
            let snap = MTWalletOnChainSnapshot(
                address: cleanAddr,
                accountStatus: final.status,
                tonBalance: max(0.0, nano / 1_000_000_000.0),
                gramBalance: final.gram,
                usdtBalance: final.usdt,
                extraJettons: final.extras,
                fetchedAt: Date().timeIntervalSince1970
            )
            updateConfig { cfg in
                cfg.realBoundTonAddress = cleanAddr
                cfg.lastOnChainSnapshot = snap
            }
            completion(.success(snap))
        }
    }

    public static func openRealTonOrGramTransfer(
        recipientAddress: String,
        asset: String,
        amount: Double,
        comment: String
    ) -> Bool {
        let cleanAddr = recipientAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanAddr.isEmpty,
              let encodedAddr = encodeTonAddressPathSegment(cleanAddr) else {
            return false
        }
        guard amount.isFinite, amount >= 0.0 else {
            return false
        }

        let isGram = asset.uppercased() == "GRAM"
        let nanoUnits: Int64
        if amount == 0.0 {
            nanoUnits = 0
        } else {
            let scaled = (amount * 1_000_000_000.0).rounded()
            guard scaled.isFinite, scaled >= 0.0, scaled <= Double(Int64.max / 2) else {
                return false
            }
            nanoUnits = Int64(scaled)
        }

        var queryAllowed = CharacterSet.urlQueryAllowed
        queryAllowed.remove(charactersIn: "&+=?")

        var queryItems: [String] = []
        if isGram {
            queryItems.append("jetton=\(gramJettonMasterFriendly)")
        }
        if nanoUnits > 0 {
            queryItems.append("amount=\(nanoUnits)")
        }
        let cleanComment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanComment.isEmpty,
           let encodedText = cleanComment.addingPercentEncoding(withAllowedCharacters: queryAllowed) {
            queryItems.append("text=\(encodedText)")
        }
        let querySuffix = queryItems.isEmpty ? "" : ("?" + queryItems.joined(separator: "&"))

        guard let tonkeeperUrl = URL(string: "tonkeeper://transfer/\(encodedAddr)\(querySuffix)"),
              let tonkeeperWebFallback = URL(string: "https://app.tonkeeper.com/transfer/\(encodedAddr)\(querySuffix)") else {
            return false
        }

        UIApplication.shared.open(tonkeeperUrl, options: [:]) { opened in
            if !opened {
                UIApplication.shared.open(tonkeeperWebFallback, options: [:], completionHandler: nil)
            }
        }
        return true
    }

    // MARK: - REAL Mode 2: Official Crypto Pay API (@send — https://pay.crypt.bot/api/...)

    public static func fetchRealCryptoBotBalances(
        completion: @escaping (Result<[String: Double], Error>) -> Void
    ) {
        guard let token = cryptoPayApiToken, !token.isEmpty else {
            let err = NSError(domain: "CryptoPay", code: 401, userInfo: [NSLocalizedDescriptionKey: "Сначала укажите ваш Crypto-Pay-API-Token (от @send -> Crypto Pay -> Create App)"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }
        guard let url = URL(string: "https://pay.crypt.bot/api/getBalance") else { return }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        req.httpMethod = "GET"
        req.setValue(token, forHTTPHeaderField: "Crypto-Pay-API-Token")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: req) { data, resp, err in
            if let err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let data,
                  let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let e = NSError(domain: "CryptoPay", code: code, userInfo: [NSLocalizedDescriptionKey: "Некорректный ответ Crypto Pay API (HTTP \(code))"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }
            let ok = (root["ok"] as? Bool) ?? false
            guard ok, let items = root["result"] as? [[String: Any]] else {
                let errObj = root["error"] as? [String: Any]
                let errName = (errObj?["name"] as? String) ?? "UNAUTHORIZED"
                let e = NSError(domain: "CryptoPay", code: code, userInfo: [NSLocalizedDescriptionKey: "Ошибка Crypto Pay API: \(errName)"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            var parsed: [String: Double] = [:]
            for entry in items {
                guard let codeStr = (entry["currency_code"] as? String)?.uppercased() else { continue }
                let availStr = (entry["available"] as? String) ?? "0"
                let avail = Double(availStr) ?? (entry["available"] as? NSNumber)?.doubleValue ?? 0.0
                parsed[codeStr] = max(0.0, avail)
            }
            updateConfig { cfg in
                cfg.realCryptoBotBalances = parsed
                cfg.realCryptoBotFetchedAt = Date().timeIntervalSince1970
            }
            DispatchQueue.main.async {
                completion(.success(parsed))
            }
        }.resume()
    }

    public static func createRealCryptoBotChequeAndSend(
        context: AccountContext,
        targetPeerId: PeerId,
        asset: String,
        amount: Double,
        comment: String,
        from sourceController: ViewController? = nil,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        guard let token = cryptoPayApiToken, !token.isEmpty else {
            let err = NSError(domain: "CryptoPay", code: 401, userInfo: [NSLocalizedDescriptionKey: "Укажите Crypto-Pay-API-Token в секции Рил API"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }
        guard let url = URL(string: "https://pay.crypt.bot/api/createCheck") else { return }

        let cleanAsset = asset.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let effectiveAmount = (amount.isFinite && amount > 0) ? max(0.0001, amount) : 0.0001
        let amountStr = trimTrailingDecimalZeros(String(format: "%.6f", effectiveAmount))
        let payload: [String: Any] = [
            "asset": cleanAsset,
            "amount": amountStr
        ]

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12.0)
        req.httpMethod = "POST"
        req.setValue(token, forHTTPHeaderField: "Crypto-Pay-API-Token")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        URLSession.shared.dataTask(with: req) { data, resp, err in
            if let err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            let statusCode = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let data,
                  let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let e = NSError(domain: "CryptoPay", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "Пустой ответ Crypto Pay createCheck (HTTP \(statusCode))"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }
            let ok = (root["ok"] as? Bool) ?? false
            guard ok, let resObj = root["result"] as? [String: Any] else {
                let errObj = root["error"] as? [String: Any]
                let errName = (errObj?["name"] as? String) ?? "API_ERROR"
                let e = NSError(domain: "CryptoPay", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "Crypto Pay отклонил создание чека: \(errName)"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            let botCheckUrl: String
            if let u = resObj["bot_check_url"] as? String, !u.isEmpty {
                botCheckUrl = u
            } else if let checkId = resObj["check_id"] {
                botCheckUrl = "https://t.me/send?start=\(checkId)"
            } else {
                let e = NSError(domain: "CryptoPay", code: -2, userInfo: [NSLocalizedDescriptionKey: "В ответе Crypto Pay отсутствует bot_check_url"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            DispatchQueue.main.async {
                deliverRealApiChequeOutgoingMessage(
                    context: context,
                    targetPeerId: targetPeerId,
                    provider: .cryptoBot,
                    asset: cleanAsset,
                    totalAmount: effectiveAmount,
                    activations: 1,
                    chequeUrl: botCheckUrl,
                    comment: comment,
                    from: sourceController
                )
                fetchRealCryptoBotBalances { _ in }
                completion(.success(botCheckUrl))
            }
        }.resume()
    }

    // MARK: - REAL Mode 3: Official xRocket Pay API (@xrocket — https://pay.xrocket.tg/...)

    public static func fetchRealXRocketBalances(
        completion: @escaping (Result<[String: Double], Error>) -> Void
    ) {
        guard let apiKey = xRocketPayApiKey, !apiKey.isEmpty else {
            let err = NSError(domain: "xRocketPay", code: 401, userInfo: [NSLocalizedDescriptionKey: "Сначала укажите ваш Rocket-Pay-Key (от @xrocket -> Rocket Pay)"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }
        guard let url = URL(string: "https://pay.xrocket.tg/app/info") else { return }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10.0)
        req.httpMethod = "GET"
        req.setValue(apiKey, forHTTPHeaderField: "Rocket-Pay-Key")
        req.setValue("application/json", forHTTPHeaderField: "Accept")

        URLSession.shared.dataTask(with: req) { data, resp, err in
            if let err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let data,
                  let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let e = NSError(domain: "xRocketPay", code: code, userInfo: [NSLocalizedDescriptionKey: "Некорректный ответ xRocket Pay API (HTTP \(code))"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }
            let success = (root["success"] as? Bool) ?? false
            guard success, let dataObj = root["data"] as? [String: Any] else {
                let msg = (root["message"] as? String) ?? "Проверьте Rocket-Pay-Key"
                let e = NSError(domain: "xRocketPay", code: code, userInfo: [NSLocalizedDescriptionKey: "Ошибка xRocket Pay API: \(msg)"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            let appName = (dataObj["name"] as? String) ?? "Rocket App"
            let rawBalances = (dataObj["balances"] as? [[String: Any]]) ?? []
            var parsed: [String: Double] = [:]
            for item in rawBalances {
                guard let rawCur = (item["currency"] as? String)?.uppercased() else { continue }
                let normalizedCur = (rawCur == "TONCOIN") ? "TON" : rawCur
                let bal: Double
                if let n = item["balance"] as? NSNumber {
                    bal = n.doubleValue
                } else if let s = item["balance"] as? String, let d = Double(s) {
                    bal = d
                } else {
                    bal = 0.0
                }
                parsed[normalizedCur] = max(0.0, bal)
            }
            updateConfig { cfg in
                cfg.realXRocketBalances = parsed
                cfg.realXRocketAppName = appName
                cfg.realXRocketFetchedAt = Date().timeIntervalSince1970
            }
            DispatchQueue.main.async {
                completion(.success(parsed))
            }
        }.resume()
    }

    public static func createRealXRocketChequeAndSend(
        context: AccountContext,
        targetPeerId: PeerId,
        asset: String,
        amountPerUser: Double,
        activations: Int,
        comment: String,
        password: String,
        from sourceController: ViewController? = nil,
        completion: @escaping (Result<String, Error>) -> Void
    ) {
        guard let apiKey = xRocketPayApiKey, !apiKey.isEmpty else {
            let err = NSError(domain: "xRocketPay", code: 401, userInfo: [NSLocalizedDescriptionKey: "Укажите Rocket-Pay-Key в секции Рил API"])
            DispatchQueue.main.async { completion(.failure(err)) }
            return
        }
        guard let url = URL(string: "https://pay.xrocket.tg/multi-cheque") else { return }

        let cleanAsset = asset.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let apiCurrency = (cleanAsset == "TON") ? "TONCOIN" : cleanAsset
        let safeUsers = max(1, min(10_000, activations))
        let safePerUser = (amountPerUser.isFinite && amountPerUser > 0) ? max(0.0001, amountPerUser) : 0.0001

        var payload: [String: Any] = [
            "currency": apiCurrency,
            "chequePerUser": safePerUser,
            "usersNumber": safeUsers,
            "refProgram": 0,
            "sendNotifications": true,
            "enableCaptcha": false
        ]
        let cleanComment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanComment.isEmpty {
            payload["description"] = cleanComment
        }
        let cleanPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanPassword.isEmpty {
            payload["password"] = cleanPassword
        }

        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12.0)
        req.httpMethod = "POST"
        req.setValue(apiKey, forHTTPHeaderField: "Rocket-Pay-Key")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.httpBody = try? JSONSerialization.data(withJSONObject: payload)

        URLSession.shared.dataTask(with: req) { data, resp, err in
            if let err {
                DispatchQueue.main.async { completion(.failure(err)) }
                return
            }
            let statusCode = (resp as? HTTPURLResponse)?.statusCode ?? 0
            guard let data,
                  let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
                let e = NSError(domain: "xRocketPay", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "Пустой ответ xRocket multi-cheque (HTTP \(statusCode))"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }
            let success = (root["success"] as? Bool) ?? false
            guard success, let dataObj = root["data"] as? [String: Any] else {
                let msg = (root["message"] as? String) ?? "Отклонено xRocket Pay"
                let e = NSError(domain: "xRocketPay", code: statusCode, userInfo: [NSLocalizedDescriptionKey: "Ошибка создания чека xRocket: \(msg)"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            let checkLink: String
            if let l = dataObj["link"] as? String, !l.isEmpty {
                checkLink = l
            } else if let tg = dataObj["tgLink"] as? String, !tg.isEmpty {
                checkLink = tg
            } else if let idVal = dataObj["id"] {
                checkLink = "https://t.me/xrocket?start=mc_\(idVal)"
            } else {
                let e = NSError(domain: "xRocketPay", code: -2, userInfo: [NSLocalizedDescriptionKey: "В ответе xRocket отсутствует ссылка чека"])
                DispatchQueue.main.async { completion(.failure(e)) }
                return
            }

            let totalAmt = safePerUser * Double(safeUsers)
            DispatchQueue.main.async {
                deliverRealApiChequeOutgoingMessage(
                    context: context,
                    targetPeerId: targetPeerId,
                    provider: .xRocket,
                    asset: cleanAsset,
                    totalAmount: totalAmt,
                    activations: safeUsers,
                    chequeUrl: checkLink,
                    comment: cleanComment,
                    from: sourceController
                )
                fetchRealXRocketBalances { _ in }
                completion(.success(checkLink))
            }
        }.resume()
    }

    private static func deliverRealApiChequeOutgoingMessage(
        context: AccountContext,
        targetPeerId: PeerId,
        provider: MTWalletProviderKind,
        asset: String,
        totalAmount: Double,
        activations: Int,
        chequeUrl: String,
        comment: String,
        from sourceController: ViewController?
    ) {
        UIPasteboard.general.string = chequeUrl
        let rates = currentRates()
        let fiat = rates.convert(amount: totalAmount, asset: asset)
        let fmtAmt = formatCryptoAmount(totalAmount, asset: asset)

        var builder = MTUTF16MessageBuilder()
        builder.appendStyled("\(provider.emoji) Чек \(provider.shortBrand): \(fmtAmt) \(asset)", type: .Bold)
        builder.appendPlain(" (")
        builder.appendStyled(formatFiatPair(usd: fiat.usd, rub: fiat.rub), type: .Italic)
        builder.appendPlain(")\n")
        builder.appendPlain(chequeUrl)
        let cleanComment = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        if !cleanComment.isEmpty {
            builder.appendPlain("\n💬 \(cleanComment)")
        }

        let _ = enqueueMessages(account: context.account, peerId: targetPeerId, messages: [
            .message(
                text: builder.text,
                attributes: [TextEntitiesMessageAttribute(entities: builder.entities)],
                inlineStickers: [:],
                mediaReference: nil,
                threadId: nil,
                replyToMessageId: nil,
                replyToStoryId: nil,
                localGroupingKey: nil,
                correlationId: nil,
                bubbleUpEmojiOrStickersets: []
            )
        ]).startStandalone()

        let _ = (context.account.postbox.transaction { tx -> String in
            return tx.getPeer(targetPeerId).map { EnginePeer($0).compactDisplayTitle } ?? "Чат"
        } |> deliverOnMainQueue).startStandalone(next: { peerTitle in
            updateConfig { cfg in
                cfg.history.insert(MTWalletHistoryEntry(
                    provider: provider,
                    isRealMode: true,
                    direction: .outgoingFromMe,
                    asset: asset,
                    amount: totalAmount,
                    activations: activations,
                    usdValue: fiat.usd,
                    rubValue: fiat.rub,
                    peerIdRaw: targetPeerId.toInt64(),
                    peerTitle: peerTitle,
                    chequeCode: chequeUrl,
                    comment: cleanComment
                ), at: 0)
            }
            mtPresentNativeToast(
                context: context,
                from: sourceController,
                text: "РИЛ чек отправлен в «\(peerTitle)» и скопирован в буфер!",
                actionTitle: "В чат",
                action: {
                    openChatWithPeer(context: context, peerId: targetPeerId, prefillText: nil, from: sourceController)
                }
            )
        })
    }

    // MARK: - REAL Mode 4: Keyless Official Bot Quick Actions (@gram, @send, @xrocket)

    public static func openOfficialBotChat(
        context: AccountContext,
        provider: MTWalletProviderKind,
        from sourceController: ViewController? = nil
    ) {
        let username = provider.botUsername
        let resolveSignal = context.engine.peers.resolvePeerByName(name: username, referrer: nil)
            |> filter { res in
                if case .progress = res { return false }
                return true
            }
            |> take(1)
            |> timeout(3.0, queue: .mainQueue(), alternate: .single(.result(nil)))

        let _ = (resolveSignal |> deliverOnMainQueue).startStandalone(next: { res in
            if case let .result(maybePeer) = res, let botPeer = maybePeer {
                if let nav = (sourceController?.navigationController as? NavigationController)
                    ?? (context.sharedContext.mainWindow?.viewController as? NavigationController) {
                    context.sharedContext.navigateToChatController(NavigateToChatControllerParams(
                        navigationController: nav,
                        context: context,
                        chatLocation: .peer(botPeer),
                        keepStack: .always
                    ))
                    return
                }
                let chatVc = context.sharedContext.makeChatController(
                    context: context,
                    chatLocation: .peer(id: botPeer.id),
                    subject: nil,
                    botStart: nil,
                    mode: .standard(.default),
                    params: nil
                )
                mtPushNativeController(chatVc, context: context, from: sourceController)
            } else if let webUrl = URL(string: "https://t.me/\(username)") {
                UIApplication.shared.open(webUrl, options: [:], completionHandler: nil)
            }
        })
    }

    public static func copyInlineCommandAndOpenChat(
        context: AccountContext,
        targetPeerId: PeerId,
        provider: MTWalletProviderKind,
        amount: Double,
        asset: String,
        from sourceController: ViewController? = nil
    ) {
        let fmtAmt = formatCryptoAmount(amount, asset: asset)
        let inlineCmd: String
        switch provider {
        case .cryptoBot:
            inlineCmd = "@send \(fmtAmt) \(asset.uppercased())"
        case .xRocket:
            inlineCmd = "@xrocket \(fmtAmt) \(asset.uppercased())"
        case .gram:
            inlineCmd = "@gram \(fmtAmt) \(asset.uppercased())"
        }
        UIPasteboard.general.string = inlineCmd
        openChatWithPeer(context: context, peerId: targetPeerId, prefillText: inlineCmd + " ", from: sourceController)
        mtPresentNativeToast(
            context: context,
            from: sourceController,
            text: "Инлайн-команда «\(inlineCmd)» скопирована и вставлена в чат!"
        )
    }

    fileprivate static func openChatWithPeer(
        context: AccountContext,
        peerId: PeerId,
        prefillText: String?,
        from sourceController: ViewController?
    ) {
        let _ = (context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId))
        |> deliverOnMainQueue).startStandalone(next: { maybePeer in
            let inputState = prefillText.map { ChatTextInputState(inputText: NSAttributedString(string: $0)) }
            if let peer = maybePeer,
               let nav = (sourceController?.navigationController as? NavigationController)
                ?? (context.sharedContext.mainWindow?.viewController as? NavigationController) {
                context.sharedContext.navigateToChatController(NavigateToChatControllerParams(
                    navigationController: nav,
                    context: context,
                    chatLocation: .peer(peer),
                    subject: nil,
                    updateTextInputState: inputState,
                    activateInput: inputState != nil ? .text : nil,
                    keepStack: .always
                ))
            } else {
                let chatVc = context.sharedContext.makeChatController(
                    context: context,
                    chatLocation: .peer(id: peerId),
                    subject: nil,
                    botStart: nil,
                    mode: .standard(.default),
                    params: nil
                )
                mtPushNativeController(chatVc, context: context, from: sourceController)
            }
        })
    }

    fileprivate static func presentRecentPeerPicker(
        context: AccountContext,
        from sourceController: ViewController?,
        onSelect: @escaping (PeerId, String) -> Void
    ) {
        let _ = (context.account.postbox.transaction { tx -> [(PeerId, String)] in
            var result: [(PeerId, String)] = [(context.account.peerId, "Избранное (Saved Messages)")]
            let entries = tx.getTopChatListEntries(groupId: .root, count: 16)
            for entry in entries where entry.peerId != context.account.peerId {
                if let p = tx.getPeer(entry.peerId) {
                    result.append((entry.peerId, EnginePeer(p).compactDisplayTitle))
                }
            }
            return result
        } |> deliverOnMainQueue).startStandalone(next: { peers in
            let buttons: [(String, Bool, () -> Void)] = peers.map { pid, title in
                (title, false, {
                    onSelect(pid, title)
                })
            }
            mtPresentNativeActionSheet(
                context: context,
                from: sourceController,
                title: "Выберите получателя / чат для чека",
                buttons: buttons
            )
        })
    }

    // MARK: - Public Screen Presentation Entry Points

    public static func presentMultiWalletsHub(
        context: AccountContext,
        peerId: PeerId?,
        from sourceController: ViewController? = nil
    ) {
        let vc = mtMakeMultiWalletsHubController(context: context, initialPeerId: peerId)
        mtPushNativeController(vc, context: context, from: sourceController)
    }

    public static func presentProviderWallet(
        context: AccountContext,
        provider: MTWalletProviderKind,
        peerId: PeerId?,
        from sourceController: ViewController? = nil
    ) {
        let vc = mtMakeProviderWalletController(context: context, provider: provider, initialPeerId: peerId)
        mtPushNativeController(vc, context: context, from: sourceController)
    }
}

// MARK: - Native ItemListController 1: Unified Multi-Wallet Hub (Gram • CryptoBot • xRocket)

private func mtMakeMultiWalletsHubController(context: AccountContext, initialPeerId: PeerId?) -> ItemListController {
    let revision = ValuePromise<Int>(0, ignoreRepeated: false)
    let revAtomic = Atomic<Int>(value: 0)
    let bump: () -> Void = { revision.set(revAtomic.modify { $0 + 1 }) }
    weak var weakController: ItemListController?

    let selectedPeerBox = Atomic<PeerId>(value: initialPeerId ?? context.account.peerId)
    let peerTitleBox = Atomic<String>(value: "Загрузка…")
    let bioAddrBox = Atomic<String?>(value: nil)

    let reloadPeerInfo: (PeerId) -> Void = { pid in
        MTMediaTokWave28Wallets.inspectPeerBioTonAddress(context: context, peerId: pid) { bioAddr, title in
            _ = peerTitleBox.swap(pid == context.account.peerId ? "Избранное (Мой профиль)" : (title ?? "ID \(pid.id._internalGetInt64Value())"))
            _ = bioAddrBox.swap(bioAddr)
            bump()
        }
    }
    reloadPeerInfo(selectedPeerBox.with { $0 })
    MTMediaTokWave28Wallets.refreshSpotRatesIfNeeded(force: false) { _ in bump() }

    let modelSignal: Signal<MTNativeScreenModel, NoError> = revision.get()
    |> map { _ -> MTNativeScreenModel in
        let cfg = MTMediaTokWave28Wallets.loadConfig()
        let rates = MTMediaTokWave28Wallets.currentRates()
        let activePeerId = selectedPeerBox.with { $0 }
        let activePeerTitle = peerTitleBox.with { $0 }
        let detectedBioAddr = bioAddrBox.with { $0 }

        var screen = MTNativeScreenModel(title: "Мульти-кошельки MediaTok")
        screen.rightButton = ("Курсы", true, {
            MTMediaTokWave28Wallets.refreshSpotRatesIfNeeded(force: true) { updated in
                bump()
                mtPresentNativeToast(
                    context: context,
                    from: weakController,
                    text: String(format: "TON $%.2f • GRAM $%.4f • USDT %.1f ₽", updated.tonUsd, updated.gramUsd, updated.usdtRub)
                )
            }
        })

        // 1. Unified Portfolio Summary
        let gramVis = rates.sumPortfolio(cfg.gramBalances)
        let cbotVis = rates.sumPortfolio(cfg.cryptoBotBalances)
        let xrockVis = rates.sumPortfolio(cfg.xRocketBalances)
        let totalVisUsd = gramVis.usd + cbotVis.usd + xrockVis.usd
        let totalVisRub = gramVis.rub + cbotVis.rub + xrockVis.rub

        var realTotalUsd = 0.0
        var realTotalRub = 0.0
        if let onChain = cfg.lastOnChainSnapshot {
            let t = rates.convert(amount: onChain.tonBalance, asset: "TON")
            let g = rates.convert(amount: onChain.gramBalance, asset: "GRAM")
            let u = rates.convert(amount: onChain.usdtBalance, asset: "USDT")
            realTotalUsd += t.usd + g.usd + u.usd
            realTotalRub += t.rub + g.rub + u.rub
        }
        let cbReal = rates.sumPortfolio(cfg.realCryptoBotBalances)
        let xrReal = rates.sumPortfolio(cfg.realXRocketBalances)
        realTotalUsd += cbReal.usd + xrReal.usd
        realTotalRub += cbReal.rub + xrReal.rub

        let summaryLines = [
            "Суммарный Визуал-портфель: \(MTMediaTokWave28Wallets.formatFiatPair(usd: totalVisUsd, rub: totalVisRub))",
            realTotalUsd > 0.001
                ? "Суммарный Рил-портфель: \(MTMediaTokWave28Wallets.formatFiatPair(usd: realTotalUsd, rub: realTotalRub))"
                : "Рил-портфель: подключите TON-адрес или API-ключи ниже",
            String(format: "Курсы CoinGecko: TON $%.2f (%.0f ₽) • GRAM $%.4f • BTC $%.0f", rates.tonUsd, rates.tonRub, rates.gramUsd, rates.btcUsd)
        ].joined(separator: "\n")

        var portfolioRows: [MTNativeRow] = [
            MTNativeRow(id: "hub.sum.h", kind: .header("Сводный портфель Gram • CryptoBot • xRocket")),
            MTNativeRow(id: "hub.sum.info", kind: .info(summaryLines)),
            MTNativeRow(id: "hub.sum.peer", kind: .disclosure(title: "Целевой чат / профиль", label: activePeerTitle, icon: .system("person.crop.circle"), enabled: true)),
            MTNativeRow(id: "hub.sum.showall", kind: .toggle(title: "Строка портфеля во всех профилях", value: cfg.showPortfolioRowInAllProfiles, enabled: true))
        ]
        if let detectedBioAddr {
            portfolioRows.append(MTNativeRow(
                id: "hub.sum.bioton",
                kind: .disclosure(
                    title: "В БИО найден TON/Gram кошелёк",
                    label: "\(detectedBioAddr.prefix(6))…\(detectedBioAddr.suffix(4))",
                    icon: .system("qrcode.viewfinder"),
                    enabled: true
                )
            ))
            screen.tap["hub.sum.bioton"] = {
                UIPasteboard.general.string = detectedBioAddr
                _ = MTMediaTokWave28Wallets.openRealTonOrGramTransfer(recipientAddress: detectedBioAddr, asset: "TON", amount: 0, comment: "")
                mtPresentNativeToast(context: context, from: weakController, text: "Адрес из БИО скопирован и открыт в TON-кошельке")
            }
        }
        screen.sections.append(portfolioRows)

        screen.tap["hub.sum.peer"] = {
            MTMediaTokWave28Wallets.presentRecentPeerPicker(context: context, from: weakController) { pid, _ in
                _ = selectedPeerBox.swap(pid)
                reloadPeerInfo(pid)
            }
        }
        screen.toggle["hub.sum.showall"] = { isOn in
            MTMediaTokWave28Wallets.updateConfig { $0.showPortfolioRowInAllProfiles = isOn }
            bump()
        }

        // 2. Three Providers Direct Cards
        screen.sections.append([
            MTNativeRow(id: "hub.p.h", kind: .header("Выберите кошелёк (Визуал + Рил)")),
            MTNativeRow(
                id: "hub.p.gram",
                kind: .disclosure(
                    title: "Кошелёк Gram (@gram)",
                    label: MTMediaTokWave28Wallets.formatFiatPair(usd: gramVis.usd, rub: gramVis.rub),
                    icon: MTNativeIcon(MTWalletProviderKind.gram.brandBadgeIcon(size: 29.0)),
                    enabled: true
                )
            ),
            MTNativeRow(
                id: "hub.p.cbot",
                kind: .disclosure(
                    title: "CryptoBot (@send)",
                    label: MTMediaTokWave28Wallets.formatFiatPair(usd: cbotVis.usd, rub: cbotVis.rub),
                    icon: MTNativeIcon(MTWalletProviderKind.cryptoBot.brandBadgeIcon(size: 29.0)),
                    enabled: true
                )
            ),
            MTNativeRow(
                id: "hub.p.xrock",
                kind: .disclosure(
                    title: "xRocket (@xrocket)",
                    label: MTMediaTokWave28Wallets.formatFiatPair(usd: xrockVis.usd, rub: xrockVis.rub),
                    icon: MTNativeIcon(MTWalletProviderKind.xRocket.brandBadgeIcon(size: 29.0)),
                    enabled: true
                )
            )
        ])

        screen.tap["hub.p.gram"] = {
            MTMediaTokWave28Wallets.presentProviderWallet(context: context, provider: .gram, peerId: activePeerId, from: weakController)
        }
        screen.tap["hub.p.cbot"] = {
            MTMediaTokWave28Wallets.presentProviderWallet(context: context, provider: .cryptoBot, peerId: activePeerId, from: weakController)
        }
        screen.tap["hub.p.xrock"] = {
            MTMediaTokWave28Wallets.presentProviderWallet(context: context, provider: .xRocket, peerId: activePeerId, from: weakController)
        }

        // 3. On-Chain Quick Binder (TonAPI v2)
        var onChainRows: [MTNativeRow] = [
            MTNativeRow(id: "hub.oc.h", kind: .header("Рил On-Chain кошелёк TON + GRAM + USDT (TonAPI v2)")),
            MTNativeRow(
                id: "hub.oc.addr",
                kind: .disclosure(
                    title: cfg.realBoundTonAddress.isEmpty ? "Привязать реальный адрес UQ... / EQ..." : "Адрес: \(cfg.realBoundTonAddress.prefix(8))…\(cfg.realBoundTonAddress.suffix(6))",
                    label: cfg.realBoundTonAddress.isEmpty ? "Ввести" : "Изменить",
                    icon: .system("link.circle.fill"),
                    enabled: true
                )
            )
        ]
        if let snap = cfg.lastOnChainSnapshot {
            let tVal = rates.convert(amount: snap.tonBalance, asset: "TON")
            let gVal = rates.convert(amount: snap.gramBalance, asset: "GRAM")
            let uVal = rates.convert(amount: snap.usdtBalance, asset: "USDT")
            let totUsd = tVal.usd + gVal.usd + uVal.usd
            let totRub = tVal.rub + gVal.rub + uVal.rub
            var details = "TON: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.tonBalance, asset: "TON")) • GRAM: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.gramBalance, asset: "GRAM")) • USDT: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.usdtBalance, asset: "USDT"))\nОценка On-Chain: \(MTMediaTokWave28Wallets.formatFiatPair(usd: totUsd, rub: totRub))"
            if !snap.extraJettons.isEmpty {
                let extraStr = snap.extraJettons.sorted(by: { $0.key < $1.key }).map { "\($0.key): \(MTMediaTokWave28Wallets.formatCryptoAmount($0.value, asset: $0.key))" }.joined(separator: " • ")
                details += "\nДругие жетоны: \(extraStr)"
            }
            onChainRows.append(MTNativeRow(id: "hub.oc.snap", kind: .info(details)))
        }
        onChainRows.append(MTNativeRow(
            id: "hub.oc.refresh",
            kind: .action(title: "Обновить Рил On-Chain баланс (TonAPI v2)", destructive: false, enabled: !cfg.realBoundTonAddress.isEmpty)
        ))
        screen.sections.append(onChainRows)

        screen.tap["hub.oc.addr"] = {
            mtPresentNativePrompt(
                context: context,
                from: weakController,
                title: "Привязка TON / Gram кошелька",
                subtitle: "Введите ваш реальный адрес UQ... или EQ... (только чтение публичного баланса через TonAPI v2 без ключей):",
                value: cfg.realBoundTonAddress,
                placeholder: "UQ...",
                characterLimit: 96,
                apply: { entered in
                    let trimmed = entered.trimmingCharacters(in: .whitespacesAndNewlines)
                    MTMediaTokWave28Wallets.updateConfig { $0.realBoundTonAddress = trimmed }
                    bump()
                    guard !trimmed.isEmpty else { return }
                    MTMediaTokWave28Wallets.fetchRealOnChainBalances(address: trimmed) { res in
                        bump()
                        switch res {
                        case let .success(snap):
                            mtPresentNativeToast(context: context, from: weakController, text: "On-Chain обновлён: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.tonBalance, asset: "TON")) TON • \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.gramBalance, asset: "GRAM")) GRAM")
                        case let .failure(err):
                            mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка TonAPI v2", text: err.localizedDescription)
                        }
                    }
                }
            )
        }
        screen.tap["hub.oc.refresh"] = {
            MTMediaTokWave28Wallets.fetchRealOnChainBalances(address: cfg.realBoundTonAddress) { res in
                bump()
                switch res {
                case let .success(snap):
                    mtPresentNativeToast(context: context, from: weakController, text: "Баланс обновлён: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.tonBalance, asset: "TON")) TON, \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.gramBalance, asset: "GRAM")) GRAM")
                case let .failure(err):
                    mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка TonAPI v2", text: err.localizedDescription)
                }
            }
        }

        // 4. Recent Operations History across all 3 providers
        var histRows: [MTNativeRow] = [
            MTNativeRow(id: "hub.hist.h", kind: .header("История операций (\(cfg.history.count))"))
        ]
        if cfg.history.isEmpty {
            histRows.append(MTNativeRow(id: "hub.hist.empty", kind: .info("Операций пока нет. Отправьте визуал-чек или рил-чек из любого кошелька выше либо командой .gram / .send / .xrocket в чате.")))
        } else {
            let df = DateFormatter()
            df.dateFormat = "dd.MM HH:mm"
            for entry in cfg.history.prefix(12) {
                let rowId = "hub.hist.\(entry.id)"
                let modeTag = entry.isRealMode ? "РИЛ" : "ВИЗУАЛ"
                let sign = entry.direction == .incomingFromPeer ? "+" : "-"
                let dateStr = df.string(from: Date(timeIntervalSince1970: TimeInterval(entry.timestamp)))
                let title = "\(entry.provider.emoji) \(sign)\(MTMediaTokWave28Wallets.formatCryptoAmount(entry.amount, asset: entry.asset)) \(entry.asset) • \(entry.peerTitle)"
                let label = "\(modeTag) • \(dateStr)"
                histRows.append(MTNativeRow(id: rowId, kind: .disclosure(title: title, label: label, icon: nil, enabled: true)))
                screen.tap[rowId] = {
                    UIPasteboard.general.string = entry.chequeCode
                    mtPresentNativeToast(context: context, from: weakController, text: "Код/ссылка чека скопирована: \(entry.chequeCode)")
                }
            }
            histRows.append(MTNativeRow(id: "hub.hist.clear", kind: .action(title: "Очистить историю операций", destructive: true, enabled: true)))
            screen.tap["hub.hist.clear"] = {
                MTMediaTokWave28Wallets.updateConfig { $0.history.removeAll() }
                bump()
                mtPresentNativeToast(context: context, from: weakController, text: "История операций очищена")
            }
        }
        screen.sections.append(histRows)

        return screen
    }

    let controller = mtMakeNativeListController(context: context, model: modelSignal)
    weakController = controller
    return controller
}

// MARK: - Native ItemListController 2: Dedicated Provider Wallet Screen (Gram / CryptoBot / xRocket)

private func mtMakeProviderWalletController(
    context: AccountContext,
    provider: MTWalletProviderKind,
    initialPeerId: PeerId?
) -> ItemListController {
    let revision = ValuePromise<Int>(0, ignoreRepeated: false)
    let revAtomic = Atomic<Int>(value: 0)
    let bump: () -> Void = { revision.set(revAtomic.modify { $0 + 1 }) }
    weak var weakController: ItemListController?

    let targetPeerBox = Atomic<PeerId>(value: initialPeerId ?? context.account.peerId)
    let targetTitleBox = Atomic<String>(value: "Загрузка…")
    let bioTonAddrBox = Atomic<String?>(value: nil)

    let refreshTargetPeer: (PeerId) -> Void = { pid in
        MTMediaTokWave28Wallets.inspectPeerBioTonAddress(context: context, peerId: pid) { addr, title in
            let resolvedTitle = (pid == context.account.peerId)
                ? "Избранное (Мой профиль)"
                : (title ?? "ID \(pid.id._internalGetInt64Value())")
            _ = targetTitleBox.swap(resolvedTitle)
            _ = bioTonAddrBox.swap(addr)
            bump()
        }
    }
    refreshTargetPeer(targetPeerBox.with { $0 })
    MTMediaTokWave28Wallets.refreshSpotRatesIfNeeded(force: false) { _ in bump() }

    let modelSignal: Signal<MTNativeScreenModel, NoError> = revision.get()
    |> map { _ -> MTNativeScreenModel in
        let cfg = MTMediaTokWave28Wallets.loadConfig()
        let rates = MTMediaTokWave28Wallets.currentRates()
        let targetPeerId = targetPeerBox.with { $0 }
        let targetPeerTitle = targetTitleBox.with { $0 }
        let detectedBioAddr = bioTonAddrBox.with { $0 }

        var screen = MTNativeScreenModel(title: provider.screenTitle)
        screen.rightButton = ("Хаб", true, {
            MTMediaTokWave28Wallets.presentMultiWalletsHub(context: context, peerId: targetPeerId, from: weakController)
        })

        // ====================================================================
        // SECTION 1: VISUAL PORTFOLIO & EDITABLE BALANCES + PROVIDER EXTRAS
        // ====================================================================
        let visMap = cfg.visualBalances(for: provider)
        let visTotals = rates.sumPortfolio(visMap)
        var visRows: [MTNativeRow] = [
            MTNativeRow(id: "pv.vis.h", kind: .header("Режим «Визуал» — Балансы \(provider.shortBrand)")),
            MTNativeRow(
                id: "pv.vis.tot",
                kind: .info("Суммарный баланс \(provider.shortBrand): \(MTMediaTokWave28Wallets.formatFiatPair(usd: visTotals.usd, rub: visTotals.rub))")
            )
        ]

        // Provider-specific Visual Header Row (Gram UQ address / CryptoBot P2P 99.8% / xRocket Multi-cheques)
        switch provider {
        case .gram:
            let addrShort = cfg.gramVisualAddress.count > 16
                ? "\(cfg.gramVisualAddress.prefix(8))…\(cfg.gramVisualAddress.suffix(6))"
                : cfg.gramVisualAddress
            visRows.append(MTNativeRow(
                id: "pv.vis.gram_addr",
                kind: .disclosure(title: "Визуал-адрес Gram", label: addrShort, icon: .system("wallet.pass.fill"), enabled: true)
            ))
            screen.tap["pv.vis.gram_addr"] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Кастомный адрес Gram (UQ...)",
                    subtitle: "Отображается в карточке визуал-кошелька Gram (скопирован в буфер при сохранении):",
                    value: cfg.gramVisualAddress,
                    placeholder: "UQ...",
                    characterLimit: 96,
                    apply: { raw in
                        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        MTMediaTokWave28Wallets.updateConfig { $0.gramVisualAddress = clean }
                        UIPasteboard.general.string = clean
                        bump()
                        mtPresentNativeToast(context: context, from: weakController, text: "Адрес Gram обновлён и скопирован")
                    }
                )
            }
        case .cryptoBot:
            visRows.append(MTNativeRow(
                id: "pv.vis.cbot_p2p",
                kind: .disclosure(
                    title: "Статистика P2P Маркета @send",
                    label: "\(cfg.cryptoBotP2PDeals) сделок • \(String(format: "%.1f%%", cfg.cryptoBotP2PRating))",
                    icon: .system("checkmark.seal.fill"),
                    enabled: true
                )
            ))
            screen.tap["pv.vis.cbot_p2p"] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Статистика P2P (@send)",
                    subtitle: "Формат: число сделок | процент рейтинга (например: 420 | 99.8):",
                    value: "\(cfg.cryptoBotP2PDeals) | \(String(format: "%.1f", cfg.cryptoBotP2PRating))",
                    placeholder: "348 | 99.8",
                    apply: { raw in
                        let parts = raw.split(separator: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        let deals = Int(parts.first ?? "") ?? cfg.cryptoBotP2PDeals
                        let rating = parts.count >= 2
                            ? (Double(parts[1].replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "%", with: "")) ?? cfg.cryptoBotP2PRating)
                            : cfg.cryptoBotP2PRating
                        MTMediaTokWave28Wallets.updateConfig { st in
                            st.cryptoBotP2PDeals = max(0, deals)
                            st.cryptoBotP2PRating = max(0.0, min(100.0, rating))
                        }
                        bump()
                    }
                )
            }
        case .xRocket:
            visRows.append(MTNativeRow(
                id: "pv.vis.xr_stats",
                kind: .disclosure(
                    title: "Статистика мульти-чеков @xrocket",
                    label: "\(cfg.xRocketMultiChequesCount) чеков • \(cfg.xRocketMultiChequesActivations) акт.",
                    icon: .system("sparkles"),
                    enabled: true
                )
            ))
            screen.tap["pv.vis.xr_stats"] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Статистика мульти-чеков (@xrocket)",
                    subtitle: "Формат: число мульти-чеков | всего активаций (например: 85 | 2500):",
                    value: "\(cfg.xRocketMultiChequesCount) | \(cfg.xRocketMultiChequesActivations)",
                    placeholder: "64 | 1280",
                    apply: { raw in
                        let parts = raw.split(separator: "|").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        let cnt = Int(parts.first ?? "") ?? cfg.xRocketMultiChequesCount
                        let acts = parts.count >= 2 ? (Int(parts[1]) ?? cfg.xRocketMultiChequesActivations) : cfg.xRocketMultiChequesActivations
                        MTMediaTokWave28Wallets.updateConfig { st in
                            st.xRocketMultiChequesCount = max(0, cnt)
                            st.xRocketMultiChequesActivations = max(0, acts)
                        }
                        bump()
                    }
                )
            }
        }

        // Editable coin rows (tap any asset -> exact PromptController input)
        for asset in provider.supportedAssets {
            let qty = visMap[asset] ?? 0.0
            let fiat = rates.convert(amount: qty, asset: asset)
            let rowId = "pv.vis.coin.\(asset)"
            let title = "\(MTMediaTokWave28Wallets.formatCryptoAmount(qty, asset: asset)) \(asset)"
            let label = MTMediaTokWave28Wallets.formatFiatPair(usd: fiat.usd, rub: fiat.rub)
            visRows.append(MTNativeRow(id: rowId, kind: .disclosure(title: title, label: label, icon: nil, enabled: true)))
            screen.tap[rowId] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Баланс \(asset) (\(provider.shortBrand))",
                    subtitle: "Введите точную сумму (поддерживаются дробные числа, 10k, 1m):",
                    value: MTMediaTokWave28Wallets.formatCryptoAmount(qty, asset: asset).replacingOccurrences(of: " ", with: ""),
                    placeholder: "10000",
                    apply: { entered in
                        guard let parsed = MTMediaTokWave28Wallets.parseFlexibleAmount(entered) else {
                            mtPresentNativeToast(context: context, from: weakController, text: "Введите корректное число")
                            return
                        }
                        MTMediaTokWave28Wallets.updateConfig { $0.setVisualBalance(parsed, asset: asset, provider: provider) }
                        bump()
                    }
                )
            }
        }

        // Quick Presets Action Row (especially required for Gram: 10 000 / 250 000 / 1 000 000 GRAM + presets for CryptoBot & xRocket)
        visRows.append(MTNativeRow(
            id: "pv.vis.presets",
            kind: .action(
                title: provider == .gram
                    ? "Быстрые пресеты Gram (10 000 / 250 000 / 1 000 000 GRAM)"
                    : "Быстрые пресеты визуал-портфеля \(provider.shortBrand)",
                destructive: false,
                enabled: true
            )
        ))
        screen.tap["pv.vis.presets"] = {
            var presetButtons: [(String, Bool, () -> Void)] = []
            switch provider {
            case .gram:
                for presetVal in [10_000.0, 250_000.0, 1_000_000.0, 5_000_000.0] {
                    let fmt = MTMediaTokWave28Wallets.formatCryptoAmount(presetVal, asset: "GRAM")
                    let f = rates.convert(amount: presetVal, asset: "GRAM")
                    presetButtons.append(("💎 \(fmt) GRAM (\(MTMediaTokWave28Wallets.formatFiatPair(usd: f.usd, rub: f.rub)))", false, {
                        MTMediaTokWave28Wallets.updateConfig { $0.setVisualBalance(presetVal, asset: "GRAM", provider: .gram) }
                        bump()
                        mtPresentNativeToast(context: context, from: weakController, text: "Установлено \(fmt) GRAM")
                    }))
                }
            case .cryptoBot:
                presetButtons.append(("🦋 $1 000 портфель (1 000 USDT)", false, {
                    MTMediaTokWave28Wallets.updateConfig { $0.setVisualBalance(1_000.0, asset: "USDT", provider: .cryptoBot) }
                    bump()
                }))
                presetButtons.append(("🦋 $10 000 портфель (10 000 USDT + 250 TON)", false, {
                    MTMediaTokWave28Wallets.updateConfig { st in
                        st.setVisualBalance(10_000.0, asset: "USDT", provider: .cryptoBot)
                        st.setVisualBalance(250.0, asset: "TON", provider: .cryptoBot)
                    }
                    bump()
                }))
                presetButtons.append(("🦋 Whale портфель (50 000 USDT + 0.5 BTC + 1M GRAM)", false, {
                    MTMediaTokWave28Wallets.updateConfig { st in
                        st.setVisualBalance(50_000.0, asset: "USDT", provider: .cryptoBot)
                        st.setVisualBalance(0.5, asset: "BTC", provider: .cryptoBot)
                        st.setVisualBalance(1_000_000.0, asset: "GRAM", provider: .cryptoBot)
                    }
                    bump()
                }))
            case .xRocket:
                presetButtons.append(("🚀 100 TON + 25 000 XROCK", false, {
                    MTMediaTokWave28Wallets.updateConfig { st in
                        st.setVisualBalance(100.0, asset: "TON", provider: .xRocket)
                        st.setVisualBalance(25_000.0, asset: "XROCK", provider: .xRocket)
                    }
                    bump()
                }))
                presetButtons.append(("🚀 1 500 TON + 5 000 USDT + 500 000 GRAM", false, {
                    MTMediaTokWave28Wallets.updateConfig { st in
                        st.setVisualBalance(1_500.0, asset: "TON", provider: .xRocket)
                        st.setVisualBalance(5_000.0, asset: "USDT", provider: .xRocket)
                        st.setVisualBalance(500_000.0, asset: "GRAM", provider: .xRocket)
                    }
                    bump()
                }))
            }
            presetButtons.append(("Обнулить визуал-балансы \(provider.shortBrand)", true, {
                MTMediaTokWave28Wallets.updateConfig { st in
                    for a in provider.supportedAssets {
                        st.setVisualBalance(0.0, asset: a, provider: provider)
                    }
                }
                bump()
            }))
            mtPresentNativeActionSheet(context: context, from: weakController, title: "Пресеты баланса \(provider.shortBrand)", buttons: presetButtons)
        }
        screen.sections.append(visRows)

        // ====================================================================
        // SECTION 2: 1:1 NATIVE VISUAL CHEQUE COMPOSER (Postbox StoreMessage)
        // ====================================================================
        let draftAsset = cfg.selectedChequeAsset(for: provider)
        let draftAmount = cfg.selectedChequeAmount(for: provider)
        let draftActs = max(1, cfg.chequeActivations)
        let draftTotal = draftAmount * Double(draftActs)
        let draftFiat = rates.convert(amount: draftTotal, asset: draftAsset)

        let actsLabel = draftActs == 1 ? "1/1 (персональный)" : "Мульти-чек 1/\(draftActs)"
        let noteSummary: String
        if !cfg.chequeComment.isEmpty && !cfg.chequePassword.isEmpty {
            noteSummary = "Коммент + Пароль 🔒"
        } else if !cfg.chequeComment.isEmpty {
            noteSummary = String(cfg.chequeComment.prefix(18))
        } else if !cfg.chequePassword.isEmpty {
            noteSummary = "Пароль 🔒"
        } else {
            noteSummary = "Без комментария"
        }

        let sendSectionHeader = (targetPeerId != context.account.peerId)
            ? "Быстрая отправка \(provider.shortBrand) → \(targetPeerTitle)"
            : "1:1 Визуал-чек в чат (плашка via @\(provider.botUsername))"
        let sendSectionRows: [MTNativeRow] = [
            MTNativeRow(id: "pv.chk.h", kind: .header(sendSectionHeader)),
            MTNativeRow(id: "pv.chk.peer", kind: .disclosure(title: "Чат / собеседник", label: targetPeerTitle, icon: .system("bubble.left.and.bubble.right.fill"), enabled: true)),
            MTNativeRow(id: "pv.chk.dir", kind: .disclosure(title: "Направление чека", label: cfg.chequeDirection.shortBadge, icon: .system("arrow.left.arrow.right.circle.fill"), enabled: true)),
            MTNativeRow(id: "pv.chk.asset", kind: .disclosure(title: "Валюта чека", label: draftAsset, icon: .system("bitcoinsign.circle.fill"), enabled: true)),
            MTNativeRow(
                id: "pv.chk.amt",
                kind: .disclosure(
                    title: "Сумма на 1 активацию",
                    label: "\(MTMediaTokWave28Wallets.formatCryptoAmount(draftAmount, asset: draftAsset)) \(draftAsset) (\(MTMediaTokWave28Wallets.formatFiatPair(usd: draftFiat.usd, rub: draftFiat.rub)))",
                    icon: .system("plus.forwardslash.minus"),
                    enabled: true
                )
            ),
            MTNativeRow(id: "pv.chk.acts", kind: .disclosure(title: "Число активаций", label: actsLabel, icon: .system("person.2.fill"), enabled: true)),
            MTNativeRow(id: "pv.chk.note", kind: .disclosure(title: "Комментарий и пароль чека", label: noteSummary, icon: .system("lock.doc.fill"), enabled: true)),
            MTNativeRow(
                id: "pv.chk.send",
                kind: .action(
                    title: "\(provider.emoji) Отправить Визуал-чек \(MTMediaTokWave28Wallets.formatCryptoAmount(draftTotal, asset: draftAsset)) \(draftAsset) (via @\(provider.botUsername))",
                    destructive: false,
                    enabled: true
                )
            )
        ]
        if targetPeerId != context.account.peerId {
            screen.sections.insert(sendSectionRows, at: 0)
        } else {
            screen.sections.append(sendSectionRows)
        }

        screen.tap["pv.chk.peer"] = {
            MTMediaTokWave28Wallets.presentRecentPeerPicker(context: context, from: weakController) { pid, _ in
                _ = targetPeerBox.swap(pid)
                refreshTargetPeer(pid)
            }
        }
        screen.tap["pv.chk.dir"] = {
            let btns: [(String, Bool, () -> Void)] = MTWalletChequeDirection.allCases.map { dir in
                let check = (cfg.chequeDirection == dir) ? "✓ " : ""
                return ("\(check)\(dir.displayTitle)", false, {
                    MTMediaTokWave28Wallets.updateConfig { $0.chequeDirection = dir }
                    bump()
                })
            }
            mtPresentNativeActionSheet(context: context, from: weakController, title: "Кто отправляет визуал-чек в чате?", buttons: btns)
        }
        screen.tap["pv.chk.asset"] = {
            let allChoices = provider.supportedAssets + ["GRAM", "USDT", "TON", "BTC", "ETH", "NOT", "XROCK", "TRX"].filter { !provider.supportedAssets.contains($0) }
            let btns: [(String, Bool, () -> Void)] = allChoices.map { sym in
                let p = rates.unitPrice(for: sym)
                let mark = (sym == draftAsset) ? "✓ " : ""
                return ("\(mark)\(sym) (~$\(MTMediaTokWave28Wallets.formatCryptoAmount(p.usd, asset: sym)))", false, {
                    MTMediaTokWave28Wallets.updateConfig { $0.chequeAssetByProvider[provider.rawValue] = sym }
                    bump()
                })
            }
            mtPresentNativeActionSheet(context: context, from: weakController, title: "Выберите монету чека", buttons: btns)
        }
        screen.tap["pv.chk.amt"] = {
            mtPresentNativePrompt(
                context: context,
                from: weakController,
                title: "Сумма чека в \(draftAsset)",
                subtitle: "Введите сумму одной активации чека:",
                value: MTMediaTokWave28Wallets.formatCryptoAmount(draftAmount, asset: draftAsset).replacingOccurrences(of: " ", with: ""),
                placeholder: "100",
                apply: { raw in
                    guard let val = MTMediaTokWave28Wallets.parseFlexibleAmount(raw), val > 0 else {
                        mtPresentNativeToast(context: context, from: weakController, text: "Сумма должна быть больше 0")
                        return
                    }
                    MTMediaTokWave28Wallets.updateConfig { $0.chequeAmountByProvider[provider.rawValue] = val }
                    bump()
                }
            )
        }
        screen.tap["pv.chk.acts"] = {
            var btns: [(String, Bool, () -> Void)] = [1, 5, 10, 25, 100].map { cnt in
                let lbl = cnt == 1 ? "1/1 (персональный чек)" : "Мульти-чек на \(cnt) активаций"
                return (lbl, false, {
                    MTMediaTokWave28Wallets.updateConfig { $0.chequeActivations = cnt }
                    bump()
                })
            }
            btns.append(("Ввести своё число активаций…", false, {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Число активаций мульти-чека",
                    subtitle: "От 1 до 10 000 активаций:",
                    value: "\(draftActs)",
                    placeholder: "50",
                    apply: { raw in
                        if let n = Int(raw.trimmingCharacters(in: .whitespacesAndNewlines)), n >= 1 {
                            MTMediaTokWave28Wallets.updateConfig { $0.chequeActivations = min(10_000, n) }
                            bump()
                        }
                    }
                )
            }))
            mtPresentNativeActionSheet(context: context, from: weakController, title: "Активации чека", buttons: btns)
        }
        screen.tap["pv.chk.note"] = {
            mtPresentNativePrompt(
                context: context,
                from: weakController,
                title: "Комментарий и пароль чека",
                subtitle: "Формат: комментарий | пароль (пароль необязателен, например: За дизайн! | secret777):",
                value: cfg.chequePassword.isEmpty ? cfg.chequeComment : "\(cfg.chequeComment) | \(cfg.chequePassword)",
                placeholder: "Подарок от души!",
                apply: { raw in
                    let parts = raw.split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false).map {
                        $0.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                    MTMediaTokWave28Wallets.updateConfig { st in
                        st.chequeComment = parts.first ?? ""
                        st.chequePassword = parts.count >= 2 ? parts[1] : ""
                    }
                    bump()
                }
            )
        }
        screen.tap["pv.chk.send"] = {
            MTMediaTokWave28Wallets.sendVisualChequeToPeer(
                context: context,
                targetPeerId: targetPeerId,
                provider: provider,
                direction: cfg.chequeDirection,
                asset: draftAsset,
                amount: draftAmount,
                activations: draftActs,
                comment: cfg.chequeComment,
                password: cfg.chequePassword,
                from: weakController,
                completion: { _ in
                    bump()
                }
            )
        }

        // ====================================================================
        // SECTION 3: REAL ON-CHAIN TON + GRAM + USDT & BIO TRANSFER
        // ====================================================================
        let effectiveRecipientAddr = detectedBioAddr ?? (cfg.manualRecipientTonAddress.isEmpty ? nil : cfg.manualRecipientTonAddress)
        var realChainRows: [MTNativeRow] = [
            MTNativeRow(id: "pv.rc.h", kind: .header("Режим «РИЛ» — On-Chain TON + GRAM + Перевод по адресу")),
            MTNativeRow(
                id: "pv.rc.myaddr",
                kind: .disclosure(
                    title: cfg.realBoundTonAddress.isEmpty ? "Привязать свой TON/Gram адрес" : "Мой On-Chain: \(cfg.realBoundTonAddress.prefix(7))…\(cfg.realBoundTonAddress.suffix(5))",
                    label: "TonAPI v2",
                    icon: .system("globe"),
                    enabled: true
                )
            )
        ]
        if let snap = cfg.lastOnChainSnapshot {
            let tVal = rates.convert(amount: snap.tonBalance, asset: "TON")
            let gVal = rates.convert(amount: snap.gramBalance, asset: "GRAM")
            let uVal = rates.convert(amount: snap.usdtBalance, asset: "USDT")
            let sumFiat = MTMediaTokWave28Wallets.formatFiatPair(usd: tVal.usd + gVal.usd + uVal.usd, rub: tVal.rub + gVal.rub + uVal.rub)
            realChainRows.append(MTNativeRow(
                id: "pv.rc.snap",
                kind: .info("Реальный On-Chain баланс:\n• TON: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.tonBalance, asset: "TON"))\n• GRAM: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.gramBalance, asset: "GRAM"))\n• USDT: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.usdtBalance, asset: "USDT"))\nИтого: \(sumFiat)")
            ))
        }
        realChainRows.append(MTNativeRow(
            id: "pv.rc.fetch",
            kind: .action(title: "Обновить Рил On-Chain баланс (TonAPI v2)", destructive: false, enabled: !cfg.realBoundTonAddress.isEmpty)
        ))

        let recipientLabel: String
        if let bio = detectedBioAddr {
            recipientLabel = "Из БИО: \(bio.prefix(6))…\(bio.suffix(4))"
        } else if !cfg.manualRecipientTonAddress.isEmpty {
            recipientLabel = "\(cfg.manualRecipientTonAddress.prefix(6))…\(cfg.manualRecipientTonAddress.suffix(4))"
        } else {
            recipientLabel = "Ввести UQ.../EQ..."
        }
        realChainRows.append(MTNativeRow(
            id: "pv.rc.toaddr",
            kind: .disclosure(title: "Адрес получателя для Рил-перевода", label: recipientLabel, icon: .system("qrcode"), enabled: true)
        ))
        realChainRows.append(MTNativeRow(
            id: "pv.rc.send_ton",
            kind: .action(title: "Рил перевод TON / GRAM по адресу (ton://transfer)", destructive: false, enabled: true)
        ))
        screen.sections.append(realChainRows)

        screen.tap["pv.rc.myaddr"] = {
            mtPresentNativePrompt(
                context: context,
                from: weakController,
                title: "Ваш реальный TON / Gram адрес",
                subtitle: "Введите публичный адрес UQ... или EQ... для живого запроса баланса TON, GRAM и USDT через TonAPI v2:",
                value: cfg.realBoundTonAddress,
                placeholder: "UQ...",
                characterLimit: 96,
                apply: { raw in
                    let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                    MTMediaTokWave28Wallets.updateConfig { $0.realBoundTonAddress = clean }
                    bump()
                    guard !clean.isEmpty else { return }
                    MTMediaTokWave28Wallets.fetchRealOnChainBalances(address: clean) { res in
                        bump()
                        if case let .failure(err) = res {
                            mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка TonAPI v2", text: err.localizedDescription)
                        } else {
                            mtPresentNativeToast(context: context, from: weakController, text: "Реальный On-Chain баланс обновлён!")
                        }
                    }
                }
            )
        }
        screen.tap["pv.rc.fetch"] = {
            MTMediaTokWave28Wallets.fetchRealOnChainBalances(address: cfg.realBoundTonAddress) { res in
                bump()
                switch res {
                case let .success(snap):
                    mtPresentNativeToast(context: context, from: weakController, text: "TON: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.tonBalance, asset: "TON")) • GRAM: \(MTMediaTokWave28Wallets.formatCryptoAmount(snap.gramBalance, asset: "GRAM"))")
                case let .failure(err):
                    mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка TonAPI v2", text: err.localizedDescription)
                }
            }
        }
        screen.tap["pv.rc.toaddr"] = {
            mtPresentNativePrompt(
                context: context,
                from: weakController,
                title: "TON / Gram адрес получателя",
                subtitle: detectedBioAddr.map { "В БИО профиля автоматически найден адрес \($0). Можете оставить его или указать другой:" }
                    ?? "Введите адрес UQ... или EQ... получателя:",
                value: effectiveRecipientAddr ?? "",
                placeholder: "UQ...",
                characterLimit: 96,
                apply: { raw in
                    MTMediaTokWave28Wallets.updateConfig { $0.manualRecipientTonAddress = raw.trimmingCharacters(in: .whitespacesAndNewlines) }
                    bump()
                }
            )
        }
        screen.tap["pv.rc.send_ton"] = {
            let launchPickerForAddr: (String) -> Void = { addr in
                let tonAmt = (draftAsset == "TON") ? draftAmount : 1.0
                let gramAmt = (draftAsset == "GRAM") ? draftAmount : 5000.0
                mtPresentNativeActionSheet(
                    context: context,
                    from: weakController,
                    title: "Рил перевод на \(addr.prefix(8))…\(addr.suffix(6))",
                    buttons: [
                        ("Отправить \(MTMediaTokWave28Wallets.formatCryptoAmount(tonAmt, asset: "TON")) TON (Tonkeeper)", false, {
                            if !MTMediaTokWave28Wallets.openRealTonOrGramTransfer(recipientAddress: addr, asset: "TON", amount: tonAmt, comment: cfg.chequeComment) {
                                mtPresentNativeToast(context: context, from: weakController, text: "Некорректная или слишком большая сумма для перевода")
                            }
                        }),
                        ("Отправить \(MTMediaTokWave28Wallets.formatCryptoAmount(gramAmt, asset: "GRAM")) GRAM Jetton (Tonkeeper)", false, {
                            if !MTMediaTokWave28Wallets.openRealTonOrGramTransfer(recipientAddress: addr, asset: "GRAM", amount: gramAmt, comment: cfg.chequeComment) {
                                mtPresentNativeToast(context: context, from: weakController, text: "Некорректная или слишком большая сумма для перевода")
                            }
                        }),
                        ("Открыть кошелёк с пустой суммой", false, {
                            if !MTMediaTokWave28Wallets.openRealTonOrGramTransfer(recipientAddress: addr, asset: "TON", amount: 0, comment: cfg.chequeComment) {
                                mtPresentNativeToast(context: context, from: weakController, text: "Не удалось открыть ссылку кошелька")
                            }
                        })
                    ]
                )
            }

            if let addr = effectiveRecipientAddr, !addr.isEmpty {
                launchPickerForAddr(addr)
            } else {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Адрес для Рил-перевода",
                    subtitle: "У собеседника в БИО не указан TON-кошелёк. Введите адрес UQ... или EQ...:",
                    value: UIPasteboard.general.string.flatMap { MTMediaTokWave28Wallets.extractTonWalletAddress(from: $0) } ?? "",
                    placeholder: "UQ...",
                    characterLimit: 96,
                    apply: { entered in
                        let clean = entered.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !clean.isEmpty else { return }
                        MTMediaTokWave28Wallets.updateConfig { $0.manualRecipientTonAddress = clean }
                        bump()
                        launchPickerForAddr(clean)
                    }
                )
            }
        }

        // ====================================================================
        // SECTION 4: REAL CUSTODIAL API (@send Crypto Pay / @xrocket Rocket Pay) + KEYLESS BOT ACTIONS
        // ====================================================================
        var realApiRows: [MTNativeRow] = [
            MTNativeRow(id: "pv.api.h", kind: .header("Режим «РИЛ» — Официальный бот @\(provider.botUsername) и Pay API"))
        ]

        if provider == .cryptoBot {
            let hasToken = (MTMediaTokWave28Wallets.cryptoPayApiToken != nil)
            realApiRows.append(MTNativeRow(
                id: "pv.api.cbot_tok",
                kind: .disclosure(
                    title: "Crypto-Pay-API-Token",
                    label: MTMediaTokWave28Wallets.maskedTokenSummary(MTMediaTokWave28Wallets.cryptoPayApiToken),
                    icon: .system("key.fill"),
                    enabled: true
                )
            ))
            if !cfg.realCryptoBotBalances.isEmpty {
                let realFiat = rates.sumPortfolio(cfg.realCryptoBotBalances)
                let nonZero = cfg.realCryptoBotBalances
                    .filter { $0.value > 0 }
                    .sorted { $0.key < $1.key }
                    .map { "\(MTMediaTokWave28Wallets.formatCryptoAmount($0.value, asset: $0.key)) \($0.key)" }
                    .joined(separator: " • ")
                let text = nonZero.isEmpty
                    ? "Кастодиальный баланс Crypto Pay: 0.00 USDT"
                    : "Рил баланс Crypto Pay (\(MTMediaTokWave28Wallets.formatFiatPair(usd: realFiat.usd, rub: realFiat.rub))):\n\(nonZero)"
                realApiRows.append(MTNativeRow(id: "pv.api.cbot_bal", kind: .info(text)))
            }
            realApiRows.append(MTNativeRow(
                id: "pv.api.cbot_fetch",
                kind: .action(title: "Обновить Рил-баланс по API (@send getBalance)", destructive: false, enabled: hasToken)
            ))
            realApiRows.append(MTNativeRow(
                id: "pv.api.cbot_mkcheck",
                kind: .action(
                    title: "Создать РИЛ чек \(MTMediaTokWave28Wallets.formatCryptoAmount(draftAmount, asset: draftAsset)) \(draftAsset) по API и отправить в чат",
                    destructive: false,
                    enabled: hasToken
                )
            ))

            screen.tap["pv.api.cbot_tok"] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Crypto-Pay-API-Token (@send)",
                    subtitle: "Откройте @send -> Crypto Pay -> Create App и вставьте API-токен (хранится в iOS Keychain; пустая строка — удалить):",
                    value: MTMediaTokWave28Wallets.cryptoPayApiToken ?? "",
                    placeholder: "123456:AA...",
                    characterLimit: 256,
                    apply: { entered in
                        MTMediaTokWave28Wallets.cryptoPayApiToken = entered
                        bump()
                        if !entered.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            MTMediaTokWave28Wallets.fetchRealCryptoBotBalances { res in
                                bump()
                                switch res {
                                case .success:
                                    mtPresentNativeToast(context: context, from: weakController, text: "Токен сохранён в Keychain, Рил-баланс @send загружен!")
                                case let .failure(err):
                                    mtPresentNativeAlert(context: context, from: weakController, title: "Crypto Pay API", text: err.localizedDescription)
                                }
                            }
                        } else {
                            mtPresentNativeToast(context: context, from: weakController, text: "Crypto-Pay-API-Token удалён из Keychain")
                        }
                    }
                )
            }
            screen.tap["pv.api.cbot_fetch"] = {
                MTMediaTokWave28Wallets.fetchRealCryptoBotBalances { res in
                    bump()
                    switch res {
                    case .success:
                        mtPresentNativeToast(context: context, from: weakController, text: "Реальный баланс @send обновлён по API")
                    case let .failure(err):
                        mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка Crypto Pay API", text: err.localizedDescription)
                    }
                }
            }
            screen.tap["pv.api.cbot_mkcheck"] = {
                MTMediaTokWave28Wallets.createRealCryptoBotChequeAndSend(
                    context: context,
                    targetPeerId: targetPeerId,
                    asset: draftAsset,
                    amount: draftAmount,
                    comment: cfg.chequeComment,
                    from: weakController
                ) { res in
                    bump()
                    if case let .failure(err) = res {
                        mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка createCheck (@send)", text: err.localizedDescription)
                    }
                }
            }
        } else if provider == .xRocket {
            let hasKey = (MTMediaTokWave28Wallets.xRocketPayApiKey != nil)
            realApiRows.append(MTNativeRow(
                id: "pv.api.xr_key",
                kind: .disclosure(
                    title: "Rocket-Pay-Key",
                    label: MTMediaTokWave28Wallets.maskedTokenSummary(MTMediaTokWave28Wallets.xRocketPayApiKey),
                    icon: .system("key.fill"),
                    enabled: true
                )
            ))
            if !cfg.realXRocketBalances.isEmpty || !cfg.realXRocketAppName.isEmpty {
                let realFiat = rates.sumPortfolio(cfg.realXRocketBalances)
                let nonZero = cfg.realXRocketBalances
                    .filter { $0.value > 0 }
                    .sorted { $0.key < $1.key }
                    .map { "\(MTMediaTokWave28Wallets.formatCryptoAmount($0.value, asset: $0.key)) \($0.key)" }
                    .joined(separator: " • ")
                let appHeader = cfg.realXRocketAppName.isEmpty ? "Rocket Pay" : cfg.realXRocketAppName
                let text = nonZero.isEmpty
                    ? "Рил приложение \(appHeader): активных балансов 0"
                    : "Рил баланс \(appHeader) (\(MTMediaTokWave28Wallets.formatFiatPair(usd: realFiat.usd, rub: realFiat.rub))):\n\(nonZero)"
                realApiRows.append(MTNativeRow(id: "pv.api.xr_bal", kind: .info(text)))
            }
            realApiRows.append(MTNativeRow(
                id: "pv.api.xr_fetch",
                kind: .action(title: "Обновить Рил-баланс по API (@xrocket app/info)", destructive: false, enabled: hasKey)
            ))
            realApiRows.append(MTNativeRow(
                id: "pv.api.xr_mkcheck",
                kind: .action(
                    title: "Создать РИЛ чек \(MTMediaTokWave28Wallets.formatCryptoAmount(draftTotal, asset: draftAsset)) \(draftAsset) по API и отправить в чат",
                    destructive: false,
                    enabled: hasKey
                )
            ))

            screen.tap["pv.api.xr_key"] = {
                mtPresentNativePrompt(
                    context: context,
                    from: weakController,
                    title: "Rocket-Pay-Key (@xrocket)",
                    subtitle: "Откройте @xrocket -> Rocket Pay -> Create App и вставьте ключ (хранится в iOS Keychain; пустая строка — удалить):",
                    value: MTMediaTokWave28Wallets.xRocketPayApiKey ?? "",
                    placeholder: " Rocket-Pay-Key...",
                    characterLimit: 256,
                    apply: { entered in
                        MTMediaTokWave28Wallets.xRocketPayApiKey = entered
                        bump()
                        if !entered.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            MTMediaTokWave28Wallets.fetchRealXRocketBalances { res in
                                bump()
                                switch res {
                                case .success:
                                    mtPresentNativeToast(context: context, from: weakController, text: "Ключ сохранён в Keychain, Рил-баланс @xrocket загружен!")
                                case let .failure(err):
                                    mtPresentNativeAlert(context: context, from: weakController, title: "xRocket Pay API", text: err.localizedDescription)
                                }
                            }
                        } else {
                            mtPresentNativeToast(context: context, from: weakController, text: "Rocket-Pay-Key удалён из Keychain")
                        }
                    }
                )
            }
            screen.tap["pv.api.xr_fetch"] = {
                MTMediaTokWave28Wallets.fetchRealXRocketBalances { res in
                    bump()
                    switch res {
                    case .success:
                        mtPresentNativeToast(context: context, from: weakController, text: "Реальный баланс @xrocket обновлён по API")
                    case let .failure(err):
                        mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка xRocket Pay API", text: err.localizedDescription)
                    }
                }
            }
            screen.tap["pv.api.xr_mkcheck"] = {
                MTMediaTokWave28Wallets.createRealXRocketChequeAndSend(
                    context: context,
                    targetPeerId: targetPeerId,
                    asset: draftAsset,
                    amountPerUser: draftAmount,
                    activations: draftActs,
                    comment: cfg.chequeComment,
                    password: cfg.chequePassword,
                    from: weakController
                ) { res in
                    bump()
                    if case let .failure(err) = res {
                        mtPresentNativeAlert(context: context, from: weakController, title: "Ошибка multi-cheque (@xrocket)", text: err.localizedDescription)
                    }
                }
            }
        }

        // Keyless 1-Tap Official Bot Quick Actions (works immediately with 0 API keys!)
        realApiRows.append(MTNativeRow(
            id: "pv.api.openbot",
            kind: .disclosure(
                title: "Открыть официальный бот @\(provider.botUsername)",
                label: "Без API-ключа",
                icon: .system("arrow.up.right.circle.fill"),
                enabled: true
            )
        ))
        realApiRows.append(MTNativeRow(
            id: "pv.api.inlinecmd",
            kind: .disclosure(
                title: "Инлайн-чек @\(provider.botUsername) \(MTMediaTokWave28Wallets.formatCryptoAmount(draftAmount, asset: draftAsset)) \(draftAsset) в чат",
                label: "Буфер + Чат",
                icon: .system("doc.on.clipboard.fill"),
                enabled: true
            )
        ))
        screen.sections.append(realApiRows)

        screen.tap["pv.api.openbot"] = {
            MTMediaTokWave28Wallets.openOfficialBotChat(context: context, provider: provider, from: weakController)
        }
        screen.tap["pv.api.inlinecmd"] = {
            MTMediaTokWave28Wallets.copyInlineCommandAndOpenChat(
                context: context,
                targetPeerId: targetPeerId,
                provider: provider,
                amount: draftAmount,
                asset: draftAsset,
                from: weakController
            )
        }

        // ====================================================================
        // SECTION 5: PROVIDER OPERATION HISTORY
        // ====================================================================
        let provHistory = cfg.history.filter { $0.provider == provider }
        var histRows: [MTNativeRow] = [
            MTNativeRow(id: "pv.hist.h", kind: .header("История операций \(provider.shortBrand) (\(provHistory.count))"))
        ]
        if provHistory.isEmpty {
            histRows.append(MTNativeRow(id: "pv.hist.emp", kind: .info("Здесь отображаются все отправленные и полученные визуал-чеки и рил-чеки \(provider.shortBrand) с датой и суммой.")))
        } else {
            let df = DateFormatter()
            df.dateFormat = "dd.MM HH:mm"
            for item in provHistory.prefix(10) {
                let rId = "pv.hist.\(item.id)"
                let sign = item.direction == .incomingFromPeer ? "+" : "-"
                let mode = item.isRealMode ? "РИЛ" : "ВИЗУАЛ"
                let dt = df.string(from: Date(timeIntervalSince1970: TimeInterval(item.timestamp)))
                histRows.append(MTNativeRow(
                    id: rId,
                    kind: .disclosure(
                        title: "\(sign)\(MTMediaTokWave28Wallets.formatCryptoAmount(item.amount, asset: item.asset)) \(item.asset) → \(item.peerTitle)",
                        label: "\(mode) • \(dt)",
                        icon: nil,
                        enabled: true
                    )
                ))
                screen.tap[rId] = {
                    UIPasteboard.general.string = item.chequeCode
                    mtPresentNativeToast(context: context, from: weakController, text: "Скопировано: \(item.chequeCode)")
                }
            }
        }
        screen.sections.append(histRows)

        return screen
    }

    let controller = mtMakeNativeListController(context: context, model: modelSignal)
    weakController = controller
    return controller
}
