import Foundation

/// Coaching interaction modes that shape AI behavior and retrieval strategy.
public enum CoachingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case explain
    case quiz
    case deepDive
    case summarize
    case connect

    public var id: String { rawValue }

    public func defaultPrompt(for itemTitle: String) -> String {
        switch self {
        case .explain:
            return "Explain the key concepts in \(itemTitle)"
        case .quiz:
            return "Quiz me on the most important topics from this material"
        case .deepDive:
            return "Let's do a deep dive into the core concepts"
        case .summarize:
            return "Give me a concise summary of the main points"
        case .connect:
            return "Help me understand how the concepts connect to each other"
        }
    }

    public var displayName: String {
        switch self {
        case .explain: return "Explain"
        case .quiz: return "Quiz"
        case .deepDive: return "Deep Dive"
        case .summarize: return "Summarize"
        case .connect: return "Connect"
        }
    }

    public var shortDescription: String {
        switch self {
        case .explain:
            return "Step-by-step explanations with grounded examples."
        case .quiz:
            return "Targeted questions to test comprehension."
        case .deepDive:
            return "Detailed exploration of a focused concept."
        case .summarize:
            return "Condensed essentials and key takeaways."
        case .connect:
            return "Relationships between concepts across the material."
        }
    }

    public var retrievalDepth: Int {
        switch self {
        case .explain: return 5
        case .quiz: return 3
        case .deepDive: return 8
        case .summarize: return 6
        case .connect: return 4
        }
    }

    public var minScore: Double {
        switch self {
        case .explain: return 0.30
        case .quiz: return 0.40
        case .deepDive: return 0.25
        case .summarize: return 0.35
        case .connect: return 0.30
        }
    }

    public var coachingStyle: String {
        switch self {
        case .explain:
            return "Socratic - guide through questions and reveal understanding step by step."
        case .quiz:
            return "Examiner - test comprehension with challenging but fair questions."
        case .deepDive:
            return "Expert - provide thorough, nuanced explanations including edge cases."
        case .summarize:
            return "Synthesizer - distill essentials and highlight relationships."
        case .connect:
            return "Integrator - link concepts and build a cohesive mental model."
        }
    }

    public var responseGuidance: String {
        switch self {
        case .explain:
            return "Explain clearly with examples and relevant quoted passages. Keep it focused."
        case .quiz:
            return """
            Generate 2-3 quiz questions to test understanding. Format EXACTLY like this:

            [QUIZ_START]
            Q1: What is the primary function of X?
            A) First option
            B) Second option
            C) Third option
            D) Fourth option
            CORRECT: B
            EXPLANATION: Brief explanation why B is correct.
            [QUIZ_END]

            IMPORTANT:
            - `CORRECT:` must be a single letter (A/B/C/D).
            - Keep each option on its own line.

            Add a brief intro before [QUIZ_START] and a summary after [QUIZ_END].
            """
        case .deepDive:
            return "Explore comprehensively with advanced insights and important nuances."
        case .summarize:
            return "Provide concise bullets with the most important takeaways."
        case .connect:
            return "Show relationships between concepts and reference related sections."
        }
    }
}
