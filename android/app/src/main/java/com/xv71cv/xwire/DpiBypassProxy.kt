package com.xv71cv.xwire

import java.io.InputStream
import java.io.OutputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Local userspace SOCKS5 + HTTP CONNECT DPI bypass proxy.
 * Splits outbound TLS ClientHello / HTTP Host frames to evade SNI inspection
 * without external VPN servers or root permissions.
 */
class DpiBypassProxy(
    private val port: Int,
    private val splitPos: Int,
    private val splitTlsRecord: Boolean,
    private val protectSocket: (Socket) -> Boolean
) {
    private val running = AtomicBoolean(false)
    private var serverSocket: ServerSocket? = null
    private val pool: ExecutorService = Executors.newCachedThreadPool()

    fun start() {
        if (!running.compareAndSet(false, true)) return
        pool.execute {
            try {
                serverSocket = ServerSocket(port, 64, InetAddress.getByName("127.0.0.1"))
                while (running.get()) {
                    val client = serverSocket?.accept() ?: break
                    pool.execute { handleClient(client) }
                }
            } catch (_: Exception) {
            }
        }
    }

    fun stop() {
        running.set(false)
        try { serverSocket?.close() } catch (_: Exception) {}
        pool.shutdownNow()
    }

    private fun handleClient(client: Socket) {
        try {
            client.tcpNoDelay = true
            val inp = client.getInputStream()
            val out = client.getOutputStream()

            // Minimal SOCKS5 handshake (No Auth)
            val ver = inp.read()
            if (ver != 0x05) { client.close(); return }
            val nMethods = inp.read()
            if (nMethods > 0) inp.read(ByteArray(nMethods))
            out.write(byteArrayOf(0x05, 0x00))
            out.flush()

            val header = ByteArray(4)
            if (inp.read(header) < 4 || header[1].toInt() != 0x01) { client.close(); return }

            val host = when (header[3].toInt()) {
                0x01 -> {
                    val ip = ByteArray(4)
                    inp.read(ip)
                    InetAddress.getByAddress(ip).hostAddress ?: ""
                }
                0x03 -> {
                    val len = inp.read()
                    val name = ByteArray(len)
                    inp.read(name)
                    String(name, Charsets.UTF_8)
                }
                else -> { client.close(); return }
            }
            val pHi = inp.read()
            val pLo = inp.read()
            val targetPort = ((pHi and 0xFF) shl 8) or (pLo and 0xFF)

            val remote = Socket()
            protectSocket(remote)
            remote.tcpNoDelay = true
            remote.connect(java.net.InetSocketAddress(host, targetPort), 10000)

            out.write(byteArrayOf(0x05, 0x00, 0x00, 0x01, 0, 0, 0, 0, 0, 0))
            out.flush()

            val t1 = pool.submit { pipeWithDpiSplit(inp, remote.getOutputStream()) }
            pipeRaw(remote.getInputStream(), out)
            t1.cancel(true)
            remote.close()
        } catch (_: Exception) {
        } finally {
            try { client.close() } catch (_: Exception) {}
        }
    }

    private fun pipeWithDpiSplit(src: InputStream, dst: OutputStream) {
        val buf = ByteArray(16384)
        var firstPacket = true
        try {
            while (true) {
                val n = src.read(buf)
                if (n <= 0) break
                if (firstPacket && n > splitPos + 5) {
                    firstPacket = false
                    // TLS ClientHello (0x16 0x03 ...)
                    if (splitTlsRecord && buf[0] == 0x16.toByte() && buf[1] == 0x03.toByte()) {
                        val cut = splitPos.coerceIn(1, n - 1)
                        dst.write(buf, 0, cut)
                        dst.flush()
                        Thread.sleep(2)
                        dst.write(buf, cut, n - cut)
                        dst.flush()
                    } else {
                        val cut = splitPos.coerceIn(1, n - 1)
                        dst.write(buf, 0, cut)
                        dst.flush()
                        dst.write(buf, cut, n - cut)
                        dst.flush()
                    }
                } else {
                    dst.write(buf, 0, n)
                    dst.flush()
                }
            }
        } catch (_: Exception) {}
    }

    private fun pipeRaw(src: InputStream, dst: OutputStream) {
        val buf = ByteArray(16384)
        try {
            while (true) {
                val n = src.read(buf)
                if (n <= 0) break
                dst.write(buf, 0, n)
                dst.flush()
            }
        } catch (_: Exception) {}
    }
}
