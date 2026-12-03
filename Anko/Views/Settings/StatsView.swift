import SwiftUI
import SwiftData

/// Pestaña "Progreso": estadísticas calculadas con los registros locales.
struct StatsView: View {
    @Query private var decks: [Deck]
    @Query(sort: \ReviewLog.date) private var logs: [ReviewLog]

    var body: some View {
        let cards = decks.flatMap(\.cards)
        let byState = Dictionary(grouping: cards, by: \.state).mapValues(\.count)
        let last7 = lastDays(7)
        let maxDay = max(1, last7.map(\.count).max() ?? 1)
        let answered = logs.count
        let correct = logs.filter { $0.rating >= Rating.good.rawValue }.count

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    tile("Racha", "\(Stats.streak(logs))", "días 🔥")
                    tile("Hoy", "\(Stats.studiedToday(logs))", "tarjetas")
                    tile("Aciertos", answered == 0 ? "—" : "\(Int(Double(correct) / Double(answered) * 100))%", "Bien / Fácil")
                }

                VStack(alignment: .leading, spacing: 14) {
                    Text("ÚLTIMOS 7 DÍAS").sectionLabelStyle()
                    HStack(alignment: .bottom, spacing: 10) {
                        ForEach(last7, id: \.day) { d in
                            VStack(spacing: 6) {
                                Text("\(d.count)").font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(d.count > 0 ? AnkoColor.primary : AnkoColor.surface4)
                                    .frame(height: max(6, 110 * CGFloat(d.count) / CGFloat(maxDay)))
                                Text(d.label).font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .frame(height: 160, alignment: .bottom)
                }
                .padding(18)
                .ankoCard(AnkoColor.surface2)

                VStack(alignment: .leading, spacing: 12) {
                    Text("ESTADO DE LAS TARJETAS").sectionLabelStyle()
                    stateRow("Nuevas", byState[.new] ?? 0, total: cards.count, color: AnkoColor.primary)
                    stateRow("Aprendiendo", (byState[.learning] ?? 0) + (byState[.relearning] ?? 0), total: cards.count, color: AnkoColor.good)
                    stateRow("En repaso", byState[.review] ?? 0, total: cards.count, color: AnkoColor.hard)
                }
                .padding(18)
                .ankoCard(AnkoColor.surface2)

                Text("\(decks.count) mazos · \(cards.count) tarjetas · \(answered) respuestas registradas")
                    .font(AnkoFont.bodyMedium)
                    .foregroundStyle(AnkoColor.onSurfaceVariant)
                    .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            TopBar(title: "Progreso") { EmptyView() }.background(AnkoColor.background)
        }
        .background(AnkoColor.background.ignoresSafeArea())
    }

    private func tile(_ title: String, _ value: String, _ caption: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(AnkoFont.labelMedium).foregroundStyle(AnkoColor.onSurfaceVariant)
            Text(value).font(AnkoFont.headlineSmall).foregroundStyle(AnkoColor.onSurface).monospacedDigit()
            Text(caption).font(AnkoFont.labelSmall).foregroundStyle(AnkoColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .ankoCard(AnkoColor.surface2, radius: AnkoRadius.medium)
    }

    private func stateRow(_ label: String, _ n: Int, total: Int, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label).font(AnkoFont.bodyMedium).foregroundStyle(AnkoColor.onSurface)
                Spacer()
                Text("\(n)").font(AnkoFont.labelLarge).monospacedDigit().foregroundStyle(AnkoColor.onSurfaceVariant)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(AnkoColor.surface4)
                    Capsule().fill(color).frame(width: total == 0 ? 0 : g.size.width * CGFloat(n) / CGFloat(total))
                }
            }
            .frame(height: 6)
        }
    }

    private func lastDays(_ n: Int) -> [(day: Date, label: String, count: Int)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: .now)
        let f = DateFormatter()
        f.locale = Locale(identifier: "es_MX")
        f.dateFormat = "EEEEE"
        let grouped = Dictionary(grouping: logs, by: { cal.startOfDay(for: $0.date) }).mapValues(\.count)
        return (0..<n).reversed().map { i in
            let d = cal.date(byAdding: .day, value: -i, to: today)!
            return (d, f.string(from: d).uppercased(), grouped[d] ?? 0)
        }
    }
}
