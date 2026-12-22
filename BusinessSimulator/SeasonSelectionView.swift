import SwiftUI

enum BusinessStartSeason: String, CaseIterable, Identifiable {
    case spring
    case summer
    case fall
    case winter

    var id: String { rawValue }

    var name: String {
        rawValue.capitalized
    }

    var startDateDescription: String {
        switch self {
        case .spring:
            return "Begins March 1"
        case .summer:
            return "Begins May 1"
        case .fall:
            return "Begins September 1"
        case .winter:
            return "Begins December 1"
        }
    }

    var description: String {
        switch self {
        case .spring:
            return "Start as temperatures warm and customers head outdoors."
        case .summer:
            return "Start during the warmest stretch of the business year."
        case .fall:
            return "Start as cooler weather and seasonal flavors arrive."
        case .winter:
            return "Start during the coldest stretch of the business year."
        }
    }

    var systemImage: String {
        switch self {
        case .spring:
            return "leaf.fill"
        case .summer:
            return "sun.max.fill"
        case .fall:
            return "wind"
        case .winter:
            return "snowflake"
        }
    }

    var color: Color {
        switch self {
        case .spring:
            return Color(red: 0.28, green: 0.62, blue: 0.30)
        case .summer:
            return Color(red: 0.95, green: 0.58, blue: 0.12)
        case .fall:
            return Color(red: 0.72, green: 0.28, blue: 0.12)
        case .winter:
            return Color(red: 0.20, green: 0.52, blue: 0.78)
        }
    }

    var startingDate: Date {
        let month: Int

        switch self {
        case .spring:
            month = 3
        case .summer:
            month = 5
        case .fall:
            month = 9
        case .winter:
            month = 12
        }

        return Foundation.Calendar(
            identifier: .gregorian
        ).date(
            from: DateComponents(
                year: 2026,
                month: month,
                day: 1
            )
        )!
    }
}

struct SeasonSelectionView: View {
    let seasons: [BusinessStartSeason]
    let onContinue: (BusinessStartSeason) -> Void

    @State private var selectedSeason: BusinessStartSeason?

    private let darkBrown = Color(red: 0.23, green: 0.12, blue: 0.06)
    private let gold = Color(red: 0.82, green: 0.54, blue: 0.20)
    private let cream = Color(red: 1.0, green: 0.97, blue: 0.89)

    var body: some View {
        ScrollView {
            VStack(spacing: 9) {
                Text("Select Your Starting Season")
                    .font(.system(.title, design: .serif))
                    .fontWeight(.bold)
                    .foregroundStyle(darkBrown)
                    .multilineTextAlignment(.center)

                Text("Choose when your business journey will begin.")
                    .font(.subheadline)
                    .foregroundStyle(darkBrown.opacity(0.82))
                    .multilineTextAlignment(.center)

                decorativeDivider

                VStack(spacing: 7) {
                    ForEach(seasons) { season in
                        seasonCard(for: season)
                    }
                }

                continueButton
            }
            .padding(12)
            .background(
                LinearGradient(
                    colors: [
                        cream,
                        Color(red: 1.0, green: 0.93, blue: 0.78)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28)
                    .stroke(gold.opacity(0.8), lineWidth: 2)
            }
            .shadow(color: .black.opacity(0.2), radius: 10, y: 5)
            .frame(maxWidth: 350)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
        }
    }

    private var decorativeDivider: some View {
        HStack(spacing: 7) {
            Rectangle()
                .frame(width: 48, height: 1)

            Image(systemName: "calendar")
                .font(.caption)

            Rectangle()
                .frame(width: 48, height: 1)
        }
        .foregroundStyle(gold.opacity(0.75))
    }

    private var continueButton: some View {
        Button {
            if let selectedSeason {
                onContinue(selectedSeason)
            }
        } label: {
            Text("Continue")
                .font(.headline)
                .fontWeight(.bold)
                .foregroundStyle(darkBrown)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.80, blue: 0.37),
                    Color(red: 0.95, green: 0.60, blue: 0.12)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .clipShape(Capsule())
        .overlay {
            Capsule()
                .stroke(gold, lineWidth: 1.5)
        }
        .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
        .frame(maxWidth: 210)
        .disabled(selectedSeason == nil)
        .opacity(selectedSeason == nil ? 0.55 : 1)
    }

    private func seasonCard(
        for season: BusinessStartSeason
    ) -> some View {
        let isSelected = selectedSeason == season

        return Button {
            selectedSeason = season
        } label: {
            HStack(spacing: 9) {
                Image(systemName: season.systemImage)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(season.color)
                    .frame(width: 50)

                VStack(alignment: .leading, spacing: 3) {
                    Text(season.name)
                        .font(.system(.headline, design: .serif))
                        .fontWeight(.bold)
                        .foregroundStyle(darkBrown)

                    Text(season.startDateDescription)
                        .font(.caption.bold())
                        .foregroundStyle(season.color)

                    Text(season.description)
                        .font(.caption)
                        .foregroundStyle(darkBrown.opacity(0.78))
                        .multilineTextAlignment(.leading)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: 4)

                ZStack {
                    Circle()
                        .stroke(gold, lineWidth: 2)

                    if isSelected {
                        Circle()
                            .fill(gold)
                            .padding(5)
                    }
                }
                .frame(width: 26, height: 26)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity)
            .background(.white.opacity(isSelected ? 0.72 : 0.45))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(
                        gold.opacity(isSelected ? 0.9 : 0.35),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
            .clipShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }
}
