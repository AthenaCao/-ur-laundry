//
//  LaundryService.swift
//  UR Laundry
//
//  Milestone 8.4: the app-side networking client for the custom FastAPI server.
//  Talks to the shared backend over HTTP (claim / pickup / nudge / state) and
//  listens for live changes on the /ws WebSocket. This file is standalone — it is
//  wired into `LaundryStore` in step 8.5, and server-URL config / reconnect /
//  offline fallback come in step 8.6.
//
//  The server contract lives in docs/SERVER_API.md.
//

import Foundation

// MARK: - Server configuration

/// The server address, persisted in `UserDefaults` so it survives launches and can
/// be pointed at the Mac's LAN address from a physical device (step 8.6). Defaults
/// to the simulator-friendly localhost.
enum ServerSettings {
    static let defaultBaseURLString = "http://localhost:8000"
    private static let key = "serverBaseURL"

    static var baseURLString: String {
        get { UserDefaults.standard.string(forKey: key) ?? defaultBaseURLString }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// The configured base URL, falling back to the default if it can't be parsed.
    static var baseURL: URL {
        URL(string: baseURLString) ?? URL(string: defaultBaseURLString)!
    }
}

// MARK: - Wire DTOs

// These mirror the server's JSON exactly. They are deliberately separate from the
// app's `Machine` / `Building` value types: the server keys machines by the stable
// (building, kind, number) triple and never sends the app's per-launch `id` or the
// derived `remainingSeconds`. `MachineKind` / `MachineStatus` are reused because
// their raw values ("washer"/"dryer", "free"/"inUse"/"finished") already match.

/// One machine as sent by the server.
struct MachineDTO: Decodable, Sendable, Hashable {
    let kind: MachineKind
    let number: Int
    let status: MachineStatus
    let occupantDisplayName: String?
    let cycleEndsAt: Date?
    let finishedAt: Date?
}

/// One building and its machines as sent by the server.
struct BuildingDTO: Decodable, Sendable, Hashable {
    let name: String
    let machines: [MachineDTO]
}

/// The full snapshot returned by `GET /state` and the first WebSocket message.
struct SnapshotDTO: Decodable, Sendable, Hashable {
    let buildings: [BuildingDTO]
}

// MARK: - Live events

/// A decoded WebSocket event pushed by the server (see docs/SERVER_API.md).
enum LaundryEvent: Sendable, Hashable {
    /// Full state, sent once on connect.
    case snapshot([BuildingDTO])
    /// A single machine changed (claim / pickup / auto-finish).
    case machineUpdated(building: String, machine: MachineDTO)
    /// Someone nudged the owner of a finished, past-grace machine.
    case nudge(building: String, kind: MachineKind, number: Int, occupant: String?)
}

// MARK: - Errors

enum LaundryServiceError: Error, Sendable {
    /// The base URL couldn't be turned into a request/WebSocket URL.
    case invalidURL
    /// The response wasn't an HTTP response.
    case notHTTP
    /// The server returned a non-2xx status, with its `{"detail": …}` message.
    case server(status: Int, detail: String)
    /// A WebSocket event had an unrecognized `type`.
    case unknownEvent(String)
}

// MARK: - Service

/// Stateless client for the UR Laundry server. One instance can be shared; every
/// call opens its own request, and `events()` opens its own WebSocket.
final class LaundryService: Sendable {
    let baseURL: URL
    private let session: URLSession

