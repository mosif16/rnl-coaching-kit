import Foundation

/// Builds RAG-aware coaching prompts.
public enum CoachingPromptBuilder {
    public struct CoachingPrompt: Sendable {
        public let systemPrompt: String
        public let userPrompt: String

        public init(systemPrompt: String, userPrompt: String) {
            self.systemPrompt = systemPrompt
            self.userPrompt = userPrompt
        }
    }

    public static func build(
        mode: CoachingMode,
        userMessage: String,
        ragContext: RAGRetrievalResult,
        learningHistory: LearningContext,
        itemTitle: String
    ) -> CoachingPrompt {
        let systemPrompt = buildSystemPrompt(mode: mode, itemTitle: itemTitle)
        let userPrompt = buildUserPrompt(
            userMessage: userMessage,
            ragContext: ragContext,
            learningHistory: learningHistory,
            mode: mode
        )
        return CoachingPrompt(systemPrompt: systemPrompt, userPrompt: userPrompt)
    }

    public static func welcomeMessage(for item: CoachableItem, chunkCount: Int) -> String {
        let typeDescription: String
        switch item.contentType {
        case .flashcards:
            typeDescription = "flashcard deck"
        case .quiz:
            typeDescription = "quiz"
        case .notes:
            typeDescription = "notes"
        case .slides:
            typeDescription = "slide deck"
        case .recording:
            typeDescription = "recording"
        }

        return """
        Ready to coach you on "\(item.title)"!

        I've indexed this \(typeDescription) (\(chunkCount) knowledge chunks) and can help you:
        - Explain concepts in depth with examples
        - Quiz your understanding with targeted questions
        - Deep dive into specific topics
        - Summarize key takeaways
        - Connect ideas across the material

        What would you like to explore?
        """
    }

    public static func welcomeMessageWithGameRecommendations(
        for item: CoachableItem,
        chunkCount: Int,
        gameContext: GamePerformanceContext
    ) -> String {
        var message = welcomeMessage(for: item, chunkCount: chunkCount)

        if !gameContext.suggestedGames.isEmpty {
            message += "\n\nPractice Tip: Based on your learning history, try these games:\n"
            for game in gameContext.suggestedGames.prefix(2) {
                let description = gameDescriptions[game] ?? "Practice and reinforce your knowledge"
                message += "- \(game): \(description)\n"
            }
        }

        return message
    }

    /// Formats retrieval results into citation-annotated context text.
    public static func formatContext(from results: [CoachingSearchResult], maxChars: Int = 2000) -> RAGRetrievalResult {
        guard !results.isEmpty else { return .empty }

        var contextParts: [String] = []
        var citations: [Citation] = []
        var totalChars = 0

        for (index, result) in results.enumerated() {
            let sourceLabel = result.title ?? "Source \(index + 1)"
            let chunkText = "[[\(index + 1)]] \(sourceLabel):\n\(result.content)"

            if totalChars + chunkText.count > maxChars && !contextParts.isEmpty {
                break
            }

            contextParts.append(chunkText)
            totalChars += chunkText.count
            citations.append(
                Citation(
                    content: result.content,
                    chunkId: result.chunkID,
                    documentId: result.documentID,
                    score: result.score
                )
            )
        }

        return RAGRetrievalResult(
            context: contextParts.joined(separator: "\n\n"),
            citations: citations
        )
    }
}

public struct RAGRetrievalResult: Sendable {
    public let context: String
    public let citations: [Citation]

    public init(context: String, citations: [Citation]) {
        self.context = context
        self.citations = citations
    }

    public static let empty = RAGRetrievalResult(context: "", citations: [])
}

public struct LearningContext: Sendable {
    public let strugglingTopics: [String]
    public let masteredTopics: [String]
    public let recentMistakes: [String]
    public let gamePerformance: GamePerformanceContext

    public init(
        strugglingTopics: [String],
        masteredTopics: [String],
        recentMistakes: [String],
        gamePerformance: GamePerformanceContext
    ) {
        self.strugglingTopics = strugglingTopics
        self.masteredTopics = masteredTopics
        self.recentMistakes = recentMistakes
        self.gamePerformance = gamePerformance
    }

    public var isEmpty: Bool {
        strugglingTopics.isEmpty
            && masteredTopics.isEmpty
            && recentMistakes.isEmpty
            && gamePerformance.isEmpty
    }

    public static let empty = LearningContext(
        strugglingTopics: [],
        masteredTopics: [],
        recentMistakes: [],
        gamePerformance: .empty
    )
}

