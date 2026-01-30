//
//  TokenRefreshService.swift
//  SwiftAuthNet
//
//  A protocol for token refresh operations.
//

import Foundation

/// A protocol that defines how to refresh authentication tokens.
///
/// Implement this protocol to perform the actual API call to your
/// authentication server for token refresh.
///
/// ## Example
///
/// ```swift
/// final class MyTokenRefreshService: TokenRefreshService {
///     private let tokenProvider: TokenProvider
///
///     init(tokenProvider: TokenProvider) {
///         self.tokenProvider = tokenProvider
///     }
///
///     func refreshToken() async throws {
///         guard let refreshToken = await tokenProvider.getRefreshToken() else {
///             throw AuthError.noRefreshToken
///         }
///
///         let request = URLRequest(url: URL(string: "https://api.example.com/auth/refresh")!)
///         // ... perform refresh request and save new tokens
///     }
/// }
/// ```
public protocol TokenRefreshService: AnyObject, Sendable {
    /// Performs the token refresh operation.
    ///
    /// This method should:
    /// 1. Get the current refresh token
    /// 2. Call your authentication API to get new tokens
    /// 3. Store the new tokens using your `TokenProvider`
    ///
    /// - Throws: An error if the refresh operation fails.
    func refreshToken() async throws
}
