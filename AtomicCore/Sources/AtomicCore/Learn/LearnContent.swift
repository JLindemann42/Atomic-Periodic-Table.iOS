import Foundation

/// The guides of one level, or of none when `level` is nil.
public struct GuideLevel: Equatable, Sendable {
    public let level: LearnLevel?
    public let guides: [LearnEntry]
}

/// How far through some guides the reader is.
public struct GuideProgress: Equatable, Sendable {
    public let finished: Int
    public let total: Int
    /// Across them all, with those part read. It only reaches 100 once all are finished.
    public let percent: Int

    /// By the share of guides finished; the headline of Learn follows it.
    public enum Journey: Sendable { case new, started, quarter, half, most, all }

    public var journey: Journey {
        if finished == 0 { return .new }
        if finished >= total { return .all }
        if finished * 4 >= total * 3 { return .most }
        if finished * 2 >= total { return .half }
        return finished * 4 >= total ? .quarter : .started
    }
}

/// Everything the Learn tab offers, newest first as the homepage lists it.
public struct LearnContent: Sendable {
    public let entries: [LearnEntry]
    public let guides: [LearnEntry]
    public let articles: [LearnEntry]
    /// The topics that have a guide.
    public let topics: [String]
    private let numbers: [String: Int]

    public init(_ entries: [LearnEntry]) {
        self.entries = entries
        guides = entries.filter(\.isGuide)
        articles = entries.filter { !$0.isGuide }
        var seen = Set<String>()
        topics = guides.compactMap(\.topic).filter { seen.insert($0).inserted }
        numbers = Dictionary(guides.compactMap { guide in guide.seriesNumber.map { (guide.id, $0) } }) { first, _ in first }
    }

    public func entry(_ id: String) -> LearnEntry? { entries.first { $0.id == id } }

    public func guides(of subject: LearnSubject) -> [LearnEntry] { guides.filter { $0.subject == subject } }

    // MARK: Progress

    public func progress(_ reading: LearnProgress) -> GuideProgress { progress(guides, reading) }

    public func progress(of subject: LearnSubject, _ reading: LearnProgress) -> GuideProgress {
        progress(guides(of: subject), reading)
    }

    /// Of the guides without a level when `level` is nil.
    public func progress(of level: LearnLevel?, _ reading: LearnProgress) -> GuideProgress {
        progress(guides.filter { $0.level == level }, reading)
    }

    private func progress(_ guides: [LearnEntry], _ reading: LearnProgress) -> GuideProgress {
        let percents = guides.map(reading.percent)
        return GuideProgress(
            finished: percents.filter { $0 == 100 }.count, total: guides.count,
            percent: guides.isEmpty ? 0 : percents.reduce(0, +) / guides.count
        )
    }

    // MARK: Order

    /// Easiest level first and guides without one last. Within a level a series reads in the order it was published,
    /// and guides published together go by the number they give themselves.
    public func guidesByLevel(_ subject: LearnSubject) -> [GuideLevel] { byLevel(guides(of: subject)) }

    public func guidesByLevel(topic: String) -> [GuideLevel] { byLevel(guides.filter { $0.topic == topic }) }

    private func byLevel(_ guides: [LearnEntry]) -> [GuideLevel] {
        let ordered = guides.enumerated().sorted { a, b in
            func key(_ item: (offset: Int, element: LearnEntry)) -> (Date, Int, Int) {
                (item.element.published ?? .distantFuture, numbers[item.element.id] ?? .max, item.offset)
            }
            return key(a) < key(b)
        }.map(\.element)
        return (LearnLevel.allCases + [nil]).compactMap { level in
            let guides = ordered.filter { $0.level == level }
            return guides.isEmpty ? nil : GuideLevel(level: level, guides: guides)
        }
    }

    /// The subject to go on with: that of the guide being read, or read last, and once all of it is read the next one
    /// that is not. Nil when every guide is read.
    public func currentSubject(_ reading: LearnProgress) -> LearnSubject? {
        let opened = guides
            .compactMap { guide in reading.states[guide.id].map { (guide, $0) } }
            .sorted { $0.1.opened > $1.1.opened }
        let last = (opened.first { !$0.1.isFinished } ?? opened.first)?.0.subject
        let subjects = LearnSubject.allCases
        let start = last.flatMap { subjects.firstIndex(of: $0) } ?? 0
        return (subjects[start...] + subjects[..<start]).first { subject in
            guides(of: subject).contains { !reading.isFinished($0.id) }
        }
    }

