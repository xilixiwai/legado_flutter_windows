import 'dart:convert';

import 'package:charset/charset.dart';

/// GB18030 decoding with the existing GBK mapping for one/two-byte text.
///
/// Four-byte BMP ranges were enumerated from Windows 11 build 26300 CP54936
/// and independently matched Python 3.13's gb18030 mapping. This preserves the
/// project's historical GBK mapping; it does not upgrade it to GB18030-2022.
/// No platform API, native allocation or external mapping code runs at decode.
class Gb18030Decoder extends Converter<List<int>, String> {
  final bool allowMalformed;

  /// Only for detection samples: discard an otherwise valid incomplete suffix.
  /// Complete invalid sequences still fail; actual chapter reads retain errors.
  final bool ignoreIncompleteTail;

  const Gb18030Decoder({
    this.allowMalformed = false,
    this.ignoreIncompleteTail = false,
  });

  @override
  String convert(List<int> input, [int start = 0, int? end]) {
    end = RangeError.checkValidRange(start, end, input.length);
    final legacy = GbkDecoder(allowMalformed: allowMalformed);
    StringBuffer? output;
    var runStart = start;
    var i = start;

    void flush(int at) {
      output ??= StringBuffer();
      if (at > runStart) output!.write(legacy.convert(input, runStart, at));
    }

    bool lead(int value) => value >= 0x81 && value <= 0xfe;
    bool digit(int value) => value >= 0x30 && value <= 0x39;

    while (i < end) {
      final first = input[i];
      if (first >= 0 && first <= 0x7f) {
        i++;
        continue;
      }
      var incomplete = false;
      if (lead(first)) {
        if (i + 1 == end) {
          incomplete = true;
        } else {
          final second = input[i + 1];
          if (second >= 0x40 && second <= 0xfe && second != 0x7f) {
            i += 2;
            continue;
          }
          if (digit(second)) {
            if (i + 2 == end || (lead(input[i + 2]) && i + 3 == end)) {
              incomplete = true;
            } else if (lead(input[i + 2]) && digit(input[i + 3])) {
              final pointer =
                  ((first - 0x81) * 10 + second - 0x30) * 1260 +
                  (input[i + 2] - 0x81) * 10 +
                  input[i + 3] -
                  0x30;
              final scalar = _fourByteScalar(pointer);
              if (scalar != null) {
                flush(i);
                output!.writeCharCode(scalar);
                i += 4;
                runStart = i;
                continue;
              }
            }
          }
        }
      }
      if (incomplete && ignoreIncompleteTail) {
        if (output == null) return legacy.convert(input, start, i);
        flush(i);
        return output!.toString();
      }
      if (!allowMalformed) {
        throw FormatException(
          'Invalid or incomplete GB18030 sequence',
          input,
          i,
        );
      }
      flush(i);
      output!.writeCharCode(0xfffd);
      // Reconsume subsequent bytes so malformed input cannot swallow ASCII.
      runStart = ++i;
    }
    if (output == null) return legacy.convert(input, start, end);
    flush(end);
    return output!.toString();
  }