    init(baseURL: URL = ServerSettings.baseURL,
         session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    // MARK: REST

    /// Full snapshot of every building and machine.
    func fetchState() async throws -> [BuildingDTO] {
        let snapshot: SnapshotDTO = try await get("/state")
        return snapshot.buildings
    }

    /// Claim a free machine and start a `minutes`-long cycle. Returns the machine.
    func claim(building: String, kind: MachineKind, number: Int,
               displayName: String, minutes: Int) async throws -> MachineDTO {
        try await post("/claim", body: ClaimRequest(
            building: building, kind: kind.rawValue, number: number,
            displayName: displayName, minutes: minutes))
    }

    /// Return a non-free machine to `free`. Returns the machine.
    func pickup(building: String, kind: MachineKind, number: Int) async throws -> MachineDTO {
        try await post("/pickup", body: MachineRefRequest(
            building: building, kind: kind.rawValue, number: number))
    }

    /// Nudge the owner of a finished, past-grace machine. Throws if not nudgeable.
    func nudge(building: String, kind: MachineKind, number: Int,
               fromDisplayName: String) async throws {
        let _: NudgeResponse = try await post("/nudge", body: NudgeRequest(
            building: building, kind: kind.rawValue, number: number,
            fromDisplayName: fromDisplayName))
    }

    // MARK: WebSocket

    /// Connects to `/ws` and yields decoded events until the connection closes or
    /// errors. The first event is a `.snapshot`. Cancelling the consuming task (or
    /// the stream terminating) closes the socket. Reconnect is added in step 8.6.
    func events() -> AsyncThrowingStream<LaundryEvent, Error> {
        AsyncThrowingStream { continuation in
            guard let url = webSocketURL else {
                continuation.finish(throwing: LaundryServiceError.invalidURL)
                return
            }
            let task = session.webSocketTask(with: url)
            task.resume()

            let receiver = Task {
                do {
                    while !Task.isCancelled {
                        let message = try await task.receive()
                        let data: Data
                        switch message {
                        case .string(let text): data = Data(text.utf8)
                        case .data(let bytes): data = bytes
                        @unknown default: continue
                        }
                        continuation.yield(try Self.decodeEvent(from: data))
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                receiver.cancel()
                task.cancel(with: .goingAway, reason: nil)
            }
        }
    }

    /// `/ws` URL derived from `baseURL` (http→ws, https→wss).
    private var webSocketURL: URL? {
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        else { return nil }
        switch components.scheme {
        case "https": components.scheme = "wss"
        default: components.scheme = "ws"
        }
        components.path = "/ws"
        return components.url
    }

    // MARK: Request plumbing

    private func get<Response: Decodable>(_ path: String) async throws -> Response {
        guard let url = URL(string: path, relativeTo: baseURL) else {
            throw LaundryServiceError.invalidURL
        }
        let (data, response) = try await session.data(from: url)
        try Self.validate(response, data: data)
        return try Self.decoder().decode(Response.self, from: data)
    }

    private func post<Body: Encodable, Response: Decodable>(
        _ path: String, body: Body) async throws -> Response {
        guard let url = URL(string: path, relativeTo: baseURL) else {
            throw LaundryServiceError.invalidURL
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await session.data(for: request)
        try Self.validate(response, data: data)
        return try Self.decoder().decode(Response.self, from: data)
    }

    /// Throws `.server` for any non-2xx status, surfacing the server's `detail`.
    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw LaundryServiceError.notHTTP
        }
        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.detail
                ?? "HTTP \(http.statusCode)"
            throw LaundryServiceError.server(status: http.statusCode, detail: detail)
        }
    }

    /// Decoder configured for the server's ISO-8601 (with-offset) timestamps.
    private static func decoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private static func decodeEvent(from data: Data) throws -> LaundryEvent {
        let envelope = try decoder().decode(EventEnvelope.self, from: data)
        switch envelope.type {
        case "snapshot":
            return .snapshot(envelope.buildings ?? [])
        case "machineUpdated":
            guard let building = envelope.building, let machine = envelope.machine else {
                throw LaundryServiceError.unknownEvent(envelope.type)
            }
            return .machineUpdated(building: building, machine: machine)
        case "nudge":
            guard let building = envelope.building, let kind = envelope.kind,
                  let number = envelope.number else {
                throw LaundryServiceError.unknownEvent(envelope.type)
            }
            return .nudge(building: building, kind: kind, number: number,
                          occupant: envelope.occupant)
        default:
            throw LaundryServiceError.unknownEvent(envelope.type)
        }
    }
}

// MARK: - Wire request/response bodies

private struct ClaimRequest: Encodable {
    let building: String
    let kind: String
    let number: Int
    let displayName: String
    let minutes: Int
}

private struct MachineRefRequest: Encodable {
    let building: String
    let kind: String
    let number: Int
}

private struct NudgeRequest: Encodable {
    let building: String
    let kind: String
    let number: Int
    let fromDisplayName: String
}

private struct NudgeResponse: Decodable {
    let ok: Bool
    let occupant: String?
}

private struct ErrorResponse: Decodable {
    let detail: String
}

/// All possible fields across the WebSocket event shapes; the present ones depend
/// on `type` (see docs/SERVER_API.md).
private struct EventEnvelope: Decodable {
    let type: String
    let buildings: [BuildingDTO]?
    let building: String?
    let machine: MachineDTO?
    let kind: MachineKind?
    let number: Int?
    let occupant: String?
}
