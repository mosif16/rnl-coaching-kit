import Foundation

/// Represents an active coaching session with a selected item.
public struct CoachingSession: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let libraryItem: CoachableItem
    public let startedAt: Date
    public var lastActivityAt: Date
    public var messageCount: Int
    public var state: SessionState

    public enum SessionState: String, Codable, Hashable, Sendable {
        case preparingEmbeddings
        case ready
        case active
        case paused
        case completed
    }

    public init(item: CoachableItem) {
        self.id = UUID()
        self.libraryItem = item
        self.startedAt = Date()
        self.lastActivityAt = Date()
        self.messageCount = 0
        self.state = .preparingEmbeddings
    }

    public init(
        id: UUID = UUID(),
        libraryItem: CoachableItem,
        startedAt: Date = Date(),
        lastActivityAt: Date = Date(),
        messageCount: Int = 0,
        state: SessionState = .ready
    ) {
        self.id = id
        self.libraryItem = libraryItem
        self.startedAt = startedAt
        self.lastActivityAt = lastActivityAt
        self.messageCount = messageCount
        self.state = state
    }

    public mutating func markReady() {
        state = .ready
        lastActivityAt = Date()
    }

    public mutating func markActive() {
        state = .active
        lastActivityAt = Date()
    }

    public mutating func incrementMessageCount() {
        messageCount += 1
        lastActivityAt = Date()
    }

    public mutating func markCompleted() {
        state = .completed
        lastActivityAt = Date()
    }

    public mutating func markPaused() {
        state = .paused
        lastActivityAt = Date()
    }

    public var durationFormatted: String {
        let duration = lastActivityAt.timeIntervalSince(startedAt)
        let minutes = Int(duration / 60)
        if minutes < 1 {
            return "Just started"
        } else if minutes == 1 {
            return "1 minute"
        } else {
            return "\(minutes) minutes"
        }
    }

    public var isActive: Bool {
        state == .active || state == .ready
    }
}

/// A message in the coaching conversation.
public struct CoachingMessage: Identifiable, Sendable {
    public let id: UUID
    public let role: Role
    public let text: String
    public var citations: [Citation]
    public var suggestedFollowUp: String?
    public let timestamp: Date
    public var quizQuestions: [CoachingQuizQuestion]?
    public var activeQuestionIndex: Int?

    public enum Role: String, Codable, Sendable {
        case user
        case assistant
    }

    public init(
        id: UUID = UUID(),
        role: Role,
        text: String,
        citations: [Citation] = [],
        suggestedFollowUp: String? = nil,
        timestamp: Date = Date(),
        quizQuestions: [CoachingQuizQuestion]? = nil
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.citations = citations
        self.suggestedFollowUp = suggestedFollowUp
        self.timestamp = timestamp
        self.quizQuestions = quizQuestions
        self.activeQuestionIndex = quizQuestions != nil ? 0 : nil
    }

    public var hasInteractiveQuiz: Bool {
        guard let questions = quizQuestions else { return false }
        return !questions.isEmpty
    }

    public var currentQuestion: CoachingQuizQuestion? {
        guard let questions = quizQuestions,
              let index = activeQuestionIndex,
              index < questions.count else { return nil }
        return questions[index]
    }

    public mutating func advanceToNextQuestion() -> Bool {
        guard let questions = quizQuestions,
              let index = activeQuestionIndex else { return false }
        let nextIndex = index + 1
        if nextIndex < questions.count {
            activeQuestionIndex = nextIndex
            return true
        }
        return false
    }

    public mutating func selectAnswer(_ optionIndex: Int) {
        guard let index = activeQuestionIndex,
              var questions = quizQuestions,
              index < questions.count else { return }
        questions[index].selectedIndex = optionIndex
        self.quizQuestions = questions
    }
}

/// A quiz question prepared for interactive coaching.
public struct CoachingQuizQuestion: Identifiable, Sendable {
    public let id: UUID
    public let question: String
    public let options: [String]
    public let correctIndex: Int
    public let explanation: String?
    public var selectedIndex: Int?

    public init(
        id: UUID = UUID(),
        question: String,
        options: [String],
        correctIndex: Int,
        explanation: String? = nil,
        selectedIndex: Int? = nil
    ) {
        self.id = id
        self.question = question
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
        self.selectedIndex = selectedIndex
    }

    public init(from modelQuestion: QuizQuestion) {
        self.id = modelQuestion.id
        self.question = modelQuestion.question
        self.options = modelQuestion.options
        self.correctIndex = modelQuestion.correctAnswerIndex
        self.explanation = modelQuestion.explanation
        self.selectedIndex = nil
    }

    public var isAnswered: Bool { selectedIndex != nil }
    public var isCorrect: Bool { selectedIndex == correctIndex }
}

/// A citation linking a response to source content.
public struct Citation: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let content: String
    public let chunkId: String
    public let documentId: String
    public let score: Double

    public init(
        id: UUID = UUID(),
        content: String,
        chunkId: String,
        documentId: String,
        score: Double
    ) {
        self.id = id
        self.content = content
        self.chunkId = chunkId
        self.documentId = documentId
        self.score = score
    }
}

/// Structured response from a coaching service.
public struct CoachingResponse: Sendable {
    public let message: String
    public let citations: [Citation]
    public let followUp: String?
    public let quizQuestions: [QuizQuestion]?

    public init(
        message: String,
        citations: [Citation] = [],
        followUp: String? = nil,
        quizQuestions: [QuizQuestion]? = nil
    ) {
        self.message = message
        self.citations = citations
        self.followUp = followUp
        self.quizQuestions = quizQuestions
    }
}