  static int? _fourByteScalar(int pointer) {
    if (pointer >= 189000 && pointer <= 1237575) {
      return 0x10000 + pointer - 189000;
    }
    // The gap and values beyond U+10FFFF are reserved, even when a native
    // decoder permissively returns '?' for these syntactically valid bytes.
    if (pointer < 0 || pointer > 39419) return null;
    var low = 0;
    var high = _bmpRanges.length ~/ 2;
    while (low + 1 < high) {
      final middle = (low + high) ~/ 2;
      if (_bmpRanges[middle * 2] <= pointer) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return _bmpRanges[low * 2 + 1] + pointer - _bmpRanges[low * 2];
  }

  // (pointer start, Unicode start), 206 ranges, 39,420 BMP scalar values.
  // Locally generated mapping facts; no external source/table was copied.
  // Canonical range JSON SHA256:
  // 2fb2751f97874f9b0e245e8ac9fe490c7925fa5dd85e34503c3d20c99e23cd87.
  static const _bmpRanges = <int>[
    0,
    0x80,
    36,
    0xa5,
    38,
    0xa9,
    45,
    0xb2,
    50,
    0xb8,
    81,
    0xd8,
    89,
    0xe2,
    95,
    0xeb,
    96,
    0xee,
    100,
    0xf4,
    103,
    0xf8,
    104,
    0xfb,
    105,
    0xfd,
    109,
    0x102,
    126,
    0x114,
    133,
    0x11c,
    148,
    0x12c,
    172,
    0x145,
    175,
    0x149,
    179,
    0x14e,
    208,
    0x16c,
    306,
    0x1cf,
    307,
    0x1d1,
    308,
    0x1d3,
    309,
    0x1d5,
    310,
    0x1d7,
    311,
    0x1d9,
    312,
    0x1db,
    313,
    0x1dd,
    341,
    0x1fa,
    428,
    0x252,
    443,
    0x262,
    544,
    0x2c8,
    545,
    0x2cc,
    558,
    0x2da,
    741,
    0x3a2,
    742,
    0x3aa,
    749,
    0x3c2,
    750,
    0x3ca,
    805,
    0x402,
    819,
    0x450,
    820,
    0x452,
    7922,
    0x2011,
    7924,
    0x2017,
    7925,
    0x201a,
    7927,
    0x201e,
    7934,
    0x2027,
    7943,
    0x2031,
    7944,
    0x2034,
    7945,
    0x2036,
    7950,
    0x203c,
    8062,
    0x20ad,
    8148,
    0x2104,
    8149,
    0x2106,
    8152,
    0x210a,
    8164,
    0x2117,
    8174,
    0x2122,
    8236,
    0x216c,
    8240,
    0x217a,
    8262,
    0x2194,
    8264,
    0x219a,
    8374,
    0x2209,
    8380,
    0x2210,
    8381,
    0x2212,
    8384,
    0x2216,
    8388,
    0x221b,
    8390,
    0x2221,
    8392,
    0x2224,
    8393,
    0x2226,
    8394,
    0x222c,
    8396,
    0x222f,
    8401,
    0x2238,
    8406,
    0x223e,
    8416,
    0x2249,
    8419,
    0x224d,
    8424,
    0x2253,
    8437,
    0x2262,
    8439,
    0x2268,
    8445,
    0x2270,
    8482,
    0x2296,
    8485,
    0x229a,
    8496,
    0x22a6,
    8521,
    0x22c0,
    8603,
    0x2313,
    8936,
    0x246a,
    8946,
    0x249c,
    9046,
    0x254c,
    9050,
    0x2574,
    9063,
    0x2590,
    9066,
    0x2596,
    9076,
    0x25a2,
    9092,
    0x25b4,
    9100,
    0x25be,
    9108,
    0x25c8,
    9111,
    0x25cc,
    9113,
    0x25d0,
    9131,
    0x25e6,
    9162,
    0x2607,
    9164,
    0x260a,
    9218,
    0x2641,
    9219,
    0x2643,
    11329,
    0x2e82,
    11331,
    0x2e85,
    11334,
    0x2e89,
    11336,
    0x2e8d,
    11346,
    0x2e98,
    11361,
    0x2ea8,
    11363,
    0x2eab,
    11366,
    0x2eaf,
    11370,
    0x2eb4,
    11372,
    0x2eb8,
    11375,
    0x2ebc,
    11389,
    0x2ecb,
    11682,
    0x2ffc,
    11686,
    0x3004,
    11687,
    0x3018,
    11692,
    0x301f,
    11694,
    0x302a,
    11714,
    0x303f,
    11716,
    0x3094,
    11723,
    0x309f,
    11725,
    0x30f7,
    11730,
    0x30ff,
    11736,
    0x312a,
    11982,
    0x322a,
    11989,
    0x3232,
    12102,
    0x32a4,
    12336,
    0x3390,
    12348,
    0x339f,
    12350,
    0x33a2,
    12384,
    0x33c5,
    12393,
    0x33cf,
    12395,
    0x33d3,
    12397,
    0x33d6,
    12510,
    0x3448,
    12553,
    0x3474,
    12851,
    0x359f,
    12962,
    0x360f,
    12973,
    0x361b,
    13738,
    0x3919,
    13823,
    0x396f,
    13919,
    0x39d1,
    13933,
    0x39e0,
    14080,
    0x3a74,
    14298,
    0x3b4f,
    14585,
    0x3c6f,
    14698,
    0x3ce1,
    15583,
    0x4057,
    15847,
    0x4160,
    16318,
    0x4338,
    16434,
    0x43ad,
    16438,
    0x43b2,
    16481,
    0x43de,
    16729,
    0x44d7,
    17102,
    0x464d,
    17122,
    0x4662,
    17315,
    0x4724,
    17320,
    0x472a,
    17402,
    0x477d,
    17418,
    0x478e,
    17859,
    0x4948,
    17909,
    0x497b,
    17911,
    0x497e,
    17915,
    0x4984,
    17916,
    0x4987,
    17936,
    0x499c,
    17939,
    0x49a0,
    17961,
    0x49b8,
    18664,
    0x4c78,
    18703,
    0x4ca4,
    18814,
    0x4d1a,
    18962,
    0x4daf,
    19043,
    0x9fa6,
    33469,
    0xe76c,
    33470,
    0xe7c8,
    33471,
    0xe7e7,
    33484,
    0xe815,
    33485,
    0xe819,
    33490,
    0xe81f,
    33497,
    0xe827,
    33501,
    0xe82d,
    33505,
    0xe833,
    33513,
    0xe83c,
    33520,
    0xe844,
    33536,
    0xe856,
    33550,
    0xe865,
    37845,
    0xf92d,
    37921,
    0xf97a,
    37948,
    0xf996,
    38029,
    0xf9e8,
    38038,
    0xf9f2,
    38064,
    0xfa10,
    38065,
    0xfa12,
    38066,
    0xfa15,
    38069,
    0xfa19,
    38075,
    0xfa22,
    38076,
    0xfa25,
    38078,
    0xfa2a,
    39108,
    0xfe32,
    39109,
    0xfe45,
    39113,
    0xfe53,
    39114,
    0xfe58,
    39115,
    0xfe67,
    39116,
    0xfe6c,
    39265,
    0xff5f,
    39394,
    0xffe6,
  ];
}
