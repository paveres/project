import Foundation

enum APIError: LocalizedError {
    case server(String)
    case unauthorized
    case network
    case decoding

    var errorDescription: String? {
        switch self {
        case .server(let message): return message
        case .unauthorized: return "Сессия закончилась, войди снова"
        case .network: return "Нет связи с сервером"
        case .decoding: return "Сервер ответил непонятно"
        }
    }
}

/// Запросы к app.mates.wtf.
@MainActor
final class APIClient {
    static let shared = APIClient()
    static let baseURL = URL(string: "https://app.mates.wtf/v1/")!

    var token: String?
    var onUnauthorized: (() -> Void)?

    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 900
        return URLSession(configuration: config)
    }()

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .secondsSince1970
        return decoder
    }()

    // MARK: - Запросы

    func get<T: Decodable>(_ path: String, query: [URLQueryItem] = []) async throws -> T {
        try await send(request("GET", path, query: query))
    }

    func call<T: Decodable>(_ method: String, _ path: String) async throws -> T {
        try await send(request(method, path))
    }

    func json<T: Decodable, Body: Encodable>(_ method: String, _ path: String, body: Body) async throws -> T {
        var request = request(method, path)
        request.httpBody = try JSONEncoder().encode(body)
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        return try await send(request)
    }

    func upload<T: Decodable>(_ method: String, _ path: String, form: MultipartForm) async throws -> T {
        var request = request(method, path)
        request.setValue("multipart/form-data; boundary=\(form.boundary)", forHTTPHeaderField: "Content-Type")
        let file = try form.writeToTemporaryFile()
        defer { try? FileManager.default.removeItem(at: file) }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.upload(for: request, fromFile: file)
        } catch {
            throw APIError.network
        }
        return try decode(data, response)
    }

    // MARK: - Внутреннее

    private func request(_ method: String, _ path: String, query: [URLQueryItem] = []) -> URLRequest {
        var components = URLComponents(url: Self.baseURL.appendingPathComponent(path),
                                       resolvingAgainstBaseURL: false)!
        if !query.isEmpty { components.queryItems = query }
        var request = URLRequest(url: components.url!)
        request.httpMethod = method
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        return request
    }

    private func send<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.network
        }
        return try decode(data, response)
    }

    private func decode<T: Decodable>(_ data: Data, _ response: URLResponse) throws -> T {
        guard let http = response as? HTTPURLResponse else { throw APIError.decoding }

        if !(200..<300).contains(http.statusCode) {
            if http.statusCode == 401, token != nil {
                onUnauthorized?()
                throw APIError.unauthorized
            }
            let message = (try? JSONDecoder().decode(ErrorBody.self, from: data))?.detail
            throw APIError.server(message ?? "Ошибка сервера (\(http.statusCode))")
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding
        }
    }
}

private struct ErrorBody: Decodable {
    let detail: String
}

/// multipart/form-data: пишется во временный файл, чтобы большие видео не держать в памяти.
struct MultipartForm {
    let boundary = "Boundary-\(UUID().uuidString)"

    private enum Source {
        case data(Data)
        case file(URL)
    }

    private struct Part {
        let name: String
        let filename: String?
        let mime: String?
        let source: Source
    }

    private var parts: [Part] = []

    mutating func add(_ name: String, _ value: String) {
        parts.append(Part(name: name, filename: nil, mime: nil, source: .data(Data(value.utf8))))
    }

    mutating func add(_ name: String, filename: String, mime: String, data: Data) {
        parts.append(Part(name: name, filename: filename, mime: mime, source: .data(data)))
    }

    mutating func add(_ name: String, filename: String, mime: String, file: URL) {
        parts.append(Part(name: name, filename: filename, mime: mime, source: .file(file)))
    }

    func writeToTemporaryFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("upload-\(UUID().uuidString)")
        FileManager.default.createFile(atPath: url.path, contents: nil)
        let output = try FileHandle(forWritingTo: url)
        defer { try? output.close() }

        for part in parts {
            var head = "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(part.name)\""
            if let filename = part.filename { head += "; filename=\"\(filename)\"" }
            head += "\r\n"
            if let mime = part.mime { head += "Content-Type: \(mime)\r\n" }
            head += "\r\n"
            try output.write(contentsOf: Data(head.utf8))

            switch part.source {
            case .data(let data):
                try output.write(contentsOf: data)
            case .file(let file):
                let input = try FileHandle(forReadingFrom: file)
                defer { try? input.close() }
                while let chunk = try input.read(upToCount: 1 << 20), !chunk.isEmpty {
                    try output.write(contentsOf: chunk)
                }
            }
            try output.write(contentsOf: Data("\r\n".utf8))
        }
        try output.write(contentsOf: Data("--\(boundary)--\r\n".utf8))
        return url
    }
}
