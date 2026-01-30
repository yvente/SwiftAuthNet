//
//  AuthInterceptor.swift
//  SwiftAuthNet
//
//  The main authentication interceptor.
//

import Foundation

/// An interceptor that handles authentication for network requests.
///
/// `AuthInterceptor` automatically:
/// - Adds Bearer token authentication headers to requests
/// - Detects 401 Unauthorized responses
/// - Triggers token refresh when needed
/// - Retries failed requests after successful refresh
///
/// ## Example
///
/// ```swift
/// let tokenProvider = MyTokenProvider()
/// let refreshService = MyRefreshService()
/// let refresher = TokenRefresher(refreshService: refreshService)
///
/// let interceptor = AuthInterceptor(
///     tokenProvider: tokenProvider,
///     tokenRefresher: refresher
/// )
///
/// URLSession.shared.configureInterceptors([interceptor])
/// ```
public struct AuthInterceptor: RequestInterceptor {
    private let tokenProvider: TokenProvider
    private let tokenRefresher: TokenRefresher
    private let shouldRefreshOnResponse: @Sendable (HTTPURLResponse) -> Bool
    private let shouldClearTokensOnRefreshFailure: @Sendable (Error) -> Bool
    
    /// Creates a new authentication interceptor.
    /// - Parameters:
    ///   - tokenProvider: The provider for reading and clearing tokens.
    ///   - tokenRefresher: The coordinator for token refresh operations.
    ///   - shouldRefreshOnResponse: A closure that determines if a response should trigger
    ///     a token refresh. Defaults to checking for 401 status code.
    ///   - shouldClearTokensOnRefreshFailure: A closure that determines if tokens should
    ///     be cleared when refresh fails. Defaults to `false`.
    public init(
        tokenProvider: TokenProvider,
        tokenRefresher: TokenRefresher,
        shouldRefreshOnResponse: @escaping @Sendable (HTTPURLResponse) -> Bool = { $0.statusCode == 401 },
        shouldClearTokensOnRefreshFailure: @escaping @Sendable (Error) -> Bool = { _ in false }
    ) {
        self.tokenProvider = tokenProvider
        self.tokenRefresher = tokenRefresher
        self.shouldRefreshOnResponse = shouldRefreshOnResponse
        self.shouldClearTokensOnRefreshFailure = shouldClearTokensOnRefreshFailure
    }
    
    // MARK: - RequestAdapter
    
    public func adapt(_ request: URLRequest) async throws -> URLRequest {
        var request = request
        
        if let token = await tokenProvider.getAccessToken() {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        return request
    }
    
    // MARK: - RequestRetrier
    
    public func retry(
        _ request: URLRequest,
        dueTo error: Error,
        previousResponse: HTTPURLResponse?
    ) async throws -> RetryResult {
        guard let response = previousResponse, shouldRefreshOnResponse(response) else {
            return .doNotRetry
        }
        
        do {
            try await tokenRefresher.refreshIfNeeded()
            return .retry
        } catch {
            if shouldClearTokensOnRefreshFailure(error) {
                await tokenProvider.clearTokens()
            }
            return .doNotRetry
        }
    }
    
    public func shouldRetry(for response: HTTPURLResponse) -> Bool {
        return shouldRefreshOnResponse(response)
    }
}
