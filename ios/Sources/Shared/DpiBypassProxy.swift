import Foundation
import Darwin

/// Local userspace SOCKS5 + HTTP CONNECT + Plain HTTP DPI bypass proxy.
/// Splits outbound TLS ClientHello / HTTP Host frames to evade SNI inspection
/// on iOS without external VPN servers or jailbreak.
final class DpiBypassProxy {
    struct Stats {
        var totalConnections: Int = 0
        var splitPackets: Int = 0
    }

    private let port: UInt16
    private let splitPos: Int
    private let splitTlsRecord: Bool
    private let onLog: ((String) -> Void)?
    private let onStatsChanged: ((Stats) -> Void)?

    private let stateLock = NSLock()
    private var running = false
    private var listenSocket: Int32 = -1
    private var stats = Stats()
    private let acceptQueue = DispatchQueue(label: "com.xv71cv.xwire.proxy.accept", qos: .userInitiated)

    init(
        port: UInt16 = 10808,
        splitPos: Int,
        splitTlsRecord: Bool,
        onLog: ((String) -> Void)? = nil,
        onStatsChanged: ((Stats) -> Void)? = nil
    ) {
        self.port = port
        self.splitPos = max(1, splitPos)
        self.splitTlsRecord = splitTlsRecord
        self.onLog = onLog
        self.onStatsChanged = onStatsChanged
    }

    deinit {
        stop()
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
            onLog?("Proxy soketi açılamadı (errno: \(errno))")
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

        guard bindResult == 0 else {
            let err = errno
            Darwin.close(fd)
            stateLock.unlock()
            onLog?("127.0.0.1:\(port) bağlanamadı (errno: \(err))")
            return false
        }

        guard Darwin.listen(fd, 128) == 0 else {
            let err = errno
            Darwin.close(fd)
            stateLock.unlock()
            onLog?("Listen başarısız (errno: \(err))")
            return false
        }

        listenSocket = fd
        running = true
        stats = Stats()
        stateLock.unlock()

        onLog?("DPI Proxy dinlemede: 127.0.0.1:\(port) (splitPos=\(splitPos), tlsRecord=\(splitTlsRecord))")
        DohResolver.shared.prewarmCommonHosts()
        spawnSocketThread { [weak self] in
            self?.acceptLoop(listenFd: fd)
        }
        return true
    }

    private func spawnSocketThread(_ block: @escaping () -> Void) {
        let t = Thread(block: block)
        t.stackSize = 524_288
        t.qualityOfService = .userInitiated
        t.start()
    }

    func stop() {
        stateLock.lock()
        let wasRunning = running
        running = false
        let fd = listenSocket
        listenSocket = -1
        stateLock.unlock()

        if fd >= 0 {
            Darwin.shutdown(fd, SHUT_RDWR)
            Darwin.close(fd)
        }
        if wasRunning {
            onLog?("DPI Proxy durduruldu.")
        }
    }

