import AtomicCore
import SwiftUI

/// Every subject's guides, or one subject's or topic's by level.
struct GuidesSection: View {
    @Binding var shelf: LearnShelf?
    @Environment(LearnStore.self) private var store

    private var selection: SubjectBand.Selection {
        switch shelf {
        case nil: .everything
        case .subject(let subject): .subject(subject)
        case .topic: .none
        }
    }

    var body: some View {
        SubjectBand(selection: selection) { subject in shelf = subject.map(LearnShelf.subject) }
        ContentStatus(isEmpty: store.content.guides.isEmpty)
        switch shelf {
        case nil: everything
        case .subject(let subject): levels(subject.title, store.content.guidesByLevel(subject))
        case .topic(let topic): levels(topic, store.content.guidesByLevel(topic: topic))
        }
    }

    @ViewBuilder private var everything: some View {
        if let entry = store.reading.inProgress(in: store.content) {
            ShelfHeading(title: L("continue_learning"))
            ContinueCard(entry: entry)
        }
        ForEach(LearnSubject.allCases) { subject in
            if let level = store.content.currentLevel(subject, store.reading) {
                ShelfHeading(title: subject.title) { shelf = .subject(subject) }
                LevelHeading(level: level)
                CoverShelf(entries: level.guides)
            }
        }
    }

    @ViewBuilder private func levels(_ title: String, _ levels: [GuideLevel]) -> some View {
        HStack(spacing: 12) {
            Button { shelf = nil } label: { Icon("ic_arrow_back_whit") }
                .buttonStyle(.plain)
                .accessibilityLabel(L("learn_everything"))
            VStack(alignment: .leading) {
                Text(title).font(.title.bold()).accessibilityAddTraits(.isHeader)
                Text(plural("learn_guide_count", levels.reduce(0) { $0 + $1.guides.count }))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        ForEach(levels, id: \.level) { level in
            LevelHeading(level: level)
            CoverGrid(entries: level.guides)
        }
    }
}

private struct LevelHeading: View {
    let level: GuideLevel
    @Environment(LearnStore.self) private var store

    var body: some View {
        HStack {
            Text(level.level?.title ?? L("learn_level_none")).font(.headline)
            Spacer()
            Text(L("learn_level_read", level.guides.filter { store.reading.isFinished($0.id) }.count, level.guides.count))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }
}

/// The guide that has been left unfinished.
private struct ContinueCard: View {
    let entry: LearnEntry
    @Environment(LearnStore.self) private var store

    var body: some View {
        let percent = store.reading.percent(entry)
        NavigationLink(value: Route.entry(entry.id)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    Icon(entry.subject?.icon ?? "ic_learn", size: 28).foregroundStyle(Color.accentColor)
                    VStack(alignment: .leading) {
                        Text(entry.title).font(.headline)
                        if let subject = entry.subject {
                            Text(subject.title).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    Icon("ic_continue").foregroundStyle(Color.accentColor)
                }
                Text(L("learn_percent_completed", percent)).font(.caption).foregroundStyle(.secondary)
                ProgressLine(share: Double(percent) / 100)
            }
            .learnCard()
        }
        .buttonStyle(.plain)
    }
}
