//
//  TokenProvider.swift
//  SwiftAuthNet
//
//  A protocol for managing authentication tokens.
//

import Foundation

/// A protocol that provides access to authentication tokens.
///
/// Implement this protocol to integrate with your token storage mechanism
/// (e.g., Keychain, UserDefaults, or a custom secure storage).
///
/// ## Example
///
/// ```swift
/// final class KeychainTokenProvider: TokenProvider {
///     func getAccessToken() async -> String? {
///         return KeychainHelper.get("access_token")
///     }
///
///     func getRefreshToken() async -> String? {
///         return KeychainHelper.get("refresh_token")
///     }
///
///     func clearTokens() async {
///         KeychainHelper.delete("access_token")
///         KeychainHelper.delete("refresh_token")
///     }
/// }
/// ```
public protocol TokenProvider: AnyObject, Sendable {
    /// Retrieves the current access token.
    /// - Returns: The access token if available, otherwise `nil`.
    func getAccessToken() async -> String?
    
    /// Retrieves the current refresh token.
    /// - Returns: The refresh token if available, otherwise `nil`.
    func getRefreshToken() async -> String?
    
    /// Clears all stored tokens.
    ///
    /// This is typically called when token refresh fails and the user
    /// needs to re-authenticate.
    func clearTokens() async
}
