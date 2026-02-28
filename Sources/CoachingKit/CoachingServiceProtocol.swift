import Foundation

/// Lightweight document stats used by coaching session setup surfaces.
public struct CoachingDocumentStats: Sendable, Equatable {
    public let chunkCount: Int

    public init(chunkCount: Int) {
        self.chunkCount = chunkCount
    }
}

/// Host-facing service boundary for RAG-powered coaching orchestration.
public protocol CoachingServiceProtocol: Sendable {
    func hasEmbeddings(for item: CoachableItem) async -> Bool
    func documentStats(for item: CoachableItem) async -> CoachingDocumentStats?
    func ensureEmbeddings(for item: CoachableItem) async throws -> Int
    func generateCoachingResponse(
        session: CoachingSession,
        userMessage: String,
        mode: CoachingMode,
        conversationHistory: [CoachingMessage]
    ) async throws -> CoachingResponse
}

public enum CoachingError: LocalizedError, Equatable, Sendable {
    case contentNotFound(String)
    case indexingFailed(String)
    case generationFailed(String)
    case sessionNotReady
    case itemNotIndexed

    public var errorDescription: String? {
        switch self {
        case .contentNotFound(let title):
            return "Could not find content for '\(title)'"
        case .indexingFailed(let title):
            return "Failed to index '\(title)' for coaching"
        case .generationFailed(let reason):
            return "Failed to generate response: \(reason)"
        case .sessionNotReady:
            return "Coaching session is not ready"
        case .itemNotIndexed:
            return "The selected item has not been indexed yet"
        }
    }
}
