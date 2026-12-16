import Foundation
import Observation

@Observable
final class CertificationState {
    let product: ProductID
    let startDate: Date
    private(set) var achievedLevel: CertificationLevel?
    private(set) var lastAttemptDate: Date?
    private(set) var lastCompletedOperatingPeriodNumber: Int?

    var targetLevel: CertificationLevel? {
        switch achievedLevel {
        case nil:
            return .levelOne
        case .levelOne:
            return .levelTwo
        case .levelTwo:
            return .levelThree
        case .levelThree:
            return nil
        }
    }

    init(
        product: ProductID,
        startDate: Date,
        achievedLevel: CertificationLevel? = nil,
        lastAttemptDate: Date? = nil,
        lastCompletedOperatingPeriodNumber: Int? = nil
    ) {
        self.product = product
        self.startDate = startDate
        self.achievedLevel = achievedLevel
        self.lastAttemptDate = lastAttemptDate
        self.lastCompletedOperatingPeriodNumber =
            lastCompletedOperatingPeriodNumber
    }

    func award(_ level: CertificationLevel) {
        precondition(
            level == targetLevel,
            "Certification levels must be awarded in order."
        )
        achievedLevel = level
    }

    fileprivate struct RollbackState {
        let achievedLevel: CertificationLevel?
        let lastAttemptDate: Date?
        let lastCompletedOperatingPeriodNumber: Int?
    }

    fileprivate func captureRollbackState() -> RollbackState {
        RollbackState(
            achievedLevel: achievedLevel,
            lastAttemptDate: lastAttemptDate,
            lastCompletedOperatingPeriodNumber:
                lastCompletedOperatingPeriodNumber
        )
    }

    fileprivate func recordCompletedAttempt(
        on date: Date,
        operatingPeriodNumber: Int,
        certificationLevel: CertificationLevel,
        passed: Bool
    ) {
        lastAttemptDate = date

        if passed {
            award(certificationLevel)
            lastCompletedOperatingPeriodNumber = operatingPeriodNumber
        }
    }

    fileprivate func restore(from state: RollbackState) {
        achievedLevel = state.achievedLevel
        lastAttemptDate = state.lastAttemptDate
        lastCompletedOperatingPeriodNumber =
            state.lastCompletedOperatingPeriodNumber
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

enum CertificationUnavailabilityReason: Equatable {
    case firstMonthOfGame
    case alreadyAttemptedThisMonth
    case locationLevelRequired(LocationTierLevel)
    case alreadyCertifiedThisOperatingPeriod
    case insufficientFunds
    case operatingReserveRequired
}

enum CertificationAvailability: Equatable {
    case available
    case unavailable(CertificationUnavailabilityReason)

    var canBegin: Bool {
        self == .available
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
        let currentDate = gameState.calendar.currentDate

        if Self.isSameCalendarMonth(
            currentDate,
            certificationState.startDate
        ) {
            return .unavailable(.firstMonthOfGame)
        }

        if let lastAttemptDate = certificationState.lastAttemptDate,
           Self.isSameCalendarMonth(currentDate, lastAttemptDate) {
            return .unavailable(.alreadyAttemptedThisMonth)
        }

        let activeLocationTier = gameState.locationState!.activeTier.level
        if activeLocationTier == .tierOne,
           configuration.level != .levelOne {
            return .unavailable(.locationLevelRequired(.tierTwo))
        }

        let operatingPeriod = gameState.calendar.operatingPeriod!
        if activeLocationTier == .tierTwo,
           certificationState.lastCompletedOperatingPeriodNumber
                == operatingPeriod.number {
            return .unavailable(.alreadyCertifiedThisOperatingPeriod)
        }

        switch gameState.finance.purchaseAvailability(
            for: configuration.price
        ) {
        case .available:
            return .available
        case .insufficientFunds:
            return .unavailable(.insufficientFunds)
        case .operatingReserveRequired:
            return .unavailable(.operatingReserveRequired)
        case let .locationLocked(requiredTier):
            return .unavailable(.locationLevelRequired(requiredTier))
        }
    }

    /// Every finished session records its attempt and fee. Passing also
    /// awards the target level and records the operating period. If
    /// persistence fails, restore all affected state so the in-memory game
    /// and the last valid save remain synchronized.
    func complete(passed: Bool) -> CertificationCompletionResult {
        let certificationRollback = certificationState.captureRollbackState()
        let displayedBalance = gameState.finance.displayedBalance
        let pendingBusinessEvents = gameState.pendingBusinessEvents
        let currentDate = gameState.calendar.currentDate
        let operatingPeriodNumber = gameState.calendar.operatingPeriod!.number

        certificationState.recordCompletedAttempt(
            on: currentDate,
            operatingPeriodNumber: operatingPeriodNumber,
            certificationLevel: configuration.level,
            passed: passed
        )
        gameState.finance.displayedBalance -= configuration.price
        gameState.pendingBusinessEvents.append(
            BusinessEvent(
                simulationDay: gameState.calendar.simulationDay,
                calendarDate: currentDate,
                type: .certification(
                    CertificationEvent(level: configuration.level)
                ),
                title: "Level \(configuration.level.rawValue) Certification",
                financialTransaction: FinancialTransaction(
                    amount: configuration.price,
                    direction: .outflow
                )
            )
        )

        do {
            try saveRepository.save(GameSave(gameState: gameState))
            return passed ? .completed : .notPassed
        } catch {
            certificationState.restore(from: certificationRollback)
            gameState.finance.displayedBalance = displayedBalance
            gameState.pendingBusinessEvents = pendingBusinessEvents
            return .saveFailed
        }
    }

    private static func isSameCalendarMonth(
        _ firstDate: Date,
        _ secondDate: Date
    ) -> Bool {
        let calendar = Foundation.Calendar(identifier: .gregorian)
        let components: Set<Calendar.Component> = [.year, .month]
        return calendar.dateComponents(components, from: firstDate)
            == calendar.dateComponents(components, from: secondDate)
    }
}
