import Foundation
import Observation

@Observable
final class CertificationState {
    let product: ProductID
    private(set) var achievedLevel: CertificationLevel?

    var targetLevel: CertificationLevel? {
        switch achievedLevel {
        case nil:
            return .levelOne
        case .levelOne:
            // Higher-level configurations and availability rules will be
            // added after the level-one certification flow is finalized.
            return nil
        case .levelTwo, .levelThree:
            return nil
        }
    }

    init(
        product: ProductID,
        achievedLevel: CertificationLevel? = nil
    ) {
        self.product = product
        self.achievedLevel = achievedLevel
    }

    func award(_ level: CertificationLevel) {
        precondition(
            level == targetLevel,
            "Certification levels must be awarded in order."
        )
        achievedLevel = level
    }

    fileprivate func restoreAchievedLevel(_ level: CertificationLevel?) {
        achievedLevel = level
    }
}

/// Converts certification progress into a cumulative market-size benefit.
/// Certification is intentionally independent of the permanent transport,
/// advertising, and reputation weights: each achieved level broadens the
/// market already earned through those dimensions.
final class CertificationDimension: Dimension {
    static let levelOneMultiplier = 1.08
    static let levelTwoMultiplier = 1.18
    static let levelThreeMultiplier = 1.30
    static let maximumMarketSizeMultiplier = levelThreeMultiplier

    private let certificationState: CertificationState

    init(certificationState: CertificationState) {
        self.certificationState = certificationState
    }

    func calculateMarketSize() -> Double {
        switch certificationState.achievedLevel {
        case nil:
            return 1.0
        case .levelOne:
            return Self.levelOneMultiplier
        case .levelTwo:
            return Self.levelTwoMultiplier
        case .levelThree:
            return Self.levelThreeMultiplier
        }
    }

    func calculateMaximumMarketSize() -> Double {
        Self.maximumMarketSizeMultiplier
    }
}

struct CertificationAvailability: Equatable {
    let financialAvailability: PurchaseAvailability

    var canBegin: Bool {
        financialAvailability == .available
    }
}

enum CertificationCompletionResult: Equatable {
    case completed
    case notPassed
    case saveFailed
}

struct CertificationWorkflow {
    let gameState: GameState
    let certificationState: CertificationState
    let configuration: CertificationConfiguration
    let saveRepository: any GameSaveRepository

    init(
        gameState: GameState,
        certificationState: CertificationState,
        configuration: CertificationConfiguration,
        saveRepository: any GameSaveRepository
    ) {
        precondition(
            certificationState.product == configuration.productID,
            "Certification state and configuration products must match."
        )
        precondition(
            certificationState.targetLevel == configuration.level,
            "Certification configuration must match the target level."
        )

        self.gameState = gameState
        self.certificationState = certificationState
        self.configuration = configuration
        self.saveRepository = saveRepository
    }

    func availability() -> CertificationAvailability {
        CertificationAvailability(
            financialAvailability: gameState.finance.purchaseAvailability(
                for: configuration.price
            )
        )
    }

    /// Certification progress is committed only after a passing attempt.
    /// If persistence fails, restore the previous level so the in-memory
    /// game and the last valid save remain synchronized.
    func complete(passed: Bool) -> CertificationCompletionResult {
        guard passed else { return .notPassed }

        let previousLevel = certificationState.achievedLevel
        certificationState.award(configuration.level)

        do {
            try saveRepository.save(GameSave(gameState: gameState))
            return .completed
        } catch {
            certificationState.restoreAchievedLevel(previousLevel)
            return .saveFailed
        }
    }
}
