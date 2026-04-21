import Foundation
import Network

enum LatencyProbe {
    static func measure(host: String, port: UInt16, timeoutSeconds: TimeInterval, completion: @escaping (Int?) -> Void) {
        let connection = NWConnection(host: NWEndpoint.Host(host), port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        let queue = DispatchQueue(label: "lightnet.latency.probe")

        let start = Date()
        var finished = false

        let timeout = DispatchSource.makeTimerSource(queue: queue)
        timeout.schedule(deadline: .now() + timeoutSeconds)
        timeout.setEventHandler {
            guard !finished else { return }
            finished = true
            connection.cancel()
            completion(nil)
        }
        timeout.resume()

        connection.stateUpdateHandler = { state in
            switch state {
            case .ready:
                guard !finished else { return }
                finished = true
                let ms = Int(Date().timeIntervalSince(start) * 1000)
                connection.cancel()
                completion(ms)
            case .failed, .cancelled:
                guard !finished else { return }
                finished = true
                completion(nil)
            default:
                break
            }
        }

        connection.start(queue: queue)
    }
}
