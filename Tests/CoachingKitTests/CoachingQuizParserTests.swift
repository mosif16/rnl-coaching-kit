import XCTest
@testable import CoachingKit

final class CoachingQuizParserTests: XCTestCase {
    func testParsesQuizBlockWithMultipleQuestions() {
        let text = """
        Here is some explanation.

        [QUIZ_START]
        Q1: What is 2+2?
        A) 3
        B) 4
        C) 5
        D) 22
        CORRECT: (B-D)
        EXPLANATION: 2+2 equals 4.

        Q2: Pick the first letter.
        A) A
        B) B
        C) C
        D) D
        CORRECT: A
        EXPLANATION: The first letter is A.
        [QUIZ_END]

        Nice work!
        """

        let parsed = CoachingQuizParser.parse(from: text)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.questions.count, 2)
        XCTAssertEqual(parsed?.questions[0].correctAnswerIndex, 1)
        XCTAssertEqual(parsed?.questions[1].correctAnswerIndex, 0)
        XCTAssertTrue(parsed?.displayMessage.contains("I've prepared 2 questions") == true)
    }

    func testToleratesLowercaseAndAlternateFieldNames() {
        let text = """
        [QUIZ_START]
        Question 1 - Why does this work?
        a) Because.
        b) So.
        c) Maybe.
        d) No.
        answer: a
        rationale: Because is the only supported reason here.
        [QUIZ_END]
        """

        let parsed = CoachingQuizParser.parse(from: text)
        XCTAssertEqual(parsed?.questions.count, 1)
        XCTAssertEqual(parsed?.questions.first?.correctAnswerIndex, 0)
        XCTAssertEqual(parsed?.questions.first?.explanation, "Because is the only supported reason here.")
    }

    func testReturnsNilForTextWithoutQuizBlock() {
        let parsed = CoachingQuizParser.parse(from: "Just regular text without quiz markers.")
        XCTAssertNil(parsed)
    }

    func testDisplayMessageIncludesSurroundingText() {
        let text = """
        Before text.

        [QUIZ_START]
        Q1: Test?
        A) A
        B) B
        C) C
        D) D
        CORRECT: A
        [QUIZ_END]

        After text.
        """
        let parsed = CoachingQuizParser.parse(from: text)

        XCTAssertTrue(parsed?.displayMessage.contains("Before text.") == true)
        XCTAssertTrue(parsed?.displayMessage.contains("After text.") == true)
    }

    func testStripQuizBlockReturnsOnlyOuterText() {
        let text = """
        Intro

        [QUIZ_START]
        Q1: Test?
        A) A
        B) B
        C) C
        D) D
        CORRECT: A
        [QUIZ_END]

        Outro
        """

        let stripped = CoachingQuizParser.stripQuizBlock(from: text)
        XCTAssertEqual(stripped, "Intro\n\nOutro")
    }
}
