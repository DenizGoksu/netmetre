import SwiftUI
import Charts
import NetmetreCore

/// Son denemelerin net çubukları. Son deneme renkli, öncekiler gri; her çubuğun üstünde net yazar.
struct NetBars: View {
    struct Item: Identifiable {
        let id: Int
        let label: String
        let value: Double
    }

    let items: [Item]
    var color: Color = Theme.pink
    var height: CGFloat = 130

    /// Denemelerin son altısı; `value` denemenin gösterilecek neti.
    init<A: ScoredAttempt>(attempts: [A], color: Color = Theme.pink, height: CGFloat = 130, value: (A) -> Double?) {
        let recent = attempts.suffix(6)
        items = recent.enumerated().compactMap { i, a in value(a).map { Item(id: i, label: ShortDate.string(a.date), value: $0) } }
        self.color = color
        self.height = height
    }

    var body: some View {
        Chart(items) { item in
            BarMark(x: .value("Deneme", String(item.id)), y: .value("Net", item.value), width: .ratio(0.62))
                .foregroundStyle(item.id == items.last?.id ? color : Theme.barMuted)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .annotation(position: item.value >= 0 ? .top : .bottom, spacing: 4) {
                    Text(NetFormat.string(item.value))
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(Theme.ink)
                }
        }
        .chartXAxis {
            AxisMarks { value in
                AxisValueLabel {
                    if let id = value.as(String.self).flatMap(Int.init), let item = items.first(where: { $0.id == id }) {
                        Text(item.label).font(.system(size: 11)).foregroundStyle(Theme.muted)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Net grafiği: " + items.map { "\($0.label) \(NetFormat.string($0.value))" }.joined(separator: ", "))
    }
}
