[English](README.md) | [中文](README_zh.md)

# SwiftAuthNet

一个轻量级、面向协议的 URLSession 认证层，基于 Swift Concurrency 构建。

[![Swift 5.9+](https://img.shields.io/badge/Swift-5.9+-orange.svg)](https://swift.org)
[![Platforms](https://img.shields.io/badge/Platforms-iOS%2015+%20|%20macOS%2012+%20|%20tvOS%2015+%20|%20watchOS%208+-blue.svg)](https://developer.apple.com)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## 特性

- 🔐 **自动注入 Bearer Token** - 无缝添加认证头
- 🔄 **透明的 401 处理** - 自动刷新令牌并重试请求
- 🧵 **线程安全刷新** - 使用 Swift Actor 防止重复刷新调用
- 🧩 **面向协议** - 易于测试和自定义
- 📦 **零依赖** - 仅依赖 Foundation

## 安装

### Swift Package Manager

添加到你的 `Package.swift`：

```swift
dependencies: [
    .package(url: "https://github.com/yvente/SwiftAuthNet.git", from: "0.1.0")
]
```

或者在 Xcode 中：File → Add Package Dependencies → 输入仓库 URL。

## 快速开始

### 1. 实现 TokenProvider

```swift
import SwiftAuthNet

final class KeychainTokenProvider: TokenProvider {
    func getAccessToken() async -> String? {
        return Keychain.get("access_token")
    }
    
    func getRefreshToken() async -> String? {
        return Keychain.get("refresh_token")
    }
    
    func clearTokens() async {
        Keychain.delete("access_token")
        Keychain.delete("refresh_token")
    }
}
```

### 2. 实现 TokenRefreshService

```swift
final class AuthRefreshService: TokenRefreshService {
    private let tokenProvider: TokenProvider
    
    init(tokenProvider: TokenProvider) {
        self.tokenProvider = tokenProvider
    }
    
    func refreshToken() async throws {
        guard let refreshToken = await tokenProvider.getRefreshToken() else {
            throw AuthError.noRefreshToken
        }
        
        var request = URLRequest(url: URL(string: "https://api.example.com/auth/refresh")!)
        request.httpMethod = "POST"
        request.setValue("Bearer \(refreshToken)", forHTTPHeaderField: "Authorization")
        
        // 使用原生 URLSession 避免拦截器循环
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse,
              httpResponse.statusCode == 200 else {
            throw AuthError.refreshFailed
        }
        
        let tokens = try JSONDecoder().decode(TokenResponse.self, from: data)
        Keychain.set(tokens.accessToken, for: "access_token")
        Keychain.set(tokens.refreshToken, for: "refresh_token")
    }
}
```

### 3. 配置 URLSession

```swift
// 创建组件
let tokenProvider = KeychainTokenProvider()
let refreshService = AuthRefreshService(tokenProvider: tokenProvider)
let refresher = TokenRefresher(refreshService: refreshService)

// 创建拦截器
let authInterceptor = AuthInterceptor(
    tokenProvider: tokenProvider,
    tokenRefresher: refresher
)

// 全局配置
URLSession.shared.configureInterceptors(
    NetworkInterceptorConfig(interceptors: [authInterceptor])
)
```

### 4. 发起认证请求

```swift
let request = URLRequest(url: URL(string: "https://api.example.com/user/profile")!)
let (data, response) = try await URLSession.shared.authenticatedRequest(request)
```

就这样！库会自动：
- 为请求添加 Bearer Token
- 检测 401 响应
- 刷新令牌
- 重试原始请求

## 高级用法

### 自定义重试条件

```swift
let interceptor = AuthInterceptor(
    tokenProvider: tokenProvider,
    tokenRefresher: refresher,
    shouldRefreshOnResponse: { response in
        // 在 401 或 403 时刷新
        return response.statusCode == 401 || response.statusCode == 403
    },
    shouldClearTokensOnRefreshFailure: { error in
        // 如果刷新返回 401 则清除令牌
        if case NetworkError.unauthorized = error {
            return true
        }
        return false
    }
)
```

### 单个 Session 配置

```swift
let customSession = URLSession(configuration: .default)
customSession.configureInterceptors(
    NetworkInterceptorConfig(
        interceptors: [authInterceptor],
        maxRetryCount: 2
    )
)
```

### 多个拦截器

```swift
struct LoggingInterceptor: RequestInterceptor {
    func adapt(_ request: URLRequest) async throws -> URLRequest {
        print("📤 请求: \(request.url?.absoluteString ?? "")")
        return request
    }
}

URLSession.shared.configureInterceptors(
    NetworkInterceptorConfig(interceptors: [
        LoggingInterceptor(),
        authInterceptor
    ])
)
```

## 架构

```
┌──────────────────────────────────────────────────┐
│              URLSession.authenticatedRequest()    │
└───────────────────────┬──────────────────────────┘
                        │
                        ▼
┌──────────────────────────────────────────────────┐
│           NetworkInterceptorConfig                │
│   (拦截器, 重试策略, 最大重试次数)                   │
└───────────────────────┬──────────────────────────┘
                        │
                        ▼
┌──────────────────────────────────────────────────┐
│              AuthInterceptor                      │
│   adapt(): 注入 Bearer Token                      │
│   retry(): 处理 401, 刷新令牌                      │
└───────────────────────┬──────────────────────────┘
                        │
         ┌──────────────┴──────────────┐
         ▼                             ▼
┌─────────────────────┐    ┌─────────────────────┐
│   TokenProvider     │    │   TokenRefresher    │
│  (读取/存储令牌)      │    │ (Actor: 安全刷新)    │
└─────────────────────┘    └─────────────────────┘
```

## 线程安全

`TokenRefresher` 使用 Swift 的 Actor 模型确保线程安全。当多个请求同时检测到令牌过期时：

1. 第一个请求开始刷新
2. 后续请求等待刷新完成
3. 所有请求使用新令牌重试

这避免了多个同时刷新调用的"惊群效应"问题。

## 系统要求

- iOS 15.0+ / macOS 12.0+ / tvOS 15.0+ / watchOS 8.0+
- Swift 5.9+
- Xcode 15.0+

## 许可证

MIT 许可证。详见 [LICENSE](LICENSE)。

## 贡献

欢迎贡献！请随时提交 Pull Request。
