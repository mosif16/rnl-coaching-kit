import XCTest
@testable import CoachingKit

final class CoachingPromptBuilderTests: XCTestCase {
    func testBuildIncludesContextHistoryAndMode() {
        let ragContext = RAGRetrievalResult(
            context: "[[1]] Source:\nFractions compare parts of a whole.",
            citations: [
                Citation(
                    content: "Fractions compare parts of a whole.",
                    chunkId: "chunk-1",
                    documentId: "doc-1",
                    score: 0.91
                )
            ]
        )

        let learning = LearningContext(
            strugglingTopics: ["fractions", "decimals"],
            masteredTopics: ["addition"],
            recentMistakes: ["Forgot to simplify answers"],
            gamePerformance: GamePerformanceContext(
                gameStrugglingTopics: ["fractions"],
                averageResponseTimes: ["Quick Pick": 3.4],
                recentGameSessions: ["Quick Pick: 70% accuracy"],
                suggestedGames: ["Quick Pick"]
            )
        )

        let prompt = CoachingPromptBuilder.build(
            mode: .quiz,
            userMessage: "Can you test me?",
            ragContext: ragContext,
            learningHistory: learning,
            itemTitle: "Fraction Basics"
        )

        XCTAssertTrue(prompt.systemPrompt.contains("Fraction Basics"))
        XCTAssertTrue(prompt.systemPrompt.contains("COACHING STYLE"))
        XCTAssertTrue(prompt.userPrompt.contains("RETRIEVED CONTEXT FROM STUDY MATERIAL"))
        XCTAssertTrue(prompt.userPrompt.contains("LEARNING HISTORY"))
        XCTAssertTrue(prompt.userPrompt.contains("GAME PERFORMANCE INSIGHTS"))
        XCTAssertTrue(prompt.userPrompt.contains("COACHING MODE: Quiz"))
        XCTAssertTrue(prompt.userPrompt.contains("Can you test me?"))
    }

    func testBuildUsesNoContextNoteWhenContextIsEmpty() {
        let prompt = CoachingPromptBuilder.build(
            mode: .explain,
            userMessage: "Help me",
            ragContext: .empty,
            learningHistory: .empty,
            itemTitle: "Atoms"
        )

        XCTAssertTrue(prompt.userPrompt.contains("NOTE: No specific context was retrieved"))
        XCTAssertFalse(prompt.userPrompt.contains("LEARNING HISTORY"))
    }

    func testFormatContextAppliesBudgetAndCreatesMatchingCitations() {
        let results = [
            CoachingSearchResult(
                title: "A",
                content: "AAAAA",
                chunkID: "c1",
                documentID: "d1",
                score: 0.8
            ),
            CoachingSearchResult(
                title: "B",
                content: String(repeating: "B", count: 200),
                chunkID: "c2",
                documentID: "d2",
                score: 0.7
            )
        ]

        let formatted = CoachingPromptBuilder.formatContext(from: results, maxChars: 40)

        XCTAssertTrue(formatted.context.contains("[[1]] A:"))
        XCTAssertFalse(formatted.context.contains("[[2]] B:"))
        XCTAssertEqual(formatted.citations.count, 1)
        XCTAssertEqual(formatted.citations.first?.chunkId, "c1")
    }

    func testWelcomeMessageWithGameRecommendationsAddsTip() {
        let item = CoachableItem.quiz(id: UUID(), title: "Math Quiz")
        let gameContext = GamePerformanceContext(
            gameStrugglingTopics: ["algebra"],
            averageResponseTimes: [:],
            recentGameSessions: ["Quick Pick: 65%"],
            suggestedGames: ["Quick Pick", "Memory Match"]
        )

        let message = CoachingPromptBuilder.welcomeMessageWithGameRecommendations(
            for: item,
            chunkCount: 12,
            gameContext: gameContext
        )

        XCTAssertTrue(message.contains("Ready to coach you on \"Math Quiz\""))
        XCTAssertTrue(message.contains("Practice Tip"))
        XCTAssertTrue(message.contains("Quick Pick"))
    }
}
