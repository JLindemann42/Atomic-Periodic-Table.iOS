import AtomicCore
import SwiftUI

extension LearnSubject {
    var title: String {
        switch self {
        case .introduction: L("learn_subject_introduction")
        case .chemistry: L("learn_subject_chemistry")
        case .physics: L("learn_subject_physics")
        case .mathematics: L("learn_subject_mathematics")
        case .biology: L("learn_subject_biology")
        case .water: L("learn_subject_water")
        }
    }

    var icon: String {
        switch self {
        case .introduction: "ic_learn"
        case .chemistry: "ic_chemistry"
        case .physics: "ic_physics"
        case .mathematics: "ic_math"
        case .biology: "ic_biology"
        case .water: "ic_water"
        }
    }
}

extension LearnLevel {
    var title: String {
        switch self {
        case .beginner: L("learn_level_beginner")
        case .intermediate: L("learn_level_intermediate")
        case .advanced: L("learn_level_advanced")
        }
    }
}

extension LearnEntry {
    var kindTitle: String { L(isGuide ? "learn_kind_guide" : "learn_kind_article") }

    /// The day an article was published.
    var day: String { published?.formatted(date: .abbreviated, time: .omitted) ?? "" }

    /// "Guide · Beginner · 5 min read", and an article with its day.
    var caption: String {
        let what = isGuide ? [kindTitle, level?.title].compactMap { $0 }.joined(separator: " · ") : day
        return L("learn_entry_meta", what, minutes)
    }

    /// The colour of the header, as on the website: by subject.
    var tint: LearnTint {
        guard isGuide else { return .violet }
        return switch subject {
        case .mathematics: .blue
        case .physics: .red
        case .biology: .green
        case .water: .cyan
        default: .mint
        }
    }
}

/// The website's colours for Learn. They are mixed into the surface, so that text reads on them in light and dark.
enum LearnTint: UInt32 {
    case mint = 0x7FE0C0, blue = 0x86B8F0, red = 0xEA9184, green = 0x74DC9C, violet = 0xA3A8EE, peach = 0xF4A58A
    case cyan = 0x5AC8F5

    /// Those a topic can have.
    private static let topics: [LearnTint] = [.mint, .blue, .red, .green, .violet, .peach]

    var colour: Color {
        Color(platform: .onCard { card, _ in
            card.mixed(with: PlatformColor(rgb: rawValue), share: self == .peach ? 0.38 : 0.32)
        })
    }

    /// Always the same one for the same text.
    static func of(_ text: String) -> LearnTint {
        topics[text.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } % topics.count]
    }
}

extension View {
    /// One of Learn's cards.
    func learnCard(_ colour: Color = Color(platform: .secondarySystemGroupedBackground), padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(colour, in: .rect(cornerRadius: 20))
    }
}

/// How much of something is done.
struct ProgressLine: View {
    let share: Double

    var body: some View {
        Capsule().fill(.quaternary).overlay(alignment: .leading) {
            GeometryReader { space in
                Capsule().fill(Color.accentColor).frame(width: space.size.width * min(max(share, 0), 1))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// The same as a ring, around what `label` shows.
struct ProgressRing<Label: View>: View {
    let share: Double
    var size: CGFloat = 72
    @ViewBuilder let label: () -> Label

    var body: some View {
        ZStack {
            Circle().stroke(.quaternary, lineWidth: 7)
            Circle()
                .trim(from: 0, to: min(max(share, 0), 1))
                .stroke(Color.accentColor, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            label()
        }
        .padding(4)
        .frame(width: size, height: size)
    }
}

/// A picture from the homepage, no larger than it is shown. `placeholder` stands in until it is there.
struct LearnPicture<Placeholder: View>: View {
    let url: URL?
    let width: Int
    @ViewBuilder let placeholder: () -> Placeholder

    var body: some View {
        WebPicture(url: url.map { WordPressPosts.thumbnail($0, width: width) }) { phase in
            if let image = phase.image { image.resizable().scaledToFill() } else { placeholder() }
        }
        .accessibilityHidden(true)
    }
}
