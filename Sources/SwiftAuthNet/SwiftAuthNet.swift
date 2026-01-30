//
//  SwiftAuthNet.swift
//  SwiftAuthNet
//
//  A lightweight, protocol-oriented authentication layer for URLSession.
//

/// SwiftAuthNet provides automatic token management for network requests.
///
/// ## Features
///
/// - Automatic Bearer token injection
/// - Transparent 401 handling with token refresh
/// - Thread-safe token refresh using Swift Actors
/// - Protocol-oriented design for easy testing
/// - Zero dependencies beyond Foundation
///
/// ## Quick Start
///
/// ```swift
/// import SwiftAuthNet
///
/// // 1. Implement TokenProvider
/// final class MyTokenProvider: TokenProvider {
///     func getAccessToken() async -> String? { /* ... */ }
///     func getRefreshToken() async -> String? { /* ... */ }
///     func clearTokens() async { /* ... */ }
/// }
///
/// // 2. Implement TokenRefreshService
/// final class MyRefreshService: TokenRefreshService {
///     func refreshToken() async throws { /* ... */ }
/// }
///
/// // 3. Configure URLSession
/// let tokenProvider = MyTokenProvider()
/// let refreshService = MyRefreshService()
/// let refresher = TokenRefresher(refreshService: refreshService)
/// let interceptor = AuthInterceptor(
///     tokenProvider: tokenProvider,
///     tokenRefresher: refresher
/// )
///
/// URLSession.shared.configureInterceptors(
///     NetworkInterceptorConfig(interceptors: [interceptor])
/// )
///
/// // 4. Make authenticated requests
/// let (data, response) = try await URLSession.shared.authenticatedRequest(request)
/// ```
public enum SwiftAuthNet {
    /// The current version of SwiftAuthNet.
    public static let version = "0.1.0"
}
