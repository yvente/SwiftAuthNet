//
//  URLSession+Authenticated.swift
//  SwiftAuthNet
//
//  URLSession extension for authenticated requests.
//

import Foundation
import ObjectiveC

// MARK: - RetryContext

private struct RetryContext {
    let request: URLRequest
    let error: Error
    let response: HTTPURLResponse?
    let attempt: Int
}

// MARK: - URLSession Extension

extension URLSession {
    
    // MARK: - Associated Object Storage
    
    private final class InterceptorConfigBox: NSObject {
        let config: NetworkInterceptorConfig
        
        init(_ config: NetworkInterceptorConfig) {
            self.config = config
        }
    }
    
    private static var globalInterceptorConfig: NetworkInterceptorConfig = .default
    private static var interceptorConfigKey: UInt8 = 0
    
    private var interceptorConfig: NetworkInterceptorConfig {
        if let box = objc_getAssociatedObject(self, &URLSession.interceptorConfigKey) as? InterceptorConfigBox {
            return box.config
        }
        return URLSession.globalInterceptorConfig
    }
    
    // MARK: - Configuration
    
    /// Configures interceptors globally for all URLSession instances.
    /// - Parameter interceptors: The interceptors to use.
    public static func configureInterceptors(_ interceptors: [RequestInterceptor]) {
        configureInterceptors(NetworkInterceptorConfig(interceptors: interceptors))
    }
    
    /// Configures interceptors globally with a full configuration.
    /// - Parameter config: The interceptor configuration.
    public static func configureInterceptors(_ config: NetworkInterceptorConfig) {
        globalInterceptorConfig = config
    }
    
    /// Configures interceptors for this URLSession instance only.
    /// - Parameter config: The interceptor configuration.
    public func configureInterceptors(_ config: NetworkInterceptorConfig) {
        objc_setAssociatedObject(
            self,
            &URLSession.interceptorConfigKey,
            InterceptorConfigBox(config),
            .OBJC_ASSOCIATION_RETAIN_NONATOMIC
        )
    }
    
    /// Resets interceptors to the default configuration.
    public static func resetInterceptors() {
        globalInterceptorConfig = .default
    }
    
    // MARK: - Authenticated Request
    
    /// Performs an authenticated request with automatic token injection and retry.
    ///
    /// This method:
    /// 1. Applies all configured interceptors to adapt the request
    /// 2. Sends the request
    /// 3. Checks if the response requires retry (e.g., 401)
    /// 4. Automatically retries after token refresh if needed
    ///
    /// ## Example
    ///
    /// ```swift
    /// let request = URLRequest(url: URL(string: "https://api.example.com/user")!)
    /// let (data, response) = try await URLSession.shared.authenticatedRequest(request)
    /// ```
    ///
    /// - Parameters:
    ///   - request: The request to send.
    ///   - retryCount: Internal retry counter. Do not set this manually.
    /// - Returns: A tuple containing the response data and URL response.
    /// - Throws: Any error that occurs during the request or retry process.
    public func authenticatedRequest(
        _ request: URLRequest,
        retryCount: Int = 0
    ) async throws -> (Data, URLResponse) {
        let config = interceptorConfig
        var adaptedRequest = request
        
        // Apply all interceptors
        for interceptor in config.interceptors {
            adaptedRequest = try await interceptor.adapt(adaptedRequest)
        }
        
        do {
            let (data, response) = try await self.data(for: adaptedRequest)
            
            // Check if retry is needed
            if let httpResponse = response as? HTTPURLResponse,
               retryCount < config.maxRetryCount,
               shouldRetry(request: request, data: data, response: httpResponse, config: config) {
                
                let retryError = errorForResponse(httpResponse)
                
                return try await handleRetry(
                    context: RetryContext(
                        request: request,
                        error: retryError,
                        response: httpResponse,
                        attempt: retryCount + 1
                    )
                )
            }
            
            return (data, response)
            
        } catch {
            // Handle error-based retry
            guard config.shouldRetryForError(request, error),
                  retryCount < config.maxRetryCount else {
                throw error
            }
            
            return try await handleRetry(
                context: RetryContext(
                    request: request,
                    error: error,
                    response: nil,
                    attempt: retryCount + 1
                )
            )
        }
    }
    
    // MARK: - Private Helpers
    
    private func shouldRetry(
        request: URLRequest,
        data: Data,
        response: HTTPURLResponse,
        config: NetworkInterceptorConfig
    ) -> Bool {
        return config.shouldRetryForResponse(request, data, response) ||
               config.interceptors.contains { $0.shouldRetry(for: response) }
    }
    
    private func errorForResponse(_ response: HTTPURLResponse) -> Error {
        if response.statusCode == 401 {
            return NetworkError.unauthorized
        } else {
            return NetworkError.serverError(statusCode: response.statusCode)
        }
    }
    
    private func handleRetry(context: RetryContext) async throws -> (Data, URLResponse) {
        var shouldRetry = false
        var retryDelay: TimeInterval = 0
        let config = interceptorConfig
        
        for interceptor in config.interceptors {
            let result = try await interceptor.retry(
                context.request,
                dueTo: context.error,
                previousResponse: context.response
            )
            
            switch result {
            case .retry:
                shouldRetry = true
                retryDelay = 0
            case .retryWithDelay(let delay):
                shouldRetry = true
                retryDelay = max(0, min(delay, 60.0)) // Cap at 60 seconds
            case .doNotRetry:
                continue
            }
            
            if shouldRetry {
                break
            }
        }
        
        guard shouldRetry else {
            throw context.error
        }
        
        if retryDelay > 0 {
            try await Task.sleep(nanoseconds: UInt64(retryDelay * 1_000_000_000))
        }
        
        return try await authenticatedRequest(context.request, retryCount: context.attempt)
    }
}
