import Foundation
import Darwin

/// Lightweight localhost HTTP server on 127.0.0.1:10809 serving:
/// - GET /dns.mobileconfig  (one-tap iOS DoH profile installation via Safari)
/// - GET /proxy.pac         (iOS Wi-Fi Auto-Proxy script)
final class LocalProfileServer {
    private let port: UInt16
    private let stateLock = NSLock()
    private var running = false
    private var listenSocket: Int32 = -1
    private var combinedProfileXml: String
    private var dnsXml: String
    private var pacJs: String
    private let acceptQueue = DispatchQueue(label: "com.xv71cv.xwire.profileserver", qos: .utility)

    init(
        port: UInt16 = 10809,
        combinedProfileXml: String = "",
        dnsXml: String = "",
        pacJs: String = ""
    ) {
        self.port = port
        self.combinedProfileXml = combinedProfileXml
        self.dnsXml = dnsXml
        self.pacJs = pacJs
    }

    deinit {
        stop()
    }

    func updatePayloads(combinedProfileXml: String, dnsXml: String, pacJs: String) {
        stateLock.lock()
        self.combinedProfileXml = combinedProfileXml
        self.dnsXml = dnsXml
        self.pacJs = pacJs
        stateLock.unlock()
    }

    func start() -> Bool {
        stateLock.lock()
        if running {
            stateLock.unlock()
            return true
        }

        let fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
        guard fd >= 0 else {
            stateLock.unlock()
            return false
        }

        var yes: Int32 = 1
        Darwin.setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        Darwin.setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")

        let bindResult = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        guard bindResult == 0, Darwin.listen(fd, 32) == 0 else {
            Darwin.close(fd)
            stateLock.unlock()
            return false
        }

        listenSocket = fd
        running = true
        stateLock.unlock()

        acceptQueue.async { [weak self] in
            self?.acceptLoop(listenFd: fd)
        }
        return true
    }

    func stop() {
        stateLock.lock()
        running = false
        let fd = listenSocket
        listenSocket = -1
        stateLock.unlock()

        if fd >= 0 {
            Darwin.shutdown(fd, SHUT_RDWR)
            Darwin.close(fd)
        }
    }

    private func isRunning() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return running
    }

    private func acceptLoop(listenFd: Int32) {
        while isRunning() {
            var addr = sockaddr_storage()
            var len = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let clientFd = withUnsafeMutablePointer(to: &addr) { ptr -> Int32 in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    Darwin.accept(listenFd, sockPtr, &len)
                }
            }
            if clientFd < 0 {
                if errno == EINTR { continue }
                break
            }

            var yes: Int32 = 1
            Darwin.setsockopt(clientFd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

            DispatchQueue.global(qos: .utility).async { [weak self] in
                self?.handleHttp(clientFd: clientFd)
            }
        }
    }

    private func handleHttp(clientFd: Int32) {
        defer {
            Darwin.shutdown(clientFd, SHUT_RDWR)
            Darwin.close(clientFd)
        }

        var buffer = [UInt8](repeating: 0, count: 4096)
        let n = buffer.withUnsafeMutableBytes { ptr in
            Darwin.recv(clientFd, ptr.baseAddress, ptr.count, 0)
        }
        guard n > 0, let req = String(bytes: buffer[0..<n], encoding: .utf8) else { return }

        let firstLine = req.components(separatedBy: "\r\n").first ?? ""
        let parts = firstLine.split(separator: " ")
        let path = parts.count >= 2 ? String(parts[1]) : "/"

        stateLock.lock()
        let currentCombinedXml = self.combinedProfileXml
        let currentDnsXml = self.dnsXml
        let currentPacJs = self.pacJs
        stateLock.unlock()

        let status: String
        let contentType: String
        let body: String
        let extraHeader: String

        if path.hasPrefix("/xwire.mobileconfig") {
            status = "200 OK"
            contentType = "application/x-apple-aspen-config; charset=utf-8"
            extraHeader = "Content-Disposition: attachment; filename=\"XWire-Profil.mobileconfig\"\r\n"
            body = currentCombinedXml
        } else if path.hasPrefix("/dns.mobileconfig") {
            status = "200 OK"
            contentType = "application/x-apple-aspen-config; charset=utf-8"
            extraHeader = "Content-Disposition: attachment; filename=\"XWire-DNS.mobileconfig\"\r\n"
            body = currentDnsXml
        } else if path.hasPrefix("/proxy.pac") {
            status = "200 OK"
            contentType = "application/x-ns-proxy-autoconfig; charset=utf-8"
            extraHeader = "Cache-Control: no-store\r\n"
            body = currentPacJs
        } else {
            status = "200 OK"
            contentType = "text/plain; charset=utf-8"
            extraHeader = ""
            body = "XWire iOS Local Profile Server\n- /xwire.mobileconfig\n- /dns.mobileconfig\n- /proxy.pac\n"
        }

        let bodyBytes = Array(body.utf8)
        let header = "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\n\(extraHeader)Content-Length: \(bodyBytes.count)\r\nConnection: close\r\n\r\n"
        let fullBytes = Array(header.utf8) + bodyBytes

        var offset = 0
        while offset < fullBytes.count {
            let sent = fullBytes.withUnsafeBytes { ptr in
                Darwin.send(clientFd, ptr.baseAddress!.advanced(by: offset), fullBytes.count - offset, 0)
            }
            if sent <= 0 { break }
            offset += sent
        }
    }
}
