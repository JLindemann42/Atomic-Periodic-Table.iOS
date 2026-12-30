import AtomicCore
import WidgetKit

/// Keeps the widgets up to date with the app, and counts what was answered on them.
@MainActor
struct WidgetSharing {
    let player: Player
    let entitlements: Entitlements
    let learn: LearnStore

    /// How many guides the large widget has room for.
    private static let guides = 3

    /// Counts the answers given on the widgets since the last time.
    func takeAnswers() {
        let last = WidgetStore.snapshot ?? WidgetSnapshot()
        let answers = last.uncounted(WidgetStore.deck)
        guard let counted = answers.map(\.card).max() else { return }
        // First, so that being stopped halfway cannot give the XP twice.
        WidgetStore.snapshot = snapshot(after: last, counted: counted)
        player.update { progress in
            for answer in answers { progress.take(answer) }
        }
        share()
    }

    /// Hands over what the widgets show.
    func share() {
        let last = WidgetStore.snapshot
        let new = snapshot(after: last, counted: last?.counted ?? 0)
        guard new != last else { return }
        WidgetStore.snapshot = new
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func snapshot(after last: WidgetSnapshot?, counted: Int) -> WidgetSnapshot {
        let guides = learn.content.upNext(learn.reading, count: Self.guides).map {
            WidgetSnapshot.Guide(id: $0.id, title: $0.title, minutes: $0.minutes, percent: learn.reading.percent($0))
        }
        return WidgetSnapshot(
            progress: player.progress, tier: entitlements.tier, counted: counted,
            // The guides are first read when Learn is opened.
            guides: learn.content.entries.isEmpty ? last?.guides ?? [] : guides
        )
    }
}
