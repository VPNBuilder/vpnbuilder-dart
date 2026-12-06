import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:test/test.dart';
import 'package:vpnbuilder/vpnbuilder.dart';

import 'fixtures.dart' as fx;
import 'harness.dart';

Uint8List hex(String s) => Uint8List.fromList([
      for (var i = 0; i < s.length; i += 2)
        int.parse(s.substring(i, i + 2), radix: 16)
    ]);

String toHex(List<int> bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

http.Response keyInUse() => json(
    fx.error('wireguard_key_in_use',
        'This WireGuard key is already used by another device.'),
    status: 409);

void main() {
  group('X25519 (RFC 7748)', () {
    test('section 5.2 test vectors', () {
      expect(
        toHex(X25519.scalarMult(
          hex('a546e36bf0527c9d3b16154b82465edd62144c0ac1fc5a18506a2244ba449ac4'),
          hex('e6db6867583030db3594c1a424b15f7c726624ec26b3353b10a903a6d0ab1c4c'),
        )),
        'c3da55379de9c6908e94ea4df28d084f32eccf03491c71f754b4075577a28552',
      );
      expect(
        toHex(X25519.scalarMult(
          hex('4b66e9d4d1b4673c5ad22691957d6af5c11b6421e0ea01d42ca4169e7918ba0d'),
          hex('e5210f12786811d3f4b7959d0538ae2c31dbe7106fc03c3efc4cd549c715a493'),
        )),
        '95cbde9476e8907d7aade45cb4b873f88b595a68799fa152e6f8f7647aac7957',
      );
    });

    test('section 5.2 iterated: 1 and 1,000 iterations', () {
      var k = Uint8List(32)..[0] = 9;
      var u = Uint8List(32)..[0] = 9;
      for (var i = 1; i <= 1000; i++) {
        final next = X25519.scalarMult(k, u);
        u = k;
        k = next;
        if (i == 1) {
          expect(toHex(k),
              '422c8e7a6227d7bca1350b3e2bb7279f7897b87bb6854b783c60e80311ae3079');
        }
      }
      expect(toHex(k),
          '684cf59ba83309552800ef566f2f4d3c1c3887c49360e3875f2eb94d99532c51');
    });

    test('section 6.1 Diffie-Hellman', () {
      final alice = hex(
          '77076d0a7318a57d3c16c17251b26645df4c2f87ebc0992ab177fba51db92c2a');
      final bob = hex(
          '5dab087e624a8a4b79e17f8b83800ee66f3bb1292618b6fd1c2f8b27ff88e0eb');
      final alicePublic = X25519.publicKey(alice);
      final bobPublic = X25519.publicKey(bob);
      expect(toHex(alicePublic),
          '8520f0098930a754748b7ddcb43ef75a0dbf3a0d26381af4eba4a98eaa9b4e6a');
      expect(toHex(bobPublic),
          'de9edb7d7b7dc1b4d35b61c2ece435373f8343c85b78674dadfc7e146f882b4f');
      const shared =
          '4a5d9d5ba4ce2de1728e3bf480350f25e07e21c947d19e3376f09b3c1e161742';
      expect(toHex(X25519.scalarMult(alice, bobPublic)), shared);
      expect(toHex(X25519.scalarMult(bob, alicePublic)), shared);

      // The same through WireGuardKeyPair (base64, as WireGuard writes keys).
      final pair = WireGuardKeyPair.fromPrivateKey(base64Encode(alice));
      expect(pair.publicKey, base64Encode(alicePublic));
    });

    test('inputs are not modified and must be 32 bytes', () {
      final scalar = Uint8List.fromList(List.filled(32, 255));
      X25519.publicKey(scalar);
      expect(scalar, everyElement(255));
      expect(() => X25519.publicKey(Uint8List(31)), throwsArgumentError);
    });
  });

  group('WireGuardKeyPair', () {
    test('generate() makes a clamped pair of base64 keys', () {
      final pair = WireGuardKeyPair.generate();
      expect(pair.privateKey, hasLength(44));
      expect(pair.publicKey,
          matches(RegExp(r'^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$')));
      final private = base64Decode(pair.privateKey);
      expect(private[0] & 7, 0);
      expect(private[31] & 128, 0);
      expect(private[31] & 64, 64);
      expect(WireGuardKeyPair.fromPrivateKey(pair.privateKey), pair);
      expect(WireGuardKeyPair.generate(), isNot(pair));
      expect(pair.toString(), isNot(contains(pair.privateKey)));
    });

    test('fromPrivateKey rejects bad keys', () {
      expect(() => WireGuardKeyPair.fromPrivateKey('not base64!'),
          throwsFormatException);
      expect(() => WireGuardKeyPair.fromPrivateKey(base64Encode([1, 2, 3])),
          throwsFormatException);
    });
  });

  group('registerWireGuardKey', () {
    test('registers the public key and returns the pair', () async {
      final h = Harness((_) => json(fx.wireguardAddresses),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      final registration = await h.client.registerWireGuardKey();
      expect(h.last.method, 'PUT');
      expect(h.last.url.path, '/v2/wireguard/key');
      expect(h.body(), {'public_key': registration.publicKey});
      expect(registration.addresses.address, '10.100.0.7/32');
      expect(registration.privateKey, registration.keyPair.privateKey);
      expect(h.last.body, isNot(contains(registration.privateKey)));
    });

    test('retries once with a fresh pair on wireguard_key_in_use', () async {
      final h = Harness(sequence([keyInUse, () => json(fx.wireguardAddresses)]),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      final registration = await h.client.registerWireGuardKey();
      expect(h.requests, hasLength(2));
      final sent = [for (final r in h.requests) h.body(r)['public_key']];
      expect(sent[0], isNot(sent[1]));
      expect(sent[1], registration.publicKey);
      for (final r in h.requests) {
        expect(r.body, isNot(contains(registration.privateKey)));
        expect(
            r.headers.values.join(), isNot(contains(registration.privateKey)));
      }
    });

    test('gives up after the second wireguard_key_in_use', () async {
      final h = Harness((_) => keyInUse(),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(
          h.client.registerWireGuardKey(),
          throwsA(isA<VPNBuilderApiException>().having(
              (e) => e.code, 'code', VPNBuilderErrorCodes.wireguardKeyInUse)));
      expect(h.requests, hasLength(2));
    });

    test('does not retry other errors', () async {
      final h = Harness(
          (_) => json(fx.error('subscription_required', 'Plan needed'),
              status: 403),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      await expectLater(h.client.registerWireGuardKey(),
          throwsA(isA<VPNBuilderApiException>()));
      expect(h.requests, hasLength(1));
    });

    test('registers a given pair first', () async {
      final pair = WireGuardKeyPair.generate();
      final h = Harness((_) => json(fx.wireguardAddresses),
          store: InMemoryTokenStore(token: 't', deviceId: 'd'));
      final registration = await h.client.registerWireGuardKey(pair);
      expect(registration.keyPair, pair);
      expect(h.body()['public_key'], pair.publicKey);
    });
  });
}
