import Foundation

struct SetObjectiveMessage: Codable {
    let type: String = "setObjective"
    let text: String
}

final class NDJSONClient {
    private let proc = Process()
    private let stdinPipe = Pipe()
    private let stdoutPipe = Pipe()
    private let stderrPipe = Pipe()

    private var readBuffer = Data()
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    // Track pending requests by id
    private var pending: [String: (Result<Any, Error>) -> Void] = [:]
    private let queue = DispatchQueue(label: "ndjson.client.queue")

    struct RPCError: Error, CustomStringConvertible {
        let message: String
        var description: String { message }
    }

    init(bunPath: String, scriptPath: String, workingDir: String? = nil) throws {
        // Launch: bun run <scriptPath>
        proc.executableURL = URL(fileURLWithPath: bunPath)

        proc.arguments = ["run", scriptPath]

        if let wd = workingDir {
            proc.currentDirectoryURL = URL(fileURLWithPath: wd)
        }

        proc.standardInput = stdinPipe
        proc.standardOutput = stdoutPipe
        proc.standardError = stderrPipe

        try proc.run()
        
        startReadingStdout()
        startReadingStderr()
    }
    
    

    
    func stop() {
          stdoutPipe.fileHandleForReading.readabilityHandler = nil
          stderrPipe.fileHandleForReading.readabilityHandler = nil
          if proc.isRunning {
              proc.terminate()
          }
      }

      deinit { stop() }

    func send(method: String, params: Any? = nil, completion: @escaping (Result<Any, Error>) -> Void) {
        let id = UUID().uuidString

        queue.async {
            self.pending[id] = completion
        }

        var obj: [String: Any] = ["id": id, "method": method]
        if let params = params {
            obj["params"] = params
        }

        do {
            let data = try JSONSerialization.data(withJSONObject: obj, options: [])
            var line = data
            line.append(0x0A) // "\n"

            stdinPipe.fileHandleForWriting.write(line)
            // fileHandleForWriting.synchronizeFile() // usually not needed
            completion(.success("Nice!"))
        } catch {
            queue.async {
                self.pending.removeValue(forKey: id)
            }
            completion(.failure(error))
        }
    }

    private func startReadingStdout() {
        let handle = stdoutPipe.fileHandleForReading

        handle.readabilityHandler = { [weak self] h in
            guard let self else { return }
            let chunk = h.availableData
            if chunk.isEmpty { return } // EOF
            self.queue.async {
                self.readBuffer.append(chunk)
                self.drainLines()
            }
        }
    }

    private func startReadingStderr() {
        let handle = stderrPipe.fileHandleForReading
        handle.readabilityHandler = { h in
            let chunk = h.availableData
            if chunk.isEmpty { return }
            if let s = String(data: chunk, encoding: .utf8) {
                // Useful when debugging your Bun server.
                fputs("[bun stderr] \(s)", stderr)
            }
        }
    }

    private func drainLines() {
        while let nlRange = readBuffer.firstRange(of: Data([0x0A])) { // "\n"
            let lineData = readBuffer.subdata(in: readBuffer.startIndex..<nlRange.lowerBound)
            readBuffer.removeSubrange(readBuffer.startIndex..<nlRange.upperBound)

            guard !lineData.isEmpty else { continue }
            guard let line = String(data: lineData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !line.isEmpty else { continue }

            handleLine(line)
        }
    }

    private func handleLine(_ line: String) {
        guard let data = line.data(using: .utf8) else { return }

        // Response shape expected from your Bun server:
        // { id, ok: true, result } OR { id, ok: false, error: { message, code? } }
        do {
            let obj = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any]
            guard let obj else { return }

            let id = obj["id"] as? String ?? String(describing: obj["id"] ?? "")
            let ok = (obj["ok"] as? Bool) ?? false

            let callback = pending.removeValue(forKey: id)
            guard let callback else {
                // Unknown id or notification response; ignore or log
                return
            }

            if ok {
                callback(.success(obj["result"] ?? NSNull()))
            } else {
                let errObj = obj["error"] as? [String: Any]
                let msg = (errObj?["message"] as? String) ?? "unknown error"
                callback(.failure(RPCError(message: msg)))
            }
        } catch {
            // Bad response line; you might want to log it
            // print("bad line: \(line)")
        }
    }
}
