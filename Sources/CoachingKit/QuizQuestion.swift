import Foundation

public struct QuizQuestion: Codable, Identifiable, Equatable, Hashable, Sendable {
    public var id: UUID = UUID()
    public var question: String
    public var options: [String]
    public var correctAnswerIndex: Int
    public var explanation: String?

    public init(
        question: String,
        options: [String],
        correctAnswerIndex: Int,
        explanation: String? = nil
    ) {
        self.question = question
        self.options = options
        self.correctAnswerIndex = correctAnswerIndex
        self.explanation = explanation
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let idString = try? container.decode(String.self, forKey: .id),
           let parsed = UUID(uuidString: idString) {
            self.id = parsed
        } else if let parsed = try? container.decode(UUID.self, forKey: .id) {
            self.id = parsed
        } else {
            self.id = UUID()
        }

        self.question = try container.decode(String.self, forKey: .question)
        self.options = try container.decode([String].self, forKey: .options)
        self.correctAnswerIndex = try container.decode(Int.self, forKey: .correctAnswerIndex)
        self.explanation = try container.decodeIfPresent(String.self, forKey: .explanation)

        guard options.indices.contains(correctAnswerIndex) else {
            throw DecodingError.dataCorruptedError(
                forKey: .correctAnswerIndex,
                in: container,
                debugDescription: "correctAnswerIndex must be within options bounds."
            )
        }
    }

    public static func == (lhs: QuizQuestion, rhs: QuizQuestion) -> Bool {
        lhs.question == rhs.question
            && lhs.options == rhs.options
            && lhs.correctAnswerIndex == rhs.correctAnswerIndex
            && lhs.explanation == rhs.explanation
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(question)
        hasher.combine(options)
        hasher.combine(correctAnswerIndex)
        hasher.combine(explanation)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case question
        case options
        case correctAnswerIndex
        case explanation
    }
}
