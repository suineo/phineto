#ifndef Phineto_Bridging_Header_h
#define Phineto_Bridging_Header_h

// CommonCrypto：fnOS 握手用 AES-256-CBC/PKCS5（CBC），CryptoKit 只提供 GCM，
// 因此 AES 加解密走系统 CommonCrypto。
#import <CommonCrypto/CommonCrypto.h>

#endif /* Phineto_Bridging_Header_h */
