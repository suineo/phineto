import Foundation

/// 网络层统一错误。
enum APIError: Error {
    case invalidURL
    case httpStatus(Int, Data)
    case noData
    case transport(Error)
}

/// NAS 接口请求封装。
///
/// 职责只有三件：拼 URL / 塞鉴权头 / 把结果回成 `Result<Data, APIError>`。
/// JSON 解码由 Repository 层按模型做，这里不认识业务字段。
final class APIClient {

    private let session: URLSession
    let baseURL: URL

    /// 登录后拿到的 accesstoken；图片流只需要它，不需要 authx。
    var token: String?

    init(baseURL: URL, session: URLSession? = nil) {
        self.baseURL = baseURL
        if let session {
            self.session = session
        } else {
            let cfg = URLSessionConfiguration.default
            cfg.timeoutIntervalForRequest = 15
            self.session = URLSession(configuration: cfg,
                                      delegate: LocalTrustDelegate(),
                                      delegateQueue: .main)
        }
    }

    // MARK: - 请求入口

    func get(path: String,
             query: [String: String] = [:],
             completion: @escaping (Result<Data, APIError>) -> Void) {
        send(path: path, method: "GET", query: query, body: nil, completion: completion)
    }

    func post(path: String,
              query: [String: String] = [:],
              body: Data?,
              completion: @escaping (Result<Data, APIError>) -> Void) {
        send(path: path, method: "POST", query: query, body: body, completion: completion)
    }

    // MARK: - 内部

    private func send(path: String,
                      method: String,
                      query: [String: String],
                      body: Data?,
                      completion: @escaping (Result<Data, APIError>) -> Void) {
        guard var components = URLComponents(
            url: baseURL.appendingPathComponent(path),
            resolvingAgainstBaseURL: false
        ) else {
            completion(.failure(.invalidURL))
            return
        }

        if !query.isEmpty {
            components.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = components.url else {
            completion(.failure(.invalidURL))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = token {
            request.setValue(token, forHTTPHeaderField: "accesstoken")
        }
        request.setValue(
            AuthXSigner.makeHeader(path: path, method: method, query: query, body: body),
            forHTTPHeaderField: "authx"
        )
        request.httpBody = body

        let task = session.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(.transport(error)))
                return
            }
            guard let http = response as? HTTPURLResponse else {
                completion(.failure(.noData))
                return
            }
            guard (200...299).contains(http.statusCode) else {
                completion(.failure(.httpStatus(http.statusCode, data ?? Data())))
                return
            }
            guard let data = data else {
                completion(.failure(.noData))
                return
            }
            completion(.success(data))
        }
        task.resume()
    }
}
