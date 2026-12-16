//
//  GameRunner.swift
//  BusinessSimulator
//
//  Created by jon mantooth on 7/27/26.
//

import Foundation

struct GameRunner {

    private let gameState: GameState
    private let revenueStandardDeviationRate = 0.05
    private let departments: [any Department]
    private var summary: DaySummary
    
    init(
        gameState: GameState
    ) {
        self.gameState = gameState
        self.departments = gameState.departments
        self.summary = DaySummary(
            day: self.gameState.calendar.simulationDay,
            locationID: self.gameState.locationState!.activeLocationID,
            startingBalance: self.gameState.finance.actualBalance
        )
    }

    func calculateMaximumSales() -> Int {
        let maximumMarketSizeMultiplier = departments.reduce(1.0) {
            $0 * $1.calculateMaximumMarketSize()
        }

        return MaximumSalesBalance.maximumSales(
            for: gameState.productState!.product,
            maximumMarketSizeMultiplier: maximumMarketSizeMultiplier
        )
    }
    
    func simulateDay() -> DaySummary {
        var demand = 1.0
        var marketSize = 1.0

        for department in departments {
            demand *= department.calculateDemand()
            marketSize *= department.calculateMarketSize()
        }

        gameState.productState!.updateCurrentIdealPrice(
            demand: demand
        )

        addPriceAnalysisFactorsToSummary()

        let baselineRevenue =
            gameState.productState!.calculateBaselineRevenue()

        let marketAdjustedRevenue = baselineRevenue * marketSize
        let predictedRevenue = calculatePredictedRevenue(
            baselineRevenue: marketAdjustedRevenue
        )
        
        let predictedSales = gameState.productState!.calculatePredictedSales(
            predictedRevenue: predictedRevenue)
        summary.demandedSales = predictedSales

        summary.salesLimits = departments.flatMap {
            $0.calculateSalesLimits()
        }

        let lowestSalesLimit = summary.salesLimits
            .map(\.units)
            .min()
            ?? predictedSales
        let actualSales = min(predictedSales, lowestSalesLimit)
        summary.sales = actualSales

        let demandFulfillmentRate = Self.calculateDemandFulfillmentRate(
            demandedSales: predictedSales,
            actualSales: actualSales
        )

        if demandFulfillmentRate < 1.0 {
            let selloutTime = gameState.businessHours!
                .calculateSelloutTime(
                    demandFulfillmentRate: demandFulfillmentRate
                )
            summary.addNote(
                sectionName: "Sales",
                note: "Sold out at \(selloutTime.formatted)."
            )
        }

        let dailyReputationResult =
            gameState.reputation!.calculateDailyReputation(
                price: gameState.productState!.price,
                idealPrice: gameState.productState!.currentIdealPrice,
                demandFulfillmentRate: demandFulfillmentRate,
                productInventoryStates:
                    gameState.productState!.productInventoryStates
            )
        summary.dailyReputationResult = dailyReputationResult
        
        var totalCosts: Double = 0
        for department in departments{
            totalCosts += department.calculateDailyCosts(
                sales: actualSales,
                summary: summary
            )
        }

        if gameState.calendar.currentWeekday == .friday {
            let weeklyCostMultiplier =
                gameState.calendar.operatingPeriodDay < 5
                    ? Double(
                        gameState.calendar.operatingPeriodDay
                    ) / 5.0
                    : 1.0

            for department in departments {
                totalCosts += department.calculateWeeklyCosts(
                    summary: summary,
                    multiplier: weeklyCostMultiplier
                )
            }
        }

        let actualRevenue = Double(actualSales) * gameState.productState!.price
        summary.revenue = actualRevenue
        
        return summary
    }

    func finalizeDay() {
        gameState.movePendingBusinessEvents(to: summary)

        gameState.reputation!.updateOverallReputation(
            dailyReputationResult: summary.dailyReputationResult!
        )

        // all department end day actions will not be effective until following
        // day so we will use simulationDay + 1 as our day
        let nextSimulationDay = gameState.calendar.simulationDay + 1
        for department in departments {
            department.prepForNextDay(
                currentDay: nextSimulationDay,
                summary: summary
            )
        }

        gameState.finance.actualBalance = summary.balance
        gameState.finance.displayedBalance = summary.balance

        gameState.simulationSummary.daySummaries.append(summary)
        gameState.businessAnalytics.append(from: summary)
    }

    static func prepForNextDay(
        gameState: GameState
    ) {
        gameState.calendar.advanceDay()

        if gameState.calendar.currentWeekday == .monday {
            prepForNextWeek(gameState: gameState)
        }

        // Delayed purchase effects are activated only after the completed
        // day's inventory and other department preparation has finished.
        gameState.applyPendingUpgrades()
        
        
    }

    private static func prepForNextWeek(
        gameState: GameState
    ) {
        gameState.weather.generateWeeklyForecast(
            starting: gameState.calendar.currentDate
        )
    }

    static func calculateDemandFulfillmentRate(
        demandedSales: Int,
        actualSales: Int
    ) -> Double {
        demandedSales > 0
            ? Double(actualSales) / Double(demandedSales)
            : 1.0
    }

    private func addPriceAnalysisFactorsToSummary() {
        guard let productState = gameState.productState,
              let reputation = gameState.reputation,
              let equipmentState = gameState.equipmentState,
              let advertisementState = gameState.advertisementState,
              let activeAdvertisement =
                advertisementState.activeAdvertisement else {
            preconditionFailure(
                "Price analysis factors require an initialized business."
            )
        }

        let dailyWeather = gameState.weather.weather(
            for: gameState.calendar.currentDate
        )

        summary.price = productState.price
        summary.idealPrice = productState.currentIdealPrice
        summary.highTemperature = dailyWeather.highTemperature
        summary.lowTemperature = dailyWeather.lowTemperature
        summary.weatherDemandMultiplier =
            productState.product.temperatureInterpolationFormula
                .demandMultiplier(for: dailyWeather.demandTemperature)
        summary.businessReputation = reputation.overallReputation
        summary.equipmentLevel =
            equipmentState.activePrimaryEquipment.tierLevel
        summary.advertisementLevel = activeAdvertisement.tierLevel
    }

    /// Applies natural daily variance to baseline revenue using a normal
    /// (Gaussian) distribution with the baseline as its expected value.
    private func calculatePredictedRevenue(
        baselineRevenue: Double
    ) -> Double {

        let standardDeviation =
            baselineRevenue * revenueStandardDeviationRate

        //find predicted revenue using a standard probability distribution
        let u1 = Double.random(in: 0..<1)
        let u2 = Double.random(in: 0..<1)

        let z =
            sqrt(-2.0 * log(u1)) *
            cos(2.0 * .pi * u2)

        let predictedRevenue =
            baselineRevenue + z * standardDeviation

        let minRevenue =
            baselineRevenue - 3 * standardDeviation

        let maxRevenue =
            baselineRevenue + 3 * standardDeviation

        return min(max(predictedRevenue, minRevenue), maxRevenue)
    }
}