    private func isRunning() -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return running
    }

    private func recordConnection(splitIncrement: Int = 0) {
        stateLock.lock()
        stats.totalConnections += 1
        stats.splitPackets += splitIncrement
        let snapshot = stats
        stateLock.unlock()
        onStatsChanged?(snapshot)
    }

    private func recordSplit() {
        stateLock.lock()
        stats.splitPackets += 1
        let snapshot = stats
        stateLock.unlock()
        onStatsChanged?(snapshot)
    }

    private func acceptLoop(listenFd: Int32) {
        while isRunning() {
            var clientAddr = sockaddr_storage()
            var clientLen = socklen_t(MemoryLayout<sockaddr_storage>.size)
            let clientFd = withUnsafeMutablePointer(to: &clientAddr) { ptr -> Int32 in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                    Darwin.accept(listenFd, sockPtr, &clientLen)
                }
            }

            if clientFd < 0 {
                if errno == EINTR { continue }
                break
            }

            configureSocket(clientFd)
            spawnSocketThread { [weak self] in
                self?.handleClient(clientFd)
            }
        }
    }

    private func configureSocket(_ fd: Int32) {
        var yes: Int32 = 1
        Darwin.setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        Darwin.setsockopt(fd, IPPROTO_TCP, TCP_NODELAY, &yes, socklen_t(MemoryLayout<Int32>.size))
        var bufSize: Int32 = 262_144
        Darwin.setsockopt(fd, SOL_SOCKET, SO_RCVBUF, &bufSize, socklen_t(MemoryLayout<Int32>.size))
        Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDBUF, &bufSize, socklen_t(MemoryLayout<Int32>.size))
        var rcvTimeout = timeval(tv_sec: 300, tv_usec: 0)
        Darwin.setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &rcvTimeout, socklen_t(MemoryLayout<timeval>.size))
    }

    private func handleClient(_ clientFd: Int32) {
        defer {
            Darwin.shutdown(clientFd, SHUT_RDWR)
            Darwin.close(clientFd)
        }

        guard let firstPeek = readExactOrAvailable(fd: clientFd, maxBytes: 8192) else {
            return
        }

        if firstPeek.first == 0x05 {
            handleSocks5(clientFd: clientFd, initialBytes: firstPeek)
        } else if let text = String(data: firstPeek, encoding: .utf8),
                  text.hasPrefix("CONNECT ") || text.hasPrefix("GET ") || text.hasPrefix("POST ") ||
                  text.hasPrefix("HEAD ") || text.hasPrefix("PUT ") || text.hasPrefix("DELETE ") ||
                  text.hasPrefix("OPTIONS ") {
            handleHttpProxy(clientFd: clientFd, initialBytes: firstPeek)
        }
    }

    // MARK: - SOCKS5

    private func handleSocks5(clientFd: Int32, initialBytes: Data) {
        var buffer = [UInt8](initialBytes)
        if buffer.count < 2 {
            guard let more = readExactOrAvailable(fd: clientFd, maxBytes: 256) else { return }
            buffer.append(contentsOf: more)
        }
        guard buffer.count >= 2 else { return }
        let nMethods = Int(buffer[1])
        while buffer.count < 2 + nMethods {
            guard let more = readExactOrAvailable(fd: clientFd, maxBytes: 256) else { return }
            buffer.append(contentsOf: more)
        }

        guard sendAll(fd: clientFd, bytes: [0x05, 0x00]) else { return }

        guard let reqHeader = readExact(fd: clientFd, count: 4),
              reqHeader[0] == 0x05, reqHeader[1] == 0x01 else {
            return
        }

        let host: String
        switch reqHeader[3] {
        case 0x01: // IPv4
            guard let ip = readExact(fd: clientFd, count: 4) else { return }
            host = ip.map { String($0) }.joined(separator: ".")
        case 0x03: // Domain
            guard let lenArr = readExact(fd: clientFd, count: 1) else { return }
            let len = Int(lenArr[0])
            guard len > 0, let name = readExact(fd: clientFd, count: len),
                  let decoded = String(bytes: name, encoding: .utf8) else { return }
            host = decoded
        case 0x04: // IPv6
            guard let ip6 = readExact(fd: clientFd, count: 16) else { return }
            var strBuf = [CChar](repeating: 0, count: Int(INET6_ADDRSTRLEN))
            var addr6 = in6_addr()
            _ = withUnsafeMutableBytes(of: &addr6) { dst in
                ip6.copyBytes(to: dst.bindMemory(to: UInt8.self))
            }
            guard inet_ntop(AF_INET6, &addr6, &strBuf, socklen_t(INET6_ADDRSTRLEN)) != nil else { return }
            host = String(cString: strBuf)
        default:
            return
        }

        guard let portBytes = readExact(fd: clientFd, count: 2) else { return }
        let targetPort = (UInt16(portBytes[0]) << 8) | UInt16(portBytes[1])

        guard let remoteFd = connectRemote(host: host, port: targetPort) else {
            _ = sendAll(fd: clientFd, bytes: [0x05, 0x05, 0x00, 0x01, 0, 0, 0, 0, 0, 0])
            return
        }
        defer {
            Darwin.shutdown(remoteFd, SHUT_RDWR)
            Darwin.close(remoteFd)
        }

        guard sendAll(fd: clientFd, bytes: [0x05, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0]) else { return }
        recordConnection()
        relayBidirectional(clientFd: clientFd, remoteFd: remoteFd, initialRemotePayload: nil)
    }

    // MARK: - HTTP CONNECT / Plain HTTP

    private func handleHttpProxy(clientFd: Int32, initialBytes: Data) {
        var headerData = initialBytes
        let separator = Data("\r\n\r\n".utf8)

        while headerData.range(of: separator) == nil && headerData.count < 32768 {
            guard let chunk = readExactOrAvailable(fd: clientFd, maxBytes: 4096) else { break }
            headerData.append(chunk)
        }

        guard let sepRange = headerData.range(of: separator),
              let headerText = String(data: headerData.subdata(in: 0..<sepRange.lowerBound), encoding: .utf8) else {
            return
        }

        let lines = headerText.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return }
        let parts = requestLine.split(separator: " ", omittingEmptySubsequences: true)
        guard parts.count >= 2 else { return }

        let method = String(parts[0]).uppercased()
        let target = String(parts[1])
        let trailingBytes = headerData.subdata(in: sepRange.upperBound..<headerData.count)

        if method == "CONNECT" {
            let (host, port) = parseHostPort(target, defaultPort: 443)
            guard !host.isEmpty, let remoteFd = connectRemote(host: host, port: port) else {
                _ = sendAll(fd: clientFd, bytes: Array("HTTP/1.1 502 Bad Gateway\r\n\r\n".utf8))
                return
            }
            defer {
                Darwin.shutdown(remoteFd, SHUT_RDWR)
                Darwin.close(remoteFd)
            }

            guard sendAll(fd: clientFd, bytes: Array("HTTP/1.1 200 Connection Established\r\n\r\n".utf8)) else {
                return
            }
            recordConnection()
            let initialPayload = trailingBytes.isEmpty ? nil : [UInt8](trailingBytes)
            relayBidirectional(clientFd: clientFd, remoteFd: remoteFd, initialRemotePayload: initialPayload)
        } else {
            var hostHeader = ""
            for line in lines.dropFirst() {
                if line.lowercased().hasPrefix("host:") {
                    hostHeader = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
                    break
                }
            }
            let rawHost: String
            if let url = URL(string: target), let urlHost = url.host {
                rawHost = url.port != nil ? "\(urlHost):\(url.port!)" : urlHost
            } else {
                rawHost = hostHeader
            }

            let (host, port) = parseHostPort(rawHost, defaultPort: 80)
            guard !host.isEmpty, let remoteFd = connectRemote(host: host, port: port) else {
                _ = sendAll(fd: clientFd, bytes: Array("HTTP/1.1 502 Bad Gateway\r\n\r\n".utf8))
                return
            }
            defer {
                Darwin.shutdown(remoteFd, SHUT_RDWR)
                Darwin.close(remoteFd)
            }

            recordConnection()
            let rebuiltRequest = rewritePlainHttpRequest(lines: lines, target: target)
            var initialPayload = [UInt8](rebuiltRequest.utf8)
            if !trailingBytes.isEmpty {
                initialPayload.append(contentsOf: trailingBytes)
            }
            relayBidirectional(clientFd: clientFd, remoteFd: remoteFd, initialRemotePayload: initialPayload)
        }
    }

    private func rewritePlainHttpRequest(lines: [String], target: String) -> String {
        guard let first = lines.first else { return "" }
        let parts = first.split(separator: " ", omittingEmptySubsequences: true)
        var outLines: [String] = []
        if parts.count >= 3, let url = URL(string: target), url.scheme != nil {
            let path = url.path.isEmpty ? "/" : url.path
            let query = url.query.map { "?\($0)" } ?? ""
            outLines.append("\(parts[0]) \(path)\(query) \(parts[2])")
        } else {
            outLines.append(first)
        }

        for line in lines.dropFirst() {
            if !line.lowercased().hasPrefix("proxy-connection:") {
                outLines.append(line)
            }
        }
        return outLines.joined(separator: "\r\n") + "\r\n\r\n"
    }

    private func parseHostPort(_ value: String, defaultPort: UInt16) -> (String, UInt16) {
        if value.hasPrefix("["), let closeBracket = value.firstIndex(of: "]") {
            let host = String(value[value.index(after: value.startIndex)..<closeBracket])
            let after = value[value.index(after: closeBracket)...]
            if after.hasPrefix(":"), let p = UInt16(after.dropFirst()) {
                return (host, p)
            }
            return (host, defaultPort)
        }

        let segments = value.split(separator: ":")
        if segments.count == 2, let p = UInt16(segments[1]) {
            return (String(segments[0]), p)
        }
        return (value, defaultPort)
    }

    // MARK: - Upstream TCP Connection

    private static func needsDohResolution(_ host: String) -> Bool {
        let h = host.lowercased()
        return h.contains("discord") || h.contains("roblox") || h.contains("rbxcdn") ||
               h == "dis.gd" || h.hasSuffix(".dis.gd") || h.contains("simulprod") ||
               h == "rbx.com" || h.hasSuffix(".rbx.com")
    }

    private func connectRemote(host: String, port: UInt16) -> Int32? {
        let isIpLiteral = (inet_addr(host) != INADDR_NONE || host.contains(":"))
        var targetHost = host

        if !isIpLiteral {
            if let cached = DohResolver.shared.cachedIPv4(host) {
                targetHost = cached
            } else if Self.needsDohResolution(host) {
                targetHost = DohResolver.shared.resolveIPv4Sync(host, timeout: 1.5) ?? host
            }
        }

        var inAddr = in_addr()
        if inet_pton(AF_INET, targetHost, &inAddr) == 1 {
            let fd = Darwin.socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
            if fd >= 0 {
                configureSocket(fd)
                var tv = timeval(tv_sec: 8, tv_usec: 0)
                Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

                var addr = sockaddr_in()
                addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
                addr.sin_family = sa_family_t(AF_INET)
                addr.sin_port = port.bigEndian
                addr.sin_addr = inAddr

                let res = withUnsafePointer(to: &addr) { ptr -> Int32 in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                        Darwin.connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                    }
                }
                if res == 0 {
                    var zeroTv = timeval(tv_sec: 0, tv_usec: 0)
                    Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &zeroTv, socklen_t(MemoryLayout<timeval>.size))
                    return fd
                }
                Darwin.close(fd)
            }
            return nil
        }

        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM
        hints.ai_protocol = IPPROTO_TCP

        var resultPtr: UnsafeMutablePointer<addrinfo>?
        var status = getaddrinfo(targetHost, String(port), &hints, &resultPtr)

        if status != 0 && !isIpLiteral && targetHost == host {
            if let dohIp = DohResolver.shared.resolveIPv4Sync(host, timeout: 1.5) {
                status = getaddrinfo(dohIp, String(port), &hints, &resultPtr)
            }
        }

        guard status == 0, let firstInfo = resultPtr else {
            return nil
        }
        defer { freeaddrinfo(firstInfo) }

        var cursor: UnsafeMutablePointer<addrinfo>? = firstInfo
        while let info = cursor {
            let fd = Darwin.socket(info.pointee.ai_family, info.pointee.ai_socktype, info.pointee.ai_protocol)
            if fd >= 0 {
                configureSocket(fd)
                var tv = timeval(tv_sec: 10, tv_usec: 0)
                Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

                if Darwin.connect(fd, info.pointee.ai_addr, info.pointee.ai_addrlen) == 0 {
                    var zeroTv = timeval(tv_sec: 0, tv_usec: 0)
                    Darwin.setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &zeroTv, socklen_t(MemoryLayout<timeval>.size))
                    return fd
                }
                Darwin.close(fd)
            }
            cursor = info.pointee.ai_next
        }
        return nil
    }

    // MARK: - Bidirectional Relay + DPI Split

    private func relayBidirectional(clientFd: Int32, remoteFd: Int32, initialRemotePayload: [UInt8]?) {
        let doneSem = DispatchSemaphore(value: 0)

        spawnSocketThread { [weak self] in
            self?.pipeWithDpiSplit(from: clientFd, to: remoteFd, initialBytes: initialRemotePayload)
            Darwin.shutdown(remoteFd, SHUT_WR)
            doneSem.signal()
        }

        pipeRaw(from: remoteFd, to: clientFd)
        Darwin.shutdown(clientFd, SHUT_WR)
        doneSem.wait()
    }

    private func readCompleteFirstTlsRecord(from srcFd: Int32, seed: [UInt8]) -> [UInt8] {
        var buf = seed
        guard buf.count >= 2, buf[0] == 0x16, buf[1] == 0x03 else {
            return buf
        }

        var tmp = [UInt8](repeating: 0, count: 4096)
        while buf.count < 5 && isRunning() {
            let n = tmp.withUnsafeMutableBytes { ptr in
                Darwin.recv(srcFd, ptr.baseAddress, ptr.count, 0)
            }
            if n <= 0 { return buf }
            buf.append(contentsOf: tmp[0..<n])
        }

        let recLen = (Int(buf[3]) << 8) | Int(buf[4])
        guard recLen > 0, recLen <= 16384 else {
            return buf
        }
        let expectedTotal = 5 + recLen
        while buf.count < expectedTotal && isRunning() {
            let n = tmp.withUnsafeMutableBytes { ptr in
                Darwin.recv(srcFd, ptr.baseAddress, ptr.count, 0)
            }
            if n <= 0 { break }
            buf.append(contentsOf: tmp[0..<n])
        }
        return buf
    }

    private func pipeWithDpiSplit(from srcFd: Int32, to dstFd: Int32, initialBytes: [UInt8]?) {
        var firstPacket = true

        if let initial = initialBytes, !initial.isEmpty {
            firstPacket = false
            let fullInitial = readCompleteFirstTlsRecord(from: srcFd, seed: initial)
            if !sendWithSplit(fullInitial, to: dstFd) {
                return
            }
        }

        var buffer = [UInt8](repeating: 0, count: 16384)
        while isRunning() {
            let n = buffer.withUnsafeMutableBytes { ptr in
                Darwin.recv(srcFd, ptr.baseAddress, ptr.count, 0)
            }
            if n <= 0 { break }

            let slice = Array(buffer[0..<n])
            if firstPacket {
                firstPacket = false
                let fullFirst = readCompleteFirstTlsRecord(from: srcFd, seed: slice)
                if !sendWithSplit(fullFirst, to: dstFd) { break }
            } else {
                if !sendAll(fd: dstFd, bytes: slice) { break }
            }
        }
    }

    private func sendWithSplit(_ bytes: [UInt8], to dstFd: Int32) -> Bool {
        let count = bytes.count
        guard count > splitPos + 5 else {
            return sendAll(fd: dstFd, bytes: bytes)
        }

        // TLS Handshake record: 0x16 0x03 0x01..0x04 <len_hi> <len_lo>
        if splitTlsRecord && count >= 6 && bytes[0] == 0x16 && bytes[1] == 0x03 {
            let recordLen = (Int(bytes[3]) << 8) | Int(bytes[4])
            if recordLen > 0 && 5 + recordLen <= count && recordLen > splitPos {
                let payload = Array(bytes[5..<(5 + recordLen)])
                let trailing = (5 + recordLen < count) ? Array(bytes[(5 + recordLen)..<count]) : []

                if let sni = findTlsSniRange(payload), (sni.end - sni.start) >= 4 {
                    var rawCuts: [Int] = [0]
                    if sni.start > 2 { rawCuts.append(2) }
                    if sni.start > 0 { rawCuts.append(sni.start) }
                    for idx in stride(from: sni.start + 2, to: sni.end, by: 4) {
                        rawCuts.append(idx)
                    }
                    rawCuts.append(sni.end)
                    rawCuts.append(recordLen)

                    var cuts: [Int] = []
                    for c in rawCuts {
                        if c >= 0 && c <= recordLen && (cuts.last == nil || c > cuts.last!) {
                            cuts.append(c)
                        }
                    }

                    recordSplit()
                    for idx in 0..<(cuts.count - 1) {
                        let start = cuts[idx]
                        let end = cuts[idx + 1]
                        let segLen = end - start
                        guard segLen > 0 else { continue }
                        let hdr: [UInt8] = [
                            bytes[0], bytes[1], bytes[2],
                            UInt8((segLen >> 8) & 0xFF), UInt8(segLen & 0xFF)
                        ]
                        guard sendAll(fd: dstFd, bytes: hdr + Array(payload[start..<end])) else {
                            return false
                        }
                        if idx == 0 && cuts.count > 2 {
                            usleep(80)
                        }
                    }
                    if !trailing.isEmpty {
                        return sendAll(fd: dstFd, bytes: trailing)
                    }
                    return true
                }

                let cut = min(max(1, splitPos), recordLen - 1)
                let part1Payload = Array(payload[0..<cut])
                let part2Payload = Array(payload[cut..<recordLen])

                let header1: [UInt8] = [bytes[0], bytes[1], bytes[2], UInt8((cut >> 8) & 0xFF), UInt8(cut & 0xFF)]
                let remLen = recordLen - cut
                let header2: [UInt8] = [bytes[0], bytes[1], bytes[2], UInt8((remLen >> 8) & 0xFF), UInt8(remLen & 0xFF)]

                recordSplit()
                guard sendAll(fd: dstFd, bytes: header1 + part1Payload) else { return false }
                usleep(400)
                guard sendAll(fd: dstFd, bytes: header2 + part2Payload) else { return false }
                if !trailing.isEmpty {
                    return sendAll(fd: dstFd, bytes: trailing)
                }
                return true
            }
        }

        // Fallback: TCP segmentation split
        let cut = min(max(1, splitPos), count - 1)
        recordSplit()
        guard sendAll(fd: dstFd, bytes: Array(bytes[0..<cut])) else { return false }
        usleep(400)
        return sendAll(fd: dstFd, bytes: Array(bytes[cut..<count]))
    }

    private func findTlsSniRange(_ payload: [UInt8]) -> (start: Int, end: Int)? {
        // Handshake type 0x01 = ClientHello, header = 4 bytes, client_version(2) + random(32) = 38
        guard payload.count > 44, payload[0] == 0x01 else { return nil }
        var pos = 38
        guard pos < payload.count else { return nil }
        let sessionIdLen = Int(payload[pos])
        pos += 1 + sessionIdLen
        guard pos + 2 <= payload.count else { return nil }
        let cipherSuitesLen = (Int(payload[pos]) << 8) | Int(payload[pos + 1])
        pos += 2 + cipherSuitesLen
        guard pos + 1 <= payload.count else { return nil }
        let compMethodsLen = Int(payload[pos])
        pos += 1 + compMethodsLen
        guard pos + 2 <= payload.count else { return nil }
        let extensionsLen = (Int(payload[pos]) << 8) | Int(payload[pos + 1])
        pos += 2
        let extensionsEnd = min(payload.count, pos + extensionsLen)

        while pos + 4 <= extensionsEnd {
            let extType = (Int(payload[pos]) << 8) | Int(payload[pos + 1])
            let extLen = (Int(payload[pos + 2]) << 8) | Int(payload[pos + 3])
            pos += 4
            guard pos + extLen <= extensionsEnd else { break }
            if extType == 0x0000, extLen >= 5 {
                let sniNameLen = (Int(payload[pos + 3]) << 8) | Int(payload[pos + 4])
                let nameStart = pos + 5
                let nameEnd = min(pos + extLen, nameStart + sniNameLen)
                if nameEnd - nameStart >= 4 {
                    return (nameStart, nameEnd)
                }
            }
            pos += extLen
        }
        return nil
    }

    private func pipeRaw(from srcFd: Int32, to dstFd: Int32) {
        var buffer = [UInt8](repeating: 0, count: 65536)
        while isRunning() {
            let n = buffer.withUnsafeMutableBytes { ptr in
                Darwin.recv(srcFd, ptr.baseAddress, ptr.count, 0)
            }
            if n <= 0 { break }
            if !sendAll(fd: dstFd, bytes: Array(buffer[0..<n])) { break }
        }
    }

    // MARK: - Low-level Socket I/O

    private func readExactOrAvailable(fd: Int32, maxBytes: Int) -> Data? {
        var buffer = [UInt8](repeating: 0, count: maxBytes)
        let n = buffer.withUnsafeMutableBytes { ptr in
            Darwin.recv(fd, ptr.baseAddress, ptr.count, 0)
        }
        if n <= 0 { return nil }
        return Data(buffer[0..<n])
    }

    private func readExact(fd: Int32, count: Int) -> [UInt8]? {
        var out = [UInt8](repeating: 0, count: count)
        var offset = 0
        while offset < count {
            let n = out.withUnsafeMutableBytes { ptr in
                Darwin.recv(fd, ptr.baseAddress!.advanced(by: offset), count - offset, 0)
            }
            if n <= 0 { return nil }
            offset += n
        }
        return out
    }

    private func sendAll(fd: Int32, bytes: [UInt8]) -> Bool {
        var offset = 0
        let total = bytes.count
        while offset < total {
            let n = bytes.withUnsafeBytes { ptr in
                Darwin.send(fd, ptr.baseAddress!.advanced(by: offset), total - offset, 0)
            }
            if n <= 0 {
                if errno == EINTR { continue }
                return false
            }
            offset += n
        }
        return true
    }
}
