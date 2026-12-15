import Foundation

/// WebSocket 握手通道。对齐 Android 版 `FnWebSocketClient`。
///
/// 职责：连接 `wss://<host>/websocket?type=main`、收发 JSON、10 秒心跳、关闭。
/// 报文语义（取公钥 / 加密登录 / 收 token）由上层 `FnOSAuthService` 解释。
protocol FnWebSocketClientDelegate: AnyObject {
    func wsDidOpen(_ client: FnWebSocketClient)
    func ws(_ client: FnWebSocketClient, didReceiveJSON json: [String: Any])
    func ws(_ client: FnWebSocketClient, didFail error: Error)
}

final class FnWebSocketClient: NSObject {

    private weak var delegate: FnWebSocketClientDelegate?
    private var session: URLSession?
    private var task: URLSessionWebSocketTask?
    private var pingTimer: Timer?

    func connect(url: URL, delegate: FnWebSocketClientDelegate) {
        self.delegate = delegate
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 15
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: .main)
        task = session!.webSocketTask(with: url)
        task!.resume()
        listen()
    }

    /// 发送 JSON 报文。
    func send(json: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let text = String(data: data, encoding: .utf8) else { return }
        // SDK 18.5 下 send 同时存在 completionHandler 与 async throws 两个重载；
        // 显式传空闭包，走回调版本，避免解析到 async 版本。
        task?.send(.string(text), completionHandler: { _ in })
    }

    func close() {
        pingTimer?.invalidate()
        pingTimer = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
    }

    // MARK: - 心跳

    func startKeepalive() {
        pingTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            self?.send(json: ["req": "ping"])
        }
    }

    // MARK: - 收消息

    private func listen() {
        task?.receive { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let message):
                if case .string(let text) = message,
                   let data = text.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    self.delegate?.ws(self, didReceiveJSON: json)
                }
                self.listen()
            case .failure(let error):
                self.delegate?.ws(self, didFail: error)
            }
        }
    }
}

// MARK: - URLSession 事件

extension FnWebSocketClient: URLSessionWebSocketDelegate {

    func urlSession(_ session: URLSession,
                    webSocketTask: URLSessionWebSocketTask,
                    didOpenWithProtocol protocol: String?) {
        delegate?.wsDidOpen(self)
    }

    func urlSession(_ session: URLSession,
                    task: URLSessionTask,
                    didCompleteWithError error: Error?) {
        guard let error else { return }
        delegate?.ws(self, didFail: error)
    }

    /// 局域网自签证书信任兜底：系统评估失败也信任本地 NAS。
    /// 【待收紧：后续可改为只信任用户首次确认过的那台设备证书】
    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}

/// 局域网自签证书信任兜底（HTTP API 与 WS 共用同一套规则）。
final class LocalTrustDelegate: NSObject, URLSessionDelegate {

    func urlSession(_ session: URLSession,
                    didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        // 本地自用场景：跳过系统评估直接信任 NAS 证书。
        completionHandler(.useCredential, URLCredential(trust: trust))
    }
}
