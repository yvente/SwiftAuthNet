//
//  AuthInterceptorTests.swift
//  SwiftAuthNet
//

import XCTest
@testable import SwiftAuthNet

final class AuthInterceptorTests: XCTestCase {
    
    // MARK: - Mock Classes
    
    final class MockTokenProvider: TokenProvider, @unchecked Sendable {
        var accessToken: String? = "test-token"
        var refreshToken: String? = "refresh-token"
        var clearTokensCalled = false
        
        func getAccessToken() async -> String? {
            return accessToken
        }
        
        func getRefreshToken() async -> String? {
            return refreshToken
        }
        
        func clearTokens() async {
            clearTokensCalled = true
            accessToken = nil
            refreshToken = nil
        }
    }
    
    final class MockRefreshService: TokenRefreshService, @unchecked Sendable {
        var refreshCallCount = 0
        var shouldFail = false
        
        func refreshToken() async throws {
            refreshCallCount += 1
            if shouldFail {
                throw NSError(domain: "test", code: 1, userInfo: nil)
            }
        }
    }
    
    // MARK: - Tests
    
    func testAdaptAddsAuthorizationHeader() async throws {
        let tokenProvider = MockTokenProvider()
        let refreshService = MockRefreshService()
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher
        )
        
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request = try await interceptor.adapt(request)
        
        XCTAssertEqual(
            request.value(forHTTPHeaderField: "Authorization"),
            "Bearer test-token"
        )
    }
    
    func testAdaptWithNoToken() async throws {
        let tokenProvider = MockTokenProvider()
        tokenProvider.accessToken = nil
        let refreshService = MockRefreshService()
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher
        )
        
        var request = URLRequest(url: URL(string: "https://example.com")!)
        request = try await interceptor.adapt(request)
        
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
    }
    
    func testShouldRetryFor401() {
        let tokenProvider = MockTokenProvider()
        let refreshService = MockRefreshService()
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher
        )
        
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 401,
            httpVersion: nil,
            headerFields: nil
        )!
        
        XCTAssertTrue(interceptor.shouldRetry(for: response))
    }
    
    func testShouldNotRetryFor200() {
        let tokenProvider = MockTokenProvider()
        let refreshService = MockRefreshService()
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher
        )
        
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 200,
            httpVersion: nil,
            headerFields: nil
        )!
        
        XCTAssertFalse(interceptor.shouldRetry(for: response))
    }
    
    func testRetryTriggersTokenRefresh() async throws {
        let tokenProvider = MockTokenProvider()
        let refreshService = MockRefreshService()
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher
        )
        
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 401,
            httpVersion: nil,
            headerFields: nil
        )!
        
        let result = try await interceptor.retry(
            request,
            dueTo: NetworkError.unauthorized,
            previousResponse: response
        )
        
        XCTAssertEqual(refreshService.refreshCallCount, 1)
        
        if case .retry = result {
            // Expected
        } else {
            XCTFail("Expected retry result")
        }
    }
    
    func testClearTokensOnRefreshFailure() async throws {
        let tokenProvider = MockTokenProvider()
        let refreshService = MockRefreshService()
        refreshService.shouldFail = true
        let refresher = TokenRefresher(refreshService: refreshService)
        
        let interceptor = AuthInterceptor(
            tokenProvider: tokenProvider,
            tokenRefresher: refresher,
            shouldClearTokensOnRefreshFailure: { _ in true }
        )
        
        let request = URLRequest(url: URL(string: "https://example.com")!)
        let response = HTTPURLResponse(
            url: URL(string: "https://example.com")!,
            statusCode: 401,
            httpVersion: nil,
            headerFields: nil
        )!
        
        let result = try await interceptor.retry(
            request,
            dueTo: NetworkError.unauthorized,
            previousResponse: response
        )
        
        XCTAssertTrue(tokenProvider.clearTokensCalled)
        
        if case .doNotRetry = result {
            // Expected
        } else {
            XCTFail("Expected doNotRetry result")
        }
    }
}
