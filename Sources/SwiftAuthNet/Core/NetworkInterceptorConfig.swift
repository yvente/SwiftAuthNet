//
//  NetworkInterceptorConfig.swift
//  SwiftAuthNet
//
//  Configuration for network interceptors.
//

import Foundation

/// Configuration for network request interception and retry behavior.
///
/// Use this to customize how requests are intercepted, when retries occur,
/// and the maximum number of retry attempts.
///
/// ## Example
///
/// ```swift
/// let config = NetworkInterceptorConfig(
///     interceptors: [authInterceptor],
///     maxRetryCount: 2
/// )
///
/// URLSession.shared.configureInterceptors(config)
/// ```
public struct NetworkInterceptorConfig: Sendable {
    /// The list of interceptors to apply to requests.
    public let interceptors: [RequestInterceptor]
    
    /// A closure that determines if a response should trigger a retry.
    public let shouldRetryForResponse: @Sendable (URLRequest, Data, HTTPURLResponse) -> Bool
    
    /// A closure that determines if an error should trigger a retry.
    public let shouldRetryForError: @Sendable (URLRequest, Error) -> Bool
    
    /// The maximum number of retry attempts.
    public let maxRetryCount: Int
    
    /// Creates a new interceptor configuration.
    /// - Parameters:
    ///   - interceptors: The interceptors to apply. Default is empty.
    ///   - shouldRetryForResponse: Determines if a response triggers retry.
    ///     Default is to retry on 401 status.
    ///   - shouldRetryForError: Determines if an error triggers retry.
    ///     Default is to not retry on errors.
    ///   - maxRetryCount: Maximum retry attempts. Default is 1.
    public init(
        interceptors: [RequestInterceptor] = [],
        shouldRetryForResponse: @escaping @Sendable (URLRequest, Data, HTTPURLResponse) -> Bool = { _, _, response in
            response.statusCode == 401
        },
        shouldRetryForError: @escaping @Sendable (URLRequest, Error) -> Bool = { _, _ in false },
        maxRetryCount: Int = 1
    ) {
        self.interceptors = interceptors
        self.shouldRetryForResponse = shouldRetryForResponse
        self.shouldRetryForError = shouldRetryForError
        self.maxRetryCount = maxRetryCount
    }
    
    /// Default configuration that retries on 401 responses.
    public static var `default`: NetworkInterceptorConfig {
        NetworkInterceptorConfig()
    }
    
    /// Configuration that never retries.
    public static var noRetry: NetworkInterceptorConfig {
        NetworkInterceptorConfig(
            shouldRetryForResponse: { _, _, _ in false },
            shouldRetryForError: { _, _ in false },
            maxRetryCount: 0
        )
    }
}