public struct GamePerformanceContext: Sendable {
    public let gameStrugglingTopics: [String]
    public let averageResponseTimes: [String: Double]
    public let recentGameSessions: [String]
    public let suggestedGames: [String]

    public init(
        gameStrugglingTopics: [String],
        averageResponseTimes: [String: Double],
        recentGameSessions: [String],
        suggestedGames: [String]
    ) {
        self.gameStrugglingTopics = gameStrugglingTopics
        self.averageResponseTimes = averageResponseTimes
        self.recentGameSessions = recentGameSessions
        self.suggestedGames = suggestedGames
    }

    public var isEmpty: Bool {
        gameStrugglingTopics.isEmpty && recentGameSessions.isEmpty
    }

    public static let empty = GamePerformanceContext(
        gameStrugglingTopics: [],
        averageResponseTimes: [:],
        recentGameSessions: [],
        suggestedGames: []
    )
}

/// Result shape for host adapters to pass retrieval chunks into prompt formatting.
public struct CoachingSearchResult: Sendable {
    public let title: String?
    public let content: String
    public let chunkID: String
    public let documentID: String
    public let score: Double

    public init(
        title: String?,
        content: String,
        chunkID: String,
        documentID: String,
        score: Double
    ) {
        self.title = title
        self.content = content
        self.chunkID = chunkID
        self.documentID = documentID
        self.score = score
    }
}

extension CoachingPromptBuilder {
    private static func buildSystemPrompt(mode: CoachingMode, itemTitle: String) -> String {
        """
        You are an expert coach helping a student master: "\(itemTitle)"

        COACHING STYLE: \(mode.coachingStyle)

        RULES:
        - Ground all responses in the retrieved context below
        - Quote specific passages when explaining concepts
        - If context does not cover a topic, acknowledge the gap honestly
        - Use learning history to personalize difficulty when available
        - Use game performance insights to recommend practice when appropriate
        - Be encouraging but rigorous and actionable

        \(mode.responseGuidance)
        """
    }

    private static func buildUserPrompt(
        userMessage: String,
        ragContext: RAGRetrievalResult,
        learningHistory: LearningContext,
        mode: CoachingMode
    ) -> String {
        var prompt = ""

        if !ragContext.context.isEmpty {
            prompt += "RETRIEVED CONTEXT FROM STUDY MATERIAL:\n"
            prompt += ragContext.context
            prompt += "\n\n"
        } else {
            prompt += "NOTE: No specific context was retrieved for this query.\n\n"
        }

        if !learningHistory.isEmpty {
            prompt += "LEARNING HISTORY:\n"
            if !learningHistory.strugglingTopics.isEmpty {
                prompt += "Areas needing reinforcement: \(learningHistory.strugglingTopics.joined(separator: ", "))\n"
            }
            if !learningHistory.masteredTopics.isEmpty {
                prompt += "Mastered areas: \(learningHistory.masteredTopics.joined(separator: ", "))\n"
            }
            if !learningHistory.recentMistakes.isEmpty {
                prompt += "Recent mistakes to address: \(learningHistory.recentMistakes.prefix(3).joined(separator: "; "))\n"
            }

            let game = learningHistory.gamePerformance
            if !game.isEmpty {
                prompt += "\nGAME PERFORMANCE INSIGHTS:\n"
                if !game.gameStrugglingTopics.isEmpty {
                    prompt += "Topics missed in games: \(game.gameStrugglingTopics.prefix(5).joined(separator: ", "))\n"
                }
                if !game.recentGameSessions.isEmpty {
                    prompt += "Recent game performance: \(game.recentGameSessions.prefix(3).joined(separator: "; "))\n"
                }
                if !game.suggestedGames.isEmpty {
                    prompt += "Suggested practice games: \(game.suggestedGames.joined(separator: ", "))\n"
                }
            }

            prompt += "\n"
        }

        prompt += "COACHING MODE: \(mode.displayName)\n\n"
        prompt += "STUDENT'S MESSAGE:\n\(userMessage)"

        return prompt
    }

    private static let gameDescriptions: [String: String] = [
        "Memory Match": "Great for memorizing key facts and definitions",
        "Quick Pick": "Build rapid recall with timed multiple choice",
        "Word Scramble": "Master vocabulary and terminology",
        "Link Rush": "Practice connecting related concepts together",
        "Truth or Bluff": "Sharpen critical thinking about facts",
        "Arcade Academy": "All-around practice with your study material"
    ]
}
