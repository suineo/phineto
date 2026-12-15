import Foundation

/// 纯 Swift MD5（RFC 1321），不依赖 CommonCrypto 桥接头。
///
/// 签名与图片流校验会用到 32 位小写十六进制摘要；这里自己实现一份，
/// 避免 XcodeGen 工程再配 bridging header。K 常量为标准 MD5 表。
enum MD5 {

    static func hex(_ string: String) -> String {
        hex(Array(string.utf8))
    }

    static func hex(_ data: [UInt8]) -> String {
        compute(data).map { String(format: "%02x", $0) }.joined()
    }

    static func hex(_ data: Data) -> String {
        hex([UInt8](data))
    }

    // MARK: - 核心

    private static let K: [UInt32] = [
        0xd76aa478, 0xe8c7b756, 0x242070db, 0xc1bdceee,
        0xf57c0faf, 0x4787c62a, 0xa8304613, 0xfd469501,
        0x698098d8, 0x8b44f7af, 0xffff5bb1, 0x895cd7be,
        0x6b901122, 0xfd987193, 0xa679438e, 0x49b40821,
        0xf61e2562, 0xc040b340, 0x265e5a51, 0xe9b6c7aa,
        0xd62f105d, 0x02441453, 0xd8a1e681, 0xe7d3fbc8,
        0x21e1cde6, 0xc33707d6, 0xf4d50d87, 0x455a14ed,
        0xa9e3e905, 0xfcefa3f8, 0x676f02d9, 0x8d2a4c8a,
        0xfffa3942, 0x8771f681, 0x6d9d6122, 0xfde5380c,
        0xa4beea44, 0x4bdecfa9, 0xf6bb4b60, 0xbebfbc70,
        0x289b7ec6, 0xeaa127fa, 0xd4ef3085, 0x04881d05,
        0xd9d4d039, 0xe6db99e5, 0x1fa27cf8, 0xc4ac5665,
        0xf4292244, 0x432aff97, 0xab9423a7, 0xfc93a039,
        0x655b59c3, 0x8f0ccc92, 0xffeff47d, 0x85845dd1,
        0x6fa87e4f, 0xfe2ce6e0, 0xa3014314, 0x4e0811a1,
        0xf7537e82, 0xbd3af235, 0x2ad7d2bb, 0xeb86d391
    ]

    private static let S: [UInt32] = [
        7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22, 7, 12, 17, 22,
        5,  9, 14, 20, 5,  9, 14, 20, 5,  9, 14, 20, 5,  9, 14, 20,
        4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23, 4, 11, 16, 23,
        6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21, 6, 10, 15, 21
    ]

    private static func rotateLeft(_ x: UInt32, _ n: UInt32) -> UInt32 {
        (x << n) | (x >> (32 - n))
    }

    private static func compute(_ message: [UInt8]) -> [UInt8] {
        var msg = message
        let bitLength = UInt64(message.count) * 8

        // 补位：先 0x80，再补 0 到 mod 64 == 56，最后追加 64 位小端位长。
        msg.append(0x80)
        while msg.count % 64 != 56 {
            msg.append(0)
        }
        withUnsafeBytes(of: bitLength.littleEndian) { buf in
            msg.append(contentsOf: buf)
        }

        var a0: UInt32 = 0x67452301
        var b0: UInt32 = 0xefcdab89
        var c0: UInt32 = 0x98badcfe
        var d0: UInt32 = 0x10325476

        for chunkStart in stride(from: 0, to: msg.count, by: 64) {
            var M: [UInt32] = []
            M.reserveCapacity(16)
            for i in 0..<16 {
                let off = chunkStart + i * 4
                let v = UInt32(msg[off])
                    | (UInt32(msg[off + 1]) << 8)
                    | (UInt32(msg[off + 2]) << 16)
                    | (UInt32(msg[off + 3]) << 24)
                M.append(v)
            }

            var A = a0, B = b0, C = c0, D = d0

            for k in 0..<64 {
                var f: UInt32 = 0
                var g: Int = 0
                switch k {
                case 0..<16:
                    f = (B & C) | (~B & D)
                    g = k
                case 16..<32:
                    f = (B & D) | (C & ~D)
                    g = (5 * k + 1) % 16
                case 32..<48:
                    f = B ^ C ^ D
                    g = (3 * k + 5) % 16
                default:
                    f = C ^ (B | ~D)
                    g = (7 * k) % 16
                }
                let temp = D
                D = C
                C = B
                B = B &+ rotateLeft(A &+ f &+ K[k] &+ M[g], S[k])
                A = temp
            }

            a0 = a0 &+ A
            b0 = b0 &+ B
            c0 = c0 &+ C
            d0 = d0 &+ D
        }

        var out: [UInt8] = []
        out.reserveCapacity(16)
        for word in [a0, b0, c0, d0] {
            out.append(UInt8(word & 0xff))
            out.append(UInt8((word >> 8) & 0xff))
            out.append(UInt8((word >> 16) & 0xff))
            out.append(UInt8((word >> 24) & 0xff))
        }
        return out
    }
}
