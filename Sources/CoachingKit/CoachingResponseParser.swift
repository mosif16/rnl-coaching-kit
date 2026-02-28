import Foundation

/// Parses model output into a structured `CoachingResponse`.
public enum CoachingResponseParser {
    public static func parse(text: String, citations: [Citation] = []) -> CoachingResponse {
        var message = text
        var followUp: String?
        var quizQuestions: [QuizQuestion]?

        if let parsedQuiz = CoachingQuizParser.parse(from: text) {
            quizQuestions = parsedQuiz.questions
            message = parsedQuiz.displayMessage
        }

        let followUpMarkers = [
            "Follow-up:",
            "You might also ask:",
            "Try asking:",
            "Next question:"
        ]

        for marker in followUpMarkers {
            if let range = message.range(of: marker, options: .caseInsensitive) {
                let afterMarker = String(message[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if let firstLine = afterMarker.components(separatedBy: "\n").first {
                    followUp = firstLine.trimmingCharacters(in: .whitespacesAndNewlines)
                    message = String(message[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                break
            }
        }

        return CoachingResponse(
            message: message,
            citations: citations,
            followUp: followUp,
            quizQuestions: quizQuestions
        )
    }
}
