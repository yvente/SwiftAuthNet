//
//  RequestInterceptor.swift
//  SwiftAuthNet
//
//  Protocols for request adaptation and retry logic.
//

import Foundation

/// The result of a retry decision.
public enum RetryResult: Sendable {
    /// Retry the request immediately.
    case retry
    /// Do not retry; propagate the original error.
    case doNotRetry
    /// Retry after the specified delay (capped at 60 seconds).
    case retryWithDelay(TimeInterval)
}

/// A protocol for adapting requests before they are sent.
///
/// Use this to modify requests, such as adding authentication headers,
/// custom headers, or request signing.
public protocol RequestAdapter: Sendable {
    /// Adapts the given request.
    /// - Parameter request: The original request.
    /// - Returns: The modified request.
    /// - Throws: An error if adaptation fails.
    func adapt(_ request: URLRequest) async throws -> URLRequest
}

/// A protocol for deciding whether to retry failed requests.
///
/// Use this to implement retry logic, such as refreshing tokens
/// when receiving a 401 response.
public protocol RequestRetrier: Sendable {
    /// Determines whether to retry a failed request.
    /// - Parameters:
    ///   - request: The original request that failed.
    ///   - error: The error that occurred.
    ///   - previousResponse: The HTTP response, if available.
    /// - Returns: A `RetryResult` indicating how to proceed.
    /// - Throws: An error if the retry decision cannot be made.
    func retry(
        _ request: URLRequest,
        dueTo error: Error,
        previousResponse: HTTPURLResponse?
    ) async throws -> RetryResult
    
    /// Determines if a response should trigger a retry.
    /// - Parameter response: The HTTP response to check.
    /// - Returns: `true` if the request should be retried.
    func shouldRetry(for response: HTTPURLResponse) -> Bool
}

/// A combined protocol for request interception.
///
/// Conforming types can both adapt requests and decide on retries.
public protocol RequestInterceptor: RequestAdapter, RequestRetrier {}

// MARK: - Default Implementations

public extension RequestInterceptor {
    func adapt(_ request: URLRequest) async throws -> URLRequest {
        return request
    }

    func retry(
        _ request: URLRequest,
        dueTo error: Error,
        previousResponse: HTTPURLResponse?
    ) async throws -> RetryResult {
        return .doNotRetry
    }
    
    func shouldRetry(for response: HTTPURLResponse) -> Bool {
        return false
    }
}
