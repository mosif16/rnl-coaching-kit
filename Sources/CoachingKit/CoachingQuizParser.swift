import Foundation

/// Extracts interactive quiz questions embedded inside coaching responses.
public enum CoachingQuizParser {
    public struct ParsedQuiz: Sendable {
        public let questions: [QuizQuestion]
        public let displayMessage: String

        public init(questions: [QuizQuestion], displayMessage: String) {
            self.questions = questions
            self.displayMessage = displayMessage
        }
    }

    public static func parse(from text: String) -> ParsedQuiz? {
        guard let (introText, quizBody, outroText) = extractQuizBody(from: text) else { return nil }

        var questions = parseQuestions(fromQuizBody: quizBody)
        if questions.isEmpty {
            questions = parseQuestionsUsingRegex(fromQuizBody: quizBody)
        }
        guard !questions.isEmpty else { return nil }

        var displayMessage = introText
        if !displayMessage.isEmpty {
            displayMessage += "\n\n"
        }
        displayMessage += "I've prepared \(questions.count) question\(questions.count == 1 ? "" : "s") for you!"
        if !outroText.isEmpty {
            displayMessage += "\n\n" + outroText
        }

        return ParsedQuiz(questions: questions, displayMessage: displayMessage)
    }

    /// Removes any quiz block from text shown in chat.
    public static func stripQuizBlock(from text: String) -> String {
        guard let (introText, _, outroText) = extractQuizBody(from: text) else { return text }
        let parts = [introText, outroText].filter { !$0.isEmpty }
        return parts.joined(separator: "\n\n")
    }
}

