import Foundation
import CommonCrypto
import Security

/// 握手加解密工具，对齐 Android 版 `FnProtocolUtils`。
///
/// 实测（2026-12-15，fnOS 登录链路）：
///   - AES：AES-256-CBC / PKCS5Padding；key 为 32 个 `0-9a-zA-Z` 随机字符，
///     iv 为 16 字节随机；密文 Base64(NO_WRAP)。
///   - RSA：RSA/ECB/PKCS1Padding；公钥为 X.509 DER（PEM 头剥掉后 Base64 解码）；
///     只加密 AES key 明文，iv 明文放外层。
///   - 握手报文外层：`{"req":"encrypted","iv","rsa","aes"}`。
enum CryptoUtils {

    enum CryptoError: Error {
        case aesStatus(Int32)
        case rsaKeyCreate(Error)
        case rsaEncrypt(Error)
    }

    // MARK: - 随机材料

    /// 生成 fnOS 要求长度的随机字符串，字符集 `0-9a-zA-Z`。
    static func randomString(length: Int) -> String {
        let chars = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ")
        var bytes = [UInt8](repeating: 0, count: length)
        _ = SecRandomCopyBytes(kSecRandomDefault, length, &bytes)
        return String(bytes.map { chars[Int($0) % chars.count] })
    }

    /// 生成 16 字节随机 IV。
    static func randomIV() -> Data {
        var iv = Data(count: 16)
        iv.withUnsafeMutableBytes { buffer in
            _ = SecRandomCopyBytes(kSecRandomDefault, 16, buffer.baseAddress!)
        }
        return iv
    }

    // MARK: - AES

    /// AES-256-CBC/PKCS7 加密；输入为明文 UTF-8 数据，返回密文。
    static func aesEncrypt(_ plaintext: Data, key: Data, iv: Data) throws -> Data {
        guard key.count == kCCKeySizeAES256 else {
            throw CryptoError.aesStatus(Int32(kCCParamError))
        }
        // 用 [UInt8] 局部数组做缓冲，避免 Data 在 withUnsafeMutableBytes 闭包内外的排他访问冲突。
        var outBytes = [UInt8](repeating: 0, count: plaintext.count + kCCBlockSizeAES128)
        let outCount = outBytes.count
        var outLen: size_t = 0

        let status = plaintext.withUnsafeBytes { plainPtr in
            key.withUnsafeBytes { keyPtr in
                iv.withUnsafeBytes { ivPtr in
                    outBytes.withUnsafeMutableBytes { outPtr in
                        CCCrypt(
                            CCOperation(kCCEncrypt),
                            CCAlgorithm(kCCAlgorithmAES),
                            CCOptions(kCCOptionPKCS7Padding),
                            keyPtr.baseAddress, kCCKeySizeAES256,
                            ivPtr.baseAddress,
                            plainPtr.baseAddress, plaintext.count,
                            outPtr.baseAddress, outCount,
                            &outLen)
                    }
                }
            }
        }

        guard status == kCCSuccess else { throw CryptoError.aesStatus(Int32(status)) }
        return Data(outBytes[0..<outLen])
    }

    // MARK: - RSA

    /// 把 PEM 文本（可含 `-----BEGIN PUBLIC KEY-----` 头、换行、空格）还原成 X.509 DER。
    static func publicKeyDER(fromPEM pem: String) -> Data? {
        let cleaned = pem
            .replacingOccurrences(of: "-----BEGIN PUBLIC KEY-----", with: "")
            .replacingOccurrences(of: "-----END PUBLIC KEY-----", with: "")
            .components(separatedBy: .whitespacesAndNewlines)
            .joined()
        return Data(base64Encoded: cleaned)
    }

    /// RSA/PKCS1 加密；输入为明文 UTF-8 数据（AES key 明文），返回密文。
    static func rsaEncrypt(_ plaintext: Data, publicKeyDER: Data) throws -> Data {
        var keyError: Unmanaged<CFError>?
        guard let publicKey = SecKeyCreateWithData(
            publicKeyDER as CFData,
            [
                kSecAttrKeyType: kSecAttrKeyTypeRSA,
                kSecAttrKeyClass: kSecAttrKeyClassPublic,
            ] as CFDictionary,
            &keyError) else {
            throw CryptoError.rsaKeyCreate(keyError!.takeRetainedValue())
        }

        var encError: Unmanaged<CFError>?
        guard let cipher = SecKeyCreateEncryptedData(
            publicKey,
            .rsaEncryptionPKCS1,
            plaintext as CFData,
            &encError) else {
            throw CryptoError.rsaEncrypt(encError!.takeRetainedValue())
        }
        return cipher as Data
    }
}
