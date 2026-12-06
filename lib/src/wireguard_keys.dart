import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pinenacl/tweetnacl.dart' show TweetNaCl;

import 'models.dart';

/// A WireGuard key pair, base64-encoded as WireGuard writes them.
///
/// The private key never leaves the device: only [publicKey] is sent to the
/// API. Keep [privateKey] in secure storage.
final class WireGuardKeyPair {
  /// Wraps an existing pair. Prefer [generate] or [fromPrivateKey].
  const WireGuardKeyPair({required this.privateKey, required this.publicKey});

  /// Generates a new key pair from `Random.secure()`.
  factory WireGuardKeyPair.generate() {
    final random = Random.secure();
    final privateKey = Uint8List(32);
    for (var i = 0; i < 32; i++) {
      privateKey[i] = random.nextInt(256);
    }
    X25519.clamp(privateKey);
    return WireGuardKeyPair._fromBytes(privateKey);
  }

  /// Re-derives the pair from a stored base64 [privateKey]. Throws a
  /// [FormatException] when it is not 32 bytes of base64.
  factory WireGuardKeyPair.fromPrivateKey(String privateKey) {
    final Uint8List bytes;
    try {
      bytes = base64Decode(privateKey.trim());
    } on FormatException {
      throw const FormatException('A WireGuard private key is base64');
    }
    if (bytes.length != 32) {
      throw const FormatException('A WireGuard private key is 32 bytes');
    }
    return WireGuardKeyPair._fromBytes(bytes);
  }

  factory WireGuardKeyPair._fromBytes(Uint8List privateKey) => WireGuardKeyPair(
        privateKey: base64Encode(privateKey),
        publicKey: base64Encode(X25519.publicKey(privateKey)),
      );

  /// Base64 Curve25519 private key (44 characters).
  final String privateKey;

  /// Base64 Curve25519 public key (44 characters).
  final String publicKey;

  @override
  bool operator ==(Object other) =>
      other is WireGuardKeyPair &&
      other.privateKey == privateKey &&
      other.publicKey == publicKey;

  @override
  int get hashCode => Object.hash(privateKey, publicKey);

  @override
  String toString() =>
      'WireGuardKeyPair(publicKey: $publicKey, privateKey: <redacted>)';
}

/// The result of `registerWireGuardKey`. Store `keyPair.privateKey`
/// securely; it never leaves the device.
final class WireGuardRegistration {
  /// Creates a registration.
  const WireGuardRegistration({required this.keyPair, required this.addresses});

  /// The key pair whose public key was registered.
  final WireGuardKeyPair keyPair;

  /// The device's tunnel addresses.
  final WireGuardAddresses addresses;

  /// Shortcut for `keyPair.privateKey`.
  String get privateKey => keyPair.privateKey;

  /// Shortcut for `keyPair.publicKey`.
  String get publicKey => keyPair.publicKey;

  @override
  String toString() =>
      'WireGuardRegistration(keyPair: $keyPair, addresses: $addresses)';
}

/// X25519 (RFC 7748) Diffie-Hellman on Curve25519.
///
/// Backed by the pure-Dart TweetNaCl port in `package:pinenacl`, which uses
/// 32-bit limbs and so gives the same results on the Dart VM and on the web.
/// Tested against the RFC 7748 vectors.
abstract final class X25519 {
  static final Uint8List _basePoint = Uint8List(32)..[0] = 9;

  /// Clamps a 32-byte private key in place (RFC 7748 `decodeScalar25519`).
  static void clamp(Uint8List privateKey) {
    _check(privateKey, 'privateKey');
    privateKey[0] &= 248;
    privateKey[31] = (privateKey[31] & 127) | 64;
  }

  /// The public key of a 32-byte [privateKey] (`X25519(k, 9)`).
  static Uint8List publicKey(Uint8List privateKey) =>
      scalarMult(privateKey, _basePoint);

  /// `X25519(scalar, u)`: multiplies the point with u-coordinate [u] by
  /// [scalar]. The scalar is clamped internally; neither input is modified.
  static Uint8List scalarMult(Uint8List scalar, Uint8List u) {
    _check(scalar, 'scalar');
    _check(u, 'u');
    return TweetNaCl.crypto_scalarmult(
      Uint8List(32),
      Uint8List.fromList(scalar),
      Uint8List.fromList(u),
    );
  }

  static void _check(Uint8List bytes, String name) {
    if (bytes.length != 32) {
      throw ArgumentError.value(
          bytes.length, name, 'X25519 inputs are 32 bytes');
    }
  }
}
