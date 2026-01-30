//
//  TokenRefresherTests.swift
//  SwiftAuthNet
//

import XCTest
@testable import SwiftAuthNet

final class TokenRefresherTests: XCTestCase {
    
    // MARK: - Mock Classes
    
    final class MockRefreshService: TokenRefreshService, @unchecked Sendable {
        var refreshCallCount = 0
        var shouldFail = false
        var delay: TimeInterval = 0
        
        func refreshToken() async throws {
            refreshCallCount += 1
            
            if delay > 0 {
                try await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            }
            
            if shouldFail {
                throw NSError(domain: "test", code: 1, userInfo: nil)
            }
        }
    }
    
    // MARK: - Tests
    
    func testRefreshSuccess() async throws {
        let service = MockRefreshService()
        let refresher = TokenRefresher(refreshService: service)
        
        try await refresher.refreshIfNeeded()
        
        XCTAssertEqual(service.refreshCallCount, 1)
    }
    
    func testRefreshFailure() async {
        let service = MockRefreshService()
        service.shouldFail = true
        let refresher = TokenRefresher(refreshService: service)
        
        do {
            try await refresher.refreshIfNeeded()
            XCTFail("Expected error to be thrown")
        } catch {
            XCTAssertEqual(service.refreshCallCount, 1)
        }
    }
    
    func testNoRefreshService() async {
        let refresher = TokenRefresher(refreshService: nil)
        
        do {
            try await refresher.refreshIfNeeded()
            XCTFail("Expected error to be thrown")
        } catch let error as NetworkError {
            if case .refreshServiceUnavailable = error {
                // Expected
            } else {
                XCTFail("Wrong error type: \(error)")
            }
        } catch {
            XCTFail("Wrong error type: \(error)")
        }
    }
    
    func testConcurrentRefreshCoalescing() async throws {
        let service = MockRefreshService()
        service.delay = 0.1 // Small delay to ensure overlap
        let refresher = TokenRefresher(refreshService: service)
        
        // Launch multiple concurrent refresh requests
        async let refresh1: () = refresher.refreshIfNeeded()
        async let refresh2: () = refresher.refreshIfNeeded()
        async let refresh3: () = refresher.refreshIfNeeded()
        
        _ = try await (refresh1, refresh2, refresh3)
        
        // Should only have called refresh once despite 3 concurrent requests
        XCTAssertEqual(service.refreshCallCount, 1)
    }
}
