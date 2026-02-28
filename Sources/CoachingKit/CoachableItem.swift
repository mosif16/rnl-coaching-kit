import Foundation

/// Represents a library item that can be used for coaching.
public enum CoachableItem: Identifiable, Codable, Hashable, Sendable {
    case flashcardDeck(id: UUID, title: String)
    case quiz(id: UUID, title: String)
    case aiNotes(id: UUID, title: String)
    case slideDeck(id: UUID, title: String)
    case recording(path: String, title: String)

    public var id: String {
        switch self {
        case .flashcardDeck(let id, _):
            return "flashcard_\(id.uuidString)"
        case .quiz(let id, _):
            return "quiz_\(id.uuidString)"
        case .aiNotes(let id, _):
            return "ainotes_\(id.uuidString)"
        case .slideDeck(let id, _):
            return "slidedeck_\(id.uuidString)"
        case .recording(let path, _):
            return "recording_\(Self.stableHash(path))"
        }
    }

    public var title: String {
        switch self {
        case .flashcardDeck(_, let title),
             .quiz(_, let title),
             .aiNotes(_, let title),
             .slideDeck(_, let title),
             .recording(_, let title):
            return title
        }
    }

    public var contentType: ContentType {
        switch self {
        case .flashcardDeck:
            return .flashcards
        case .quiz:
            return .quiz
        case .aiNotes:
            return .notes
        case .slideDeck:
            return .slides
        case .recording:
            return .recording
        }
    }

    /// Maps this item to a stable document identifier used by RAG-backed retrieval stores.
    public var ragDocumentID: String {
        switch self {
        case .flashcardDeck(let id, _):
            return "flashcard_deck_\(id.uuidString)"
        case .quiz(let id, _):
            return "quiz_\(id.uuidString)"
        case .aiNotes(let id, _):
            return "ainote_\(id.uuidString)"
        case .slideDeck(let id, _):
            return "slide_deck_\(id.uuidString)"
        case .recording(let path, _):
            return "transcript_\(Self.stableHash(path))"
        }
    }

    /// String key that host apps can map to their own source-type types.
    public var sourceTypeKey: String {
        switch self {
        case .flashcardDeck: return "flashcard"
        case .quiz: return "quiz"
        case .aiNotes: return "ai_note"
        case .slideDeck: return "slide_deck"
        case .recording: return "transcript"
        }
    }

    public enum ContentType: String, Codable, CaseIterable, Sendable {
        case flashcards
        case quiz
        case notes
        case slides
        case recording

        public var displayName: String {
            switch self {
            case .flashcards:
                return "Flashcards"
            case .quiz:
                return "Quiz"
            case .notes:
                return "Notes"
            case .slides:
                return "Slides"
            case .recording:
                return "Recording"
            }
        }

        public var pluralName: String {
            switch self {
            case .flashcards:
                return "Flashcards"
            case .quiz:
                return "Quizzes"
            case .notes:
                return "Notes"
            case .slides:
                return "Slides"
            case .recording:
                return "Recordings"
            }
        }
    }
}

extension CoachableItem {
    private enum CodingKeys: String, CodingKey {
        case type
        case id
        case title
        case path
    }

    private enum ItemType: String, Codable {
        case flashcardDeck
        case quiz
        case aiNotes
        case slideDeck
        case recording
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(ItemType.self, forKey: .type)

        switch type {
        case .flashcardDeck:
            self = .flashcardDeck(
                id: try container.decode(UUID.self, forKey: .id),
                title: try container.decode(String.self, forKey: .title)
            )
        case .quiz:
            self = .quiz(
                id: try container.decode(UUID.self, forKey: .id),
                title: try container.decode(String.self, forKey: .title)
            )
        case .aiNotes:
            self = .aiNotes(
                id: try container.decode(UUID.self, forKey: .id),
                title: try container.decode(String.self, forKey: .title)
            )
        case .slideDeck:
            self = .slideDeck(
                id: try container.decode(UUID.self, forKey: .id),
                title: try container.decode(String.self, forKey: .title)
            )
        case .recording:
            self = .recording(
                path: try container.decode(String.self, forKey: .path),
                title: try container.decode(String.self, forKey: .title)
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case .flashcardDeck(let id, let title):
            try container.encode(ItemType.flashcardDeck, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(title, forKey: .title)
        case .quiz(let id, let title):
            try container.encode(ItemType.quiz, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(title, forKey: .title)
        case .aiNotes(let id, let title):
            try container.encode(ItemType.aiNotes, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(title, forKey: .title)
        case .slideDeck(let id, let title):
            try container.encode(ItemType.slideDeck, forKey: .type)
            try container.encode(id, forKey: .id)
            try container.encode(title, forKey: .title)
        case .recording(let path, let title):
            try container.encode(ItemType.recording, forKey: .type)
            try container.encode(path, forKey: .path)
            try container.encode(title, forKey: .title)
        }
    }

    // FNV-1a 64-bit for stable, deterministic path hashing.
    private static func stableHash(_ value: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100000001b3
        }
        return String(format: "%016llx", hash)
    }
}
