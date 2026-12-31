//
//  RawMaterial.swift
//  BusinessSimulator
//
//  Created by jon mantooth on 7/20/26.
//

import Foundation

enum InventoryType: String, Codable {
    case sugar
    case strawberry
    case milk
    case yogurt
    case ice
    case hotDog
    case beef
    case spices
    case bun
    case yeast
    case condiments
    case onion
    case butter
    case flour
    case apple
    case cinnamon
    case cocoaPowder
    case heavyCream
    case marshmallows
}

typealias Days = Int

struct Inventory: Identifiable, Equatable {
    let type: InventoryType
    let name: String
    let smallIcon: GameIcon
    let largeIcon: GameIcon
    let pricePerUnit: Double
    let purchaseAmount: Int
    let purchaseUnit: String?
    let purchaseAmountLabel: String
    let lifespan: Days

    var id: InventoryType {
        type
    }
    
    init(
        type: InventoryType,
        name: String,
        smallIcon: GameIcon,
        largeIcon: GameIcon? = nil,
        pricePerUnit: Double,
        amount: Int,
        unit: String? = nil,
        lifespan: Days
    )
    {
        self.type = type
        self.name = name
        self.smallIcon = smallIcon
        self.largeIcon = largeIcon ?? smallIcon
        self.pricePerUnit = pricePerUnit
        self.purchaseAmount = amount
        self.purchaseUnit = unit
        self.lifespan = lifespan
        
        if let unit {
            self.purchaseAmountLabel = "\(amount) \(unit)"
        } else {
            self.purchaseAmountLabel = "\(amount)"
        }
    }
}

/// One inventory unit always represents the original catalog package size,
/// regardless of the size currently offered for sale.
struct InventoryPurchaseDay: Codable, Equatable {
    var remainingUnits: Double
    let costPerUnit: Double
}

struct ExpiredInventory {
    var units: Double = 0
    var cost: Double = 0
}

struct InventoryByAge {
    var currentDay: Int
    private(set) var purchasesByDay: [Int: InventoryPurchaseDay]

    init(currentDay: Int, purchasesByDay: [Int: InventoryPurchaseDay] = [:]) {
        self.currentDay = currentDay
        self.purchasesByDay = purchasesByDay
    }

    var totalInventory: Double {
        purchasesByDay.values.reduce(0) { $0 + $1.remainingUnits }
    }

    var newInventory: Double {
        purchasesByDay[currentDay]?.remainingUnits ?? 0
    }

    func calculateFreshness(lifespan: Days) -> Double {
        guard lifespan > 0 else { return 0 }
        guard lifespan < 180 else { return 1 }

        guard let nextPurchaseDay = purchasesByDay.keys.min() else { return 1 }

        let age = currentDay - nextPurchaseDay
        let relativeAge = Double(age) / Double(lifespan)
        return max(1 - pow(relativeAge, 2), 0)
    }

    mutating func reset(currentDay: Int) {
        self.currentDay = currentDay
        purchasesByDay.removeAll()
    }

    mutating func recordPurchase(
        units: Double,
        costPerUnit: Double,
        on purchaseDay: Int
    ) {
        guard units > 0 else { return }
        if let existing = purchasesByDay[purchaseDay] {
            precondition(
                existing.costPerUnit == costPerUnit,
                "The package price cannot change within a purchase day."
            )
            purchasesByDay[purchaseDay]?.remainingUnits += units
        } else {
            purchasesByDay[purchaseDay] = InventoryPurchaseDay(
                remainingUnits: units,
                costPerUnit: costPerUnit
            )
        }
    }

    /// Consumes baseline-package units in FIFO order at their original cost.
    mutating func consumeInventory(
        productsSold: Double,
        recipeUnit: Double,
        basePackageAmount: Double
    ) -> Double {
        var unitsNeeded = productsSold * recipeUnit / basePackageAmount
        guard unitsNeeded > 0 else { return 0 }

        var cost = 0.0
        for day in purchasesByDay.keys.sorted() {
            guard unitsNeeded > 0 else { break }
            guard var purchase = purchasesByDay[day] else { continue }
            let units = min(purchase.remainingUnits, unitsNeeded)
            cost += units * purchase.costPerUnit
            unitsNeeded -= units
            purchase.remainingUnits -= units
            purchasesByDay[day] = purchase.remainingUnits > 0 ? purchase : nil
        }
        return cost
    }

    /// Removes expired purchases and returns their remaining quantity and cost.
    mutating func removeExpiredInventory(lifeSpan: Days) -> ExpiredInventory {
        let latestExpiredDay = currentDay - lifeSpan
        var expired = ExpiredInventory()
        for day in purchasesByDay.keys.filter({ $0 <= latestExpiredDay }) {
            guard let purchase = purchasesByDay.removeValue(forKey: day) else { continue }
            expired.units += purchase.remainingUnits
            expired.cost += purchase.remainingUnits * purchase.costPerUnit
        }
        return expired
    }
}
