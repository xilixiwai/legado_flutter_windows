import 'package:flutter_test/flutter_test.dart';
import 'package:legado_windows/model/online_tts_service.dart';

/// Edge TTS `Sec-MS-GEC` v2 的固定向量。
///
/// 所有期望值都来自**参考实现的实际运行结果**：在隔离虚拟环境里安装
/// `edge-tts==7.3.0`，直接调用 `edge_tts.drm.generate_sec_ms_gec_v2()`、
/// `_sha256_digest()`、`_cs64_digest()`、`_sha256_init()` 打印出来。
/// 不是用 Dart 实现自测生成——否则算法错在哪都会被自己认定成"正确"。
List<int> _hexToBytes(String hex) {
  final bytes = <int>[];
  for (var index = 0; index < hex.length; index += 2) {
    bytes.add(int.parse(hex.substring(index, index + 2), radix: 16));
  }
  return bytes;
}

String _bytesToHex(List<int> bytes) => bytes
    .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
    .join()
    .toUpperCase();

DateTime _at(int unixSeconds) =>
    DateTime.fromMillisecondsSinceEpoch(unixSeconds * 1000, isUtc: true);

/// 参考实现的令牌输入：17 位 ticks + 32 位 TrustedClientToken，共 50 字节。
const String _ticksAt1750000000 = '133944735000000000';
const String _trustedToken = '6A5AA1D4EAFF4E9FB37E23D68491D6F4';

