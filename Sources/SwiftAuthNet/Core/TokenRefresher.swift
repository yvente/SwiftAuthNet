//
//  TokenRefresher.swift
//  SwiftAuthNet
//
//  Thread-safe token refresh coordinator using Swift Actor.
//

import Foundation

/// A thread-safe coordinator for token refresh operations.
///
/// This actor ensures that only one token refresh operation occurs at a time.
/// When multiple requests detect an expired token simultaneously, they all
/// wait for the single refresh operation rather than triggering multiple refreshes.
///
/// ## Thread Safety
///
/// `TokenRefresher` uses Swift's actor model to guarantee:
/// - Only one refresh operation runs at a time
/// - All waiting requests are notified when refresh completes
/// - Proper error propagation to all waiters
///
/// ## Example
///
/// ```swift
/// let refresher = TokenRefresher(refreshService: myRefreshService)
///
/// // Multiple concurrent calls will coalesce into a single refresh
/// async let result1 = refresher.refreshIfNeeded()
/// async let result2 = refresher.refreshIfNeeded()
/// async let result3 = refresher.refreshIfNeeded()
/// ```
public actor TokenRefresher {
    private var isRefreshing = false
    private var waiters: [CheckedContinuation<Void, Error>] = []
    private let refreshService: TokenRefreshService?
    
    /// Creates a new token refresher.
    /// - Parameter refreshService: The service that performs the actual refresh.
    ///   Pass `nil` if token refresh is not supported.
    public init(refreshService: TokenRefreshService?) {
        self.refreshService = refreshService
    }
    
    /// Refreshes the token if not already refreshing.
    ///
    /// If a refresh is already in progress, this method waits for it to complete
    /// rather than starting a new refresh operation.
    ///
    /// - Throws: `NetworkError.refreshServiceUnavailable` if no refresh service is configured,
    ///           or any error thrown by the refresh service.
    public func refreshIfNeeded() async throws {
        // If already refreshing, wait for the current refresh to complete
        if isRefreshing {
            try await withCheckedThrowingContinuation { continuation in
                waiters.append(continuation)
            }
            return
        }
        
        isRefreshing = true
        var refreshError: Error?
        
        defer {
            completeRefresh(with: refreshError)
        }
        
        guard let service = refreshService else {
            let error = NetworkError.refreshServiceUnavailable
            refreshError = error
            throw error
        }
        
        do {
            try await service.refreshToken()
        } catch {
            refreshError = error
            throw error
        }
    }
    
    private func completeRefresh(with error: Error?) {
        isRefreshing = false
        let currentWaiters = waiters
        waiters.removeAll()
        
        if let error = error {
            currentWaiters.forEach { $0.resume(throwing: error) }
        } else {
            currentWaiters.forEach { $0.resume() }
        }
    }
}
