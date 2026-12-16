//
//  Department.swift
//  BusinessSimulator
//
//  Created by jon mantooth on 7/28/26.
//

protocol Department {

    func calculateDemand() -> Double

    func calculateMarketSize() -> Double

    func calculateMaximumMarketSize() -> Double

    func calculateSalesLimits() -> [SalesLimit]
    
    func calculateDailyCosts(
        sales: Int,
        summary: DaySummary
    ) -> Double

    func calculateWeeklyCosts(
        summary: DaySummary,
        multiplier: Double
    ) -> Double
    
    func prepForNextDay(
        currentDay: Int,
        summary: DaySummary
    )
}

extension Department {

    func calculateDemand() -> Double {
        return 1.0
    }

    func calculateMarketSize() -> Double {
        return 1.0
    }

    func calculateMaximumMarketSize() -> Double {
        return 1.0
    }

    func calculateSalesLimits() -> [SalesLimit] {
        []
    }
    
    func calculateDailyCosts(
        sales: Int,
        summary: DaySummary
    ) -> Double {

        return 0
    }

    
    func calculateWeeklyCosts(
        summary: DaySummary,
        multiplier: Double
    ) -> Double {
        return 0
    }


    func calculateWeeklyCosts(
        summary: DaySummary
    ) -> Double {
        calculateWeeklyCosts(
            summary: summary,
            multiplier: 1.0
        )
    }
    
    func prepForNextDay(
        currentDay: Int,
        summary: DaySummary
    ) {
        // Default implementation: no end-of-day work required.
    }
}