void main() {
  group('Sec-MS-GEC v2 令牌（参考实现向量）', () {
    const cases = <int, String>{
      1750000000:
          'B029A7426816F097-4579D112DC47FC3BF432B499C0A282F427C659474AF9BF5FA33CE2C003F9E9C2',
      1750000199:
          'B029A7426816F097-4579D112DC47FC3BF432B499C0A282F427C659474AF9BF5FA33CE2C003F9E9C2',
      1750000200:
          'CAA57A02A0FA83F8-DA55CC051DC961C669381C8258165A9C089F1ECA142C9B72F6D810362C6930C7',
      1750000201:
          'CAA57A02A0FA83F8-DA55CC051DC961C669381C8258165A9C089F1ECA142C9B72F6D810362C6930C7',
      1793000000:
          '781C1B76C9F739B3-1A772624F17530DF13FBF300637917F70D55C163861ADEC2DA70A248A0DE438A',
      1793002871:
          '31D8C526D1AA5B1A-56E2AD28CEC9D514150FBD3F66084280E11759B2FB73382919DCC51CAF88212F',
    };

    for (final entry in cases.entries) {
      test('unix=${entry.key} 与参考实现逐字符一致', () {
        expect(
          OnlineTtsService.generateEdgeSecMsGecForTesting(_at(entry.key)),
          entry.value,
        );
      });
    }

    test('令牌格式为 16 位 CS64 + 连接符 + 64 位 SHA-256，全大写', () {
      final token = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000000),
      );

      expect(token, matches(RegExp(r'^[0-9A-F]{16}-[0-9A-F]{64}$')));
      expect(token, hasLength(81));
      expect(token.split('-'), hasLength(2));
    });
  });

  group('时间窗口（300 秒）与服务器时间校正', () {
    test('同一 300 秒窗口内的秒数得到同一令牌', () {
      // 1750000000 % 300 == 100，所以本窗口还剩 199 秒
      final base = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000000),
      );
      for (final offset in [1, 60, 198, 199]) {
        expect(
          OnlineTtsService.generateEdgeSecMsGecForTesting(
            _at(1750000000 + offset),
          ),
          base,
          reason: '窗口内 +$offset 秒不应改变令牌',
        );
      }
    });

    test('跨过窗口起点后令牌改变', () {
      final before = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000199),
      );
      final after = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000200),
      );

      expect(before, isNot(after));
      expect(
        after,
        'CAA57A02A0FA83F8-DA55CC051DC961C669381C8258165A9C089F1ECA142C9B72F6D810362C6930C7',
        reason: '窗口边界 1750000200 的令牌必须与参考实现一致',
      );
    });

    test('服务器时钟校正会把时间推进到下一个窗口', () {
      final skewed = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000198),
        clockSkew: const Duration(seconds: 2),
      );

      expect(
        skewed,
        'CAA57A02A0FA83F8-DA55CC051DC961C669381C8258165A9C089F1ECA142C9B72F6D810362C6930C7',
      );
    });

    test('校正量为零时与不传校正一致', () {
      final explicitZero = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1793002871),
        clockSkew: Duration.zero,
      );
      final implicit = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1793002871),
      );

      expect(explicitZero, implicit);
    });
  });

  group('改造版 SHA-256（与标准 SHA-256 不同）', () {
    // hex 输入 -> 参考实现的 _sha256_digest 结果；长度覆盖 7 字节起始、
    // 8 字节块边界、单块与多块填充。
    const vectors = <String, String>{
      '41424344454647':
          '709BB9740E57639A528155A3592DD81B7F80818F4BB9ECD9D7ECB248F9567784',
      '4142434445464748':
          '9735B6B1EDADA082E3CA54C05C7AE030CF0C25851057CCC2C71DAFA9D3DBE2CB',
      '4142434445464748494A4B4C4D4E4F505152535455565758595A30313233343536373839':
          '172415D6BAF9EC635176D2726E5701EE808C249DBF9DD3D948559450AF1A63AE',
      '3132333435363739393939393939393939':
          '97C1110E0A5C9184A4CC135BFC5E8388D0A9197312AA2A121BE713566F5E28F2',
      '31323334353637393939393939393939393939393939393939':
          '5AFAC411361D3F9CDAB0BCB8FD92D1FA293A7D77ECADDECCC6E557F08A58FDD2',
      '3132333435363739393939393939393939393939393939393939393939393939':
          'F8D8CC7C9689839FF271D97D07268CDDEB66E9FA66AAACC0B609CFF8CED3E0A7',
      '3133333934343733353030303030303030303641354141314434454146463445394642333745323344363834393144364634':
          '4579D112DC47FC3BF432B499C0A282F427C659474AF9BF5FA33CE2C003F9E9C2',
    };

    for (final entry in vectors.entries) {
      final bytes = _hexToBytes(entry.key);
      test('输入 ${bytes.length} 字节的摘要与参考实现一致', () {
        expect(OnlineTtsService.edgeTokenDigestForTesting(bytes), entry.value);
      });
    }

    test('输入不足 7 字节时拒绝而不是静默算错', () {
      expect(
        () => OnlineTtsService.edgeTokenDigestForTesting([1, 2, 3, 4, 5, 6]),
        throwsArgumentError,
      );
    });

    test('自定义初始状态由前 7 字节决定', () {
      final fromAbc = OnlineTtsService.edgeTokenInitStateForTesting(
        _hexToBytes('41424344454647'),
      );
      final fromDigits = OnlineTtsService.edgeTokenInitStateForTesting(
        _hexToBytes('31323334353637'),
      );

      expect(fromAbc, [
        3575313315,
        3698531820,
        425727048,
        3982745861,
        3241102978,
        1840691940,
        148175861,
        1820205391,
      ]);
      expect(fromDigits, [
        3435188763,
        3027494879,
        1302412380,
        1134401013,
        828227671,
        671016161,
        3679132119,
        2086521110,
      ]);
      expect(fromAbc, isNot(fromDigits));
    });

    test('令牌输入的初始状态与参考实现一致', () {
      final input = [
        ..._ticksAt1750000000.codeUnits,
        ..._trustedToken.codeUnits,
      ];

      expect(input.length, 50);
      expect(
        OnlineTtsService.edgeTokenInitStateForTesting(input.sublist(0, 7)),
        [
          460116172,
          829404765,
          1673620341,
          2482716130,
          3126112541,
          257522335,
          1224338129,
          3774968837,
        ],
      );
    });
  });

  group('CS64 摘要：字节序、溢出与边界', () {
    const vectors = <String, String>{
      '41424344454647': '7B513953171CAAB7',
      '4142434445464748': 'B27D0A7931F756B7',
      '4142434445464748494A4B4C4D4E4F505152535455565758595A30313233343536373839':
          '4E90ABA1DF58FF24',
      '3132333435363739393939393939393939': '9FEE5A3BD8A018CF',
      '31323334353637393939393939393939393939393939393939': 'E6E28DA2912350B9',
      '3132333435363739393939393939393939393939393939393939393939393939':
          'D52DB3E15BAF9C37',
      '3133333934343733353030303030303030303641354141314434454146463445394642333745323344363834393144364634':
          'B029A7426816F097',
    };

    for (final entry in vectors.entries) {
      final bytes = _hexToBytes(entry.key);
      test('输入 ${bytes.length} 字节的 CS64 与参考实现一致', () {
        expect(OnlineTtsService.edgeTokenCs64ForTesting(bytes), entry.value);
      });
    }

    test('32 位乘法在溢出边界上与精确乘积一致', () {
      const pairs = [
        [0xFFFFFFFF, 0xFFFFFFFF],
        [0xFFFFFFFF, 0x00000001],
        [0x80000000, 0x80000000],
        [0x7FFFFFFF, 0x7FFFFFFF],
        [0x00010000, 0x00010000],
        [0xFFFFFFFE, 0x00000003],
        [0x00000000, 0xFFFFFFFF],
        [0xDEADBEEF, 0xCAFEBABE],
      ];

      for (final pair in pairs) {
        final expected =
            (BigInt.from(pair[0]) * BigInt.from(pair[1])) &
            BigInt.from(0xFFFFFFFF);
        expect(
          OnlineTtsService.edgeMul32ForTesting(pair[0], pair[1]),
          expected.toInt(),
          reason:
              '0x${pair[0].toRadixString(16)} * 0x${pair[1].toRadixString(16)}',
        );
      }
    });

    test('小端序列化：字 0x42A729B0 输出 B029A742', () {
      final cs64 = OnlineTtsService.edgeTokenCs64ForTesting([
        ..._ticksAt1750000000.codeUnits,
        ..._trustedToken.codeUnits,
      ]);

      // 参考实现用 struct.pack("<II", ...)：低字节在前
      expect(cs64, 'B029A7426816F097');
      expect(cs64, isNot('42A729B0'));
    });
  });

  group('令牌整体拼接', () {
    test('CS64 与 SHA-256 两段来自同一份输入', () {
      final input = [
        ..._ticksAt1750000000.codeUnits,
        ..._trustedToken.codeUnits,
      ];

      final token = OnlineTtsService.generateEdgeSecMsGecForTesting(
        _at(1750000000),
      );
      final parts = token.split('-');

      expect(parts[0], OnlineTtsService.edgeTokenCs64ForTesting(input));
      expect(parts[1], OnlineTtsService.edgeTokenDigestForTesting(input));
      expect(parts[0], hasLength(16));
      expect(parts[1], hasLength(64));
    });

    test('令牌输入的 ASCII 字节串可被十六进制完整还原', () {
      expect(
        _bytesToHex([
          ..._ticksAt1750000000.codeUnits,
          ..._trustedToken.codeUnits,
        ]),
        '3133333934343733353030303030303030303641354141314434454146463445394642333745323344363834393144364634',
      );
    });
  });
}
