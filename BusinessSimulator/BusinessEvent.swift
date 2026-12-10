import Foundation

enum PurchaseCategory: String, Codable {
    case inventory
    case advertisement
    case equipment
    case labor
    case transport
    case storage
}

struct PurchaseEvent: Codable {
    let category: PurchaseCategory
    let itemID: String
}

struct RelocationEvent: Codable {
    let previousLocationID: LocationID
    let newLocationID: LocationID
}

struct CertificationEvent: Codable {
    let level: CertificationLevel
}

enum BusinessEventType: Codable {
    case purchase(PurchaseEvent)
    case relocation(RelocationEvent)
    case certification(CertificationEvent)
}

struct BusinessEvent: Identifiable, Codable {
    let id: UUID
    let simulationDay: Int
    let calendarDate: Date
    let type: BusinessEventType
    let title: String
    let details: String?
    let financialTransaction: FinancialTransaction?

    init(
        id: UUID = UUID(),
        simulationDay: Int,
        calendarDate: Date,
        type: BusinessEventType,
        title: String,
        details: String? = nil,
        financialTransaction: FinancialTransaction? = nil
    ) {
        self.id = id
        self.simulationDay = simulationDay
        self.calendarDate = calendarDate
        self.type = type
        self.title = title
        self.details = details
        self.financialTransaction = financialTransaction
    }
}

extension BusinessEvent {
    var costCategory: CostCategory {
        switch type {
        case let .purchase(purchaseEvent):
            return purchaseEvent.category.costCategory
        case .relocation:
            return .relocation
        case .certification:
            // Certification is presented as part of the Marketing department.
            return .advertising
        }
    }
}
