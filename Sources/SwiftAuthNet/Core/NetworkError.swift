//
//  NetworkError.swift
//  SwiftAuthNet
//
//  Network error types.
//

import Foundation

/// Errors that can occur during authenticated network requests.
public enum NetworkError: Error, LocalizedError, Sendable {
    /// The request failed due to missing or invalid authentication.
    case unauthorized
    
    /// The server response was invalid or could not be parsed.
    case invalidResponse
    
    /// The server returned an error status code.
    case serverError(statusCode: Int)
    
    /// Token refresh is not available (no refresh service configured).
    case refreshServiceUnavailable
    
    /// Token refresh failed.
    case refreshFailed(underlying: Error)
    
    /// The maximum number of retries was exceeded.
    case maxRetriesExceeded
    
    /// An unknown error occurred.
    case unknown(Error)
    
    public var errorDescription: String? {
        switch self {
        case .unauthorized:
            return "Authentication failed. Please log in again."
        case .invalidResponse:
            return "Invalid server response."
        case .serverError(let statusCode):
            return "Server error with status code: \(statusCode)"
        case .refreshServiceUnavailable:
            return "Token refresh service is not available."
        case .refreshFailed(let underlying):
            return "Token refresh failed: \(underlying.localizedDescription)"
        case .maxRetriesExceeded:
            return "Maximum retry attempts exceeded."
        case .unknown(let error):
            return error.localizedDescription
        }
    }
}