extension CoachingQuizParser {
    private static func extractQuizBody(from text: String) -> (intro: String, body: String, outro: String)? {
        guard let quizStartRegex,
              let quizEndRegex,
              let startMatch = quizStartRegex.firstMatch(
                  in: text,
                  options: [],
                  range: NSRange(text.startIndex..<text.endIndex, in: text)
              ),
              let startRange = Range(startMatch.range, in: text) else {
            return nil
        }

        let searchStart = startRange.upperBound
        let searchRange = NSRange(searchStart..<text.endIndex, in: text)
        let endMatch = quizEndRegex.firstMatch(in: text, options: [], range: searchRange)
        let endRange = endMatch.flatMap { Range($0.range, in: text) }

        let bodyEnd = endRange?.lowerBound ?? text.endIndex
        let quizContent = String(text[searchStart..<bodyEnd])
        let introText = String(text[..<startRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
        let outroText: String = {
            guard let endRange else { return "" }
            return String(text[endRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
        }()

        return (introText, quizContent, outroText)
    }

    private struct DraftQuestion {
        var question: String
        var options: [String?] = Array(repeating: nil, count: 4)
        var correctLetter: Character?
        var explanationLines: [String] = []
    }

    private static func parseQuestions(fromQuizBody quizBody: String) -> [QuizQuestion] {
        var parsed: [QuizQuestion] = []

        var current: DraftQuestion?
        var lastOptionIndex: Int?
        var isReadingExplanation = false

        func flushCurrent() {
            guard let draft = current else { return }
            if let question = buildQuestion(from: draft) {
                parsed.append(question)
            }
            current = nil
            lastOptionIndex = nil
            isReadingExplanation = false
        }

        for rawLine in quizBody.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)

            if let questionStart = parseQuestionStart(from: line) {
                flushCurrent()
                current = DraftQuestion(question: questionStart)
                lastOptionIndex = nil
                isReadingExplanation = false
                continue
            }

            guard current != nil else { continue }

            if let (optionIndex, optionText) = parseOption(from: line) {
                current?.options[optionIndex] = optionText
                lastOptionIndex = optionIndex
                isReadingExplanation = false
                continue
            }

            if let correct = parseCorrectLetter(from: line) {
                current?.correctLetter = correct
                lastOptionIndex = nil
                isReadingExplanation = false
                continue
            }

            if let explanationStart = parseExplanationStart(from: line) {
                current?.explanationLines = explanationStart.isEmpty ? [] : [explanationStart]
                lastOptionIndex = nil
                isReadingExplanation = true
                continue
            }

            if isReadingExplanation {
                if line.isEmpty {
                    if current?.explanationLines.last != "" {
                        current?.explanationLines.append("")
                    }
                } else {
                    current?.explanationLines.append(line)
                }
                continue
            }

            if let lastOptionIndex,
               shouldTreatAsContinuationLine(rawLine: rawLine, trimmedLine: line) {
                let existing = current?.options[lastOptionIndex] ?? ""
                let joined = existing.isEmpty ? line : (existing + " " + line)
                current?.options[lastOptionIndex] = joined
            }
        }

        flushCurrent()
        return parsed
    }

    private static func parseQuestionsUsingRegex(fromQuizBody quizBody: String) -> [QuizQuestion] {
        let pattern = #"(?is)(?:^|\n)\s*(?:Q|Question)\s*\d+\s*[:\.\)\-–—]\s*(.+?)\s*\n\s*(?:[-•]\s*)?A\s*[\)\.\:\-–—]\s*(.+?)\s*\n\s*(?:[-•]\s*)?B\s*[\)\.\:\-–—]\s*(.+?)\s*\n\s*(?:[-•]\s*)?C\s*[\)\.\:\-–—]\s*(.+?)\s*\n\s*(?:[-•]\s*)?D\s*[\)\.\:\-–—]\s*(.+?)\s*\n\s*(?:CORRECT|ANSWER|CORRECT\s+ANSWER)\s*[:\-–—]\s*(.+?)\s*\n\s*(?:EXPLANATION|RATIONALE)\s*[:\-–—]\s*(.+?)(?=\n\s*(?:Q|Question)\s*\d+\s*[:\.\)\-–—]|\n\s*[\[［【]\s*QUIZ_END\s*[\]］】]|$)"#

        guard let regex = try? NSRegularExpression(
            pattern: pattern,
            options: [.dotMatchesLineSeparators, .caseInsensitive]
        ) else {
            return []
        }

        let nsBody = quizBody as NSString
        let matches = regex.matches(
            in: quizBody,
            options: [],
            range: NSRange(location: 0, length: nsBody.length)
        )
        guard !matches.isEmpty else { return [] }

        var results: [QuizQuestion] = []
        results.reserveCapacity(matches.count)

        for match in matches {
            guard match.numberOfRanges >= 8 else { continue }

            let q = nsBody.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            let a = nsBody.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
            let b = nsBody.substring(with: match.range(at: 3)).trimmingCharacters(in: .whitespacesAndNewlines)
            let c = nsBody.substring(with: match.range(at: 4)).trimmingCharacters(in: .whitespacesAndNewlines)
            let d = nsBody.substring(with: match.range(at: 5)).trimmingCharacters(in: .whitespacesAndNewlines)
            let correctRaw = nsBody.substring(with: match.range(at: 6)).trimmingCharacters(in: .whitespacesAndNewlines)
            let explanation = nsBody.substring(with: match.range(at: 7)).trimmingCharacters(in: .whitespacesAndNewlines)

            guard !q.isEmpty, !a.isEmpty, !b.isEmpty, !c.isEmpty, !d.isEmpty else { continue }
            guard let correctLetter = extractFirstAnswerLetter(from: correctRaw),
                  let correctIndex = optionIndex(for: correctLetter) else { continue }

            results.append(
                QuizQuestion(
                    question: q,
                    options: [a, b, c, d],
                    correctAnswerIndex: correctIndex,
                    explanation: explanation.isEmpty ? nil : explanation
                )
            )
        }

        return results
    }

    private static func extractFirstAnswerLetter(from text: String) -> Character? {
        let pattern = #"\b([A-D])\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let nsText = text as NSString
        guard let match = regex.firstMatch(
            in: text,
            options: [],
            range: NSRange(location: 0, length: nsText.length)
        ),
        match.numberOfRanges >= 2 else { return nil }
        let letter = nsText.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        return letter.first
    }

    private static func buildQuestion(from draft: DraftQuestion) -> QuizQuestion? {
        let questionText = draft.question.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !questionText.isEmpty else { return nil }

        guard draft.options.count == 4,
              let optionA = draft.options[0]?.trimmingCharacters(in: .whitespacesAndNewlines),
              let optionB = draft.options[1]?.trimmingCharacters(in: .whitespacesAndNewlines),
              let optionC = draft.options[2]?.trimmingCharacters(in: .whitespacesAndNewlines),
              let optionD = draft.options[3]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !optionA.isEmpty, !optionB.isEmpty, !optionC.isEmpty, !optionD.isEmpty else {
            return nil
        }

        guard let correctLetter = draft.correctLetter,
              let correctIndex = optionIndex(for: correctLetter) else {
            return nil
        }

        let explanation = draft.explanationLines
            .joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return QuizQuestion(
            question: questionText,
            options: [optionA, optionB, optionC, optionD],
            correctAnswerIndex: correctIndex,
            explanation: explanation.isEmpty ? nil : explanation
        )
    }

    private static func parseQuestionStart(from line: String) -> String? {
        guard !line.isEmpty else { return nil }
        let patterns = [
            #"^\s*Q\s*\d+\s*[:\.\)\-–—]\s*(.+?)\s*$"#,
            #"^\s*Question\s*\d+\s*[:\.\)\-–—]\s*(.+?)\s*$"#
        ]

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { continue }
            let nsLine = line as NSString
            guard let match = regex.firstMatch(
                in: line,
                options: [],
                range: NSRange(location: 0, length: nsLine.length)
            ),
            match.numberOfRanges >= 2 else { continue }
            let question = nsLine.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !question.isEmpty { return question }
        }

        return nil
    }

    private static func parseOption(from line: String) -> (index: Int, text: String)? {
        guard !line.isEmpty else { return nil }
        let pattern = #"^\s*(?:[-•]\s*)?([A-D])\s*[\)\.\:\-–—]\s*(.+?)\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }

        let nsLine = line as NSString
        guard let match = regex.firstMatch(
            in: line,
            options: [],
            range: NSRange(location: 0, length: nsLine.length)
        ),
        match.numberOfRanges >= 3 else { return nil }

        let letter = nsLine.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        let text = nsLine.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = letter.first,
              let index = optionIndex(for: first),
              !text.isEmpty else { return nil }
        return (index, text)
    }

    private static func parseCorrectLetter(from line: String) -> Character? {
        guard !line.isEmpty else { return nil }
        let pattern = #"^\s*(CORRECT|ANSWER|CORRECT\s+ANSWER)\s*[:\-–—]\s*(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }

        let nsLine = line as NSString
        guard let match = regex.firstMatch(
            in: line,
            options: [],
            range: NSRange(location: 0, length: nsLine.length)
        ),
        match.numberOfRanges >= 3 else { return nil }

        let remainder = nsLine.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !remainder.isEmpty else { return nil }

        return extractFirstAnswerLetter(from: remainder)
    }

    private static func parseExplanationStart(from line: String) -> String? {
        let pattern = #"^\s*(EXPLANATION|RATIONALE)\s*[:\-–—]\s*(.*)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }

        let nsLine = line as NSString
        guard let match = regex.firstMatch(
            in: line,
            options: [],
            range: NSRange(location: 0, length: nsLine.length)
        ),
        match.numberOfRanges >= 3 else { return nil }

        return nsLine.substring(with: match.range(at: 2)).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func optionIndex(for letter: Character) -> Int? {
        switch String(letter).uppercased() {
        case "A": return 0
        case "B": return 1
        case "C": return 2
        case "D": return 3
        default: return nil
        }
    }

    private static func shouldTreatAsContinuationLine(rawLine: String, trimmedLine: String) -> Bool {
        guard !trimmedLine.isEmpty else { return false }
        let rawHasIndent = rawLine.hasPrefix(" ") || rawLine.hasPrefix("\t")
        if rawHasIndent { return true }

        let upper = trimmedLine.uppercased()
        if upper.hasPrefix("Q") || upper.hasPrefix("QUESTION ") { return false }

        if ["A", "B", "C", "D"].contains(where: {
            upper.hasPrefix("\($0))")
                || upper.hasPrefix("\($0).")
                || upper.hasPrefix("\($0):")
                || upper.hasPrefix("\($0)-")
                || upper.hasPrefix("\($0)–")
                || upper.hasPrefix("\($0)—")
        }) {
            return false
        }

        if upper.hasPrefix("CORRECT")
            || upper.hasPrefix("ANSWER")
            || upper.hasPrefix("EXPLANATION")
            || upper.hasPrefix("RATIONALE") {
            return false
        }

        return true
    }

    private static let quizStartRegex: NSRegularExpression? = {
        let pattern = #"[\[［【]\s*QUIZ_START\s*[\]］】]"#
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }()

    private static let quizEndRegex: NSRegularExpression? = {
        let pattern = #"[\[［【]\s*QUIZ_END\s*[\]］】]"#
        return try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }()
}
