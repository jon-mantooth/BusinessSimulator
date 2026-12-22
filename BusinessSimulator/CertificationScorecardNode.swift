import SpriteKit

final class CertificationScorecardNode: SKNode {
    struct Row {
        let title: String
        let points: Int
        let icon: SKNode
        let showsStrikeThrough: Bool

        init(
            title: String,
            points: Int,
            icon: SKNode,
            showsStrikeThrough: Bool = false
        ) {
            self.title = title
            self.points = points
            self.icon = icon
            self.showsStrikeThrough = showsStrikeThrough
        }
    }

    private let cardSize: CGSize

    init(
        title: String = "SCORING",
        rows: [Row],
        size: CGSize = CGSize(width: 270, height: 128)
    ) {
        precondition(!rows.isEmpty)
        cardSize = size
        super.init()
        buildCard(title: title, rows: rows)
    }

    @available(*, unavailable)
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildCard(title: String, rows: [Row]) {
        let background = SKShapeNode(
            rectOf: cardSize,
            cornerRadius: 15
        )
        background.fillColor = SKColor(
            red: 1.00,
            green: 0.94,
            blue: 0.75,
            alpha: 0.97
        )
        background.strokeColor = SKColor(
            red: 0.47,
            green: 0.20,
            blue: 0.05,
            alpha: 1
        )
        background.lineWidth = 4
        background.zPosition = -1
        addChild(background)

        let header = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        header.text = title
        header.fontSize = 16
        header.fontColor = SKColor(
            red: 0.34,
            green: 0.13,
            blue: 0.04,
            alpha: 1
        )
        header.verticalAlignmentMode = .center
        header.position = CGPoint(x: 0, y: cardSize.height / 2 - 18)
        addChild(header)

        let availableHeight = cardSize.height - 39
        let rowHeight = availableHeight / CGFloat(rows.count)
        let firstRowY = cardSize.height / 2 - 39 - rowHeight / 2

        for (index, row) in rows.enumerated() {
            add(
                row: row,
                atY: firstRowY - CGFloat(index) * rowHeight
            )

            if index < rows.count - 1 {
                let divider = SKShapeNode(
                    rectOf: CGSize(width: cardSize.width - 24, height: 1)
                )
                divider.fillColor = SKColor.brown.withAlphaComponent(0.28)
                divider.strokeColor = .clear
                divider.position = CGPoint(
                    x: 0,
                    y: firstRowY - CGFloat(index) * rowHeight
                        - rowHeight / 2
                )
                addChild(divider)
            }
        }
    }

    private func add(row: Row, atY y: CGFloat) {
        let label = SKLabelNode(fontNamed: "AvenirNext-DemiBold")
        label.text = row.title
        label.fontSize = 14
        label.fontColor = SKColor(
            red: 0.31,
            green: 0.15,
            blue: 0.06,
            alpha: 1
        )
        label.horizontalAlignmentMode = .left
        label.verticalAlignmentMode = .center
        label.position = CGPoint(x: -cardSize.width / 2 + 15, y: y)
        addChild(label)

        let iconContainer = SKNode()
        iconContainer.position = CGPoint(x: 20, y: y)
        row.icon.setScale(0.46)
        iconContainer.addChild(row.icon)

        if row.showsStrikeThrough {
            let strikePath = CGMutablePath()
            strikePath.move(to: CGPoint(x: -31, y: 15))
            strikePath.addLine(to: CGPoint(x: 31, y: -15))
            let strike = SKShapeNode(path: strikePath)
            strike.strokeColor = .systemRed
            strike.lineWidth = 6
            strike.lineCap = .round
            strike.zPosition = 20
            iconContainer.addChild(strike)
        }
        addChild(iconContainer)

        let points = SKLabelNode(fontNamed: "AvenirNext-Heavy")
        points.text = row.points > 0 ? "+\(row.points)" : "\(row.points)"
        points.fontSize = 19
        points.fontColor = row.points >= 0 ? .systemGreen : .systemRed
        points.horizontalAlignmentMode = .right
        points.verticalAlignmentMode = .center
        points.position = CGPoint(x: cardSize.width / 2 - 15, y: y)
        addChild(points)
    }
}