    /// The subjects in the order of the band on All: from the one to go on with, which is `current`, and round. Those
    /// without a guide come last.
    public func bandOrder(from current: LearnSubject?) -> [LearnSubject] {
        let subjects = LearnSubject.allCases
        let start = current.flatMap { subjects.firstIndex(of: $0) } ?? 0
        let order = subjects[start...] + subjects[..<start]
        return order.filter { !guides(of: $0).isEmpty } + order.filter { guides(of: $0).isEmpty }
    }

    /// What to read next of a subject: its guides from the easiest level on, those not read first.
    public func shelf(_ subject: LearnSubject, count: Int, _ reading: LearnProgress) -> [LearnEntry] {
        Array(unreadFirst(guidesByLevel(subject).flatMap(\.guides), reading).prefix(count))
    }

    /// What to read next: the guide left unfinished and what comes after it in its subject, or once every guide is read the
    /// articles.
    public func upNext(_ reading: LearnProgress, count: Int) -> [LearnEntry] {
        let started = reading.inProgress(in: self)
        guard let subject = started?.subject ?? currentSubject(reading) else {
            return Array(unreadFirst(articles, reading).prefix(count))
        }
        let unread = shelf(subject, count: guides.count, reading).filter { !reading.isFinished($0.id) && $0.id != started?.id }
        return Array(([started].compactMap { $0 } + unread).prefix(count))
    }

    /// The easiest level of a subject with something left to read, or the first once all is read.
    public func currentLevel(_ subject: LearnSubject, _ reading: LearnProgress) -> GuideLevel? {
        let levels = guidesByLevel(subject)
        let level = levels.first { $0.guides.contains { !reading.isFinished($0.id) } } ?? levels.first
        return level.map { GuideLevel(level: $0.level, guides: unreadFirst($0.guides, reading)) }
    }

    private func unreadFirst(_ guides: [LearnEntry], _ reading: LearnProgress) -> [LearnEntry] {
        guides.filter { !reading.isFinished($0.id) } + guides.filter { reading.isFinished($0.id) }
    }

    // MARK: Search

    /// The entries that match every word, in their title, subject, topic or level.
    public func search(_ query: String) -> [LearnEntry] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return [] }
        return entries.filter { entry in
            let text = [entry.title, entry.subject?.rawValue, entry.topic, entry.level?.rawValue]
                .compactMap { $0 }.joined(separator: " ").lowercased()
            return words.allSatisfy { text.contains($0) }
        }
    }
}

/// How far each entry has been read.
public struct LearnProgress: Codable, Equatable, Sendable {
    public struct State: Codable, Equatable, Sendable {
        /// The section being read.
        public var section: Int
        /// Whether the end has ever been reached.
        public var isFinished: Bool
        public var opened: Date

        public init(section: Int, isFinished: Bool, opened: Date) {
            self.section = section
            self.isFinished = isFinished
            self.opened = opened
        }
    }

    public private(set) var states: [String: State]

    public init(states: [String: State] = [:]) { self.states = states }

    public func isFinished(_ id: String) -> Bool { states[id]?.isFinished == true }

    /// The section to open an entry at.
    public func section(_ id: String) -> Int { states[id]?.section ?? 0 }

    public mutating func open(_ id: String, section: Int, at date: Date = .now) {
        states[id] = State(section: section, isFinished: isFinished(id), opened: date)
    }

    /// The end was reached. Opening the entry again starts from the top.
    public mutating func finish(_ id: String, at date: Date = .now) {
        states[id] = State(section: 0, isFinished: true, opened: date)
    }

    /// The share of an entry that is behind the reader, 0 to 100, without the section being read.
    public func percent(_ entry: LearnEntry) -> Int {
        if isFinished(entry.id) { return 100 }
        return entry.sections.isEmpty ? 0 : min(section(entry.id), entry.sections.count) * 100 / entry.sections.count
    }

    /// The guide to pick up again: the one opened last that is not finished.
    public func inProgress(in content: LearnContent) -> LearnEntry? {
        content.guides
            .compactMap { guide in states[guide.id].map { (guide, $0) } }
            .filter { !$0.1.isFinished }
            .max { $0.1.opened < $1.1.opened }?.0
    }
}

// The extension is here because only this file can set what it takes over.
extension LearnProgress {
    public mutating func take(_ merged: AccountData) {
        for (id, entry) in merged.reading {
            // Something opened during the sync stays where the reader is.
            if let mine = states[id], mine.opened.milliseconds > entry.opened { continue }
            states[id] = State(section: entry.section, isFinished: entry.isFinished, opened: Date(milliseconds: entry.opened))
        }
    }
}
