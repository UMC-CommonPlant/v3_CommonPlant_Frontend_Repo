import 'dart:async';
import 'dart:convert';
import 'dart:typed_data' show Endian;
import 'dart:ui' as ui;

import 'package:commonplant_frontend/core/config/image_upload_limits.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_metadata.dart';
import 'package:commonplant_frontend/features/image/data/gateways/image_selection_gateway.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../helpers/image_selection.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('파일 내용으로 MIME을 확인하고 재시도마다 독립 multipart를 만든다', () async {
    final image = await ImageSelectionGateway().readImage(
      XFile.fromData(
        testSelectedImage().bytes,
        name: 'misleading.heic',
        mimeType: 'image/heic',
      ),
    );
    expect(image.contentType, 'image/png');
    final first = image.toMultipartFile();
    final second = image.toMultipartFile();
    expect(first.contentType.toString(), 'image/png');
    expect(first.filename, 'photo.png');
    expect(
      await first.finalize().expand((bytes) => bytes).toList(),
      image.bytes,
    );
    expect(
      await second.finalize().expand((bytes) => bytes).toList(),
      image.bytes,
    );
  });

  test('JPEG EXIF의 GPS를 빼고 회전 정보와 압축 이미지 데이터는 유지한다', () async {
    final fixture = await rootBundle.load(
      'assets/images/place_edit_living_room.jpg',
    );
    final original = fixture.buffer.asUint8List(
      fixture.offsetInBytes,
      fixture.lengthInBytes,
    );
    final metadata = _jpegLocationMetadata();
    final withLocation = Uint8List.fromList([
      ...original.take(2),
      ...metadata,
      ...original.skip(2),
    ]);

    final upload = await _photoUpload(withLocation, 'garden.jpg');
    expect(upload[3], 0xe1);
    expect(ByteData.sublistView(upload).getUint16(4), 34);
    expect(ByteData.sublistView(upload).getUint16(20), 1);
    expect(ByteData.sublistView(upload).getUint16(22), 0x112);
    expect(ByteData.sublistView(upload).getUint16(30), 6);
    expect(List<int>.of(withLocation.skip(2).take(metadata.length)), metadata);

    final codec = await ui.instantiateImageCodec(upload);
    final frame = await codec.getNextFrame();
    try {
      expect(frame.image.width, 400);
      expect(frame.image.height, 600);
    } finally {
      frame.image.dispose();
      codec.dispose();
    }
  });

  test('PNG 텍스트 위치 정보를 제거한 사본을 multipart에 사용한다', () async {
    final original = testSelectedImage().bytes;
    final textChunk = base64Decode(
      'AAAAHHRFWHRHUFNMYXRpdHVkZQBwcml2YXRlLWxvY2F0aW9uY/yXAw==',
    );
    final withLocation = Uint8List.fromList([
      ...original.take(33),
      ...textChunk,
      ...original.skip(33),
    ]);

    expect(await _photoUpload(withLocation, 'garden.png'), original);
  });

  test('JPEG 스캔 중 이스케이프·재시작 마커는 남기고 스캔 사이 주석과 XMP는 제거한다', () {
    // 압축 구간의 마커 경계만 확인하는 합성 스트림이다.
    const scan = [0xff, 0xda, 0, 8, 1, 1, 0, 0, 63, 0];
    const pixels = [1, 0xff, 0, 0xe1, 0xff, 0xd0, 2, 0xff, 0xd7, 3];
    final xmp = ascii.encode('http://ns.adobe.com/xap/1.0/\x00GPS');
    final input = Uint8List.fromList([
      0xff,
      0xd8,
      ...scan,
      ...pixels,
      0xff,
      0xfe,
      0,
      5,
      ...ascii.encode('GPS'),
      0xff,
      0xe1,
      0,
      xmp.length + 2,
      ...xmp,
      ...scan,
      ...pixels,
      0xff,
      0xd9,
      ...ascii.encode('GPS'),
    ]);
    expect(stripImageLocationMetadata(input, 'image/jpeg'), [
      0xff,
      0xd8,
      ...scan,
      ...pixels,
      ...scan,
      ...pixels,
      0xff,
      0xd9,
    ]);
  });

  test('PNG iTXt·zTXt는 지우고 eXIf는 방향만 남겨 CRC와 함께 다시 쓴다', () async {
    final original = testSelectedImage().bytes;
    Uint8List withChunks(List<int> metadata) => Uint8List.fromList([
      ...original.take(33),
      ...metadata,
      ...original.skip(33),
    ]);
    // IHDR 다음에 GPS 문자열을 담은 국제·압축 텍스트와 TIFF를 넣는다.
    final input = withChunks([
      ...base64Decode('AAAADGlUWHROYW1lAAAAAABHUFMlkiqG'),
      ...base64Decode('AAAAFHpUWHROYW1lAAB4AQEDAPz/R1BTAcsA61iYuIc='),
      ...base64Decode(_pngLocationExif),
    ]);
    final expected = withChunks(base64Decode(_pngOrientationExif));
    expect(await _photoUpload(input, 'garden.png'), expected);
    expect(stripImageLocationMetadata(expected, 'image/png'), expected);
  });

  test('WebP XMP와 EXIF를 제거하고 RIFF 길이와 플래그를 갱신한다', () async {
    final original = base64Decode(_singlePixelWebp);
    final withLocation = _riff([
      ..._riffChunk('VP8X', [0x0c, ...Uint8List(9)]),
      ...original.skip(12),
      ..._riffChunk('XMP ', ascii.encode('GPS!')),
      ..._riffChunk('EXIF', ascii.encode('GPS!')),
    ]);

    final upload = await _photoUpload(withLocation, 'garden.webp');

    expect(
      ByteData.sublistView(upload).getUint32(4, Endian.little),
      upload.length - 8,
    );
    expect(upload[20], 0);
    expect(upload.skip(30), original.skip(12));
    expect(withLocation[20], 0x0c);
  });

  for (final hasPrefix in [false, true]) {
    test('WebP의 홀수 길이 XMP 패딩을 제거하고 방향을 보존한다 (Exif 접두사 $hasPrefix)', () {
      final prefix = hasPrefix ? ascii.encode('Exif\x00\x00') : <int>[];
      final pixels = base64Decode(_singlePixelWebp).skip(12);
      Uint8List webp(String exif, {required bool includeXmp}) {
        return _riff([
          ..._riffChunk('VP8X', [includeXmp ? 0x0c : 0x08, ...Uint8List(9)]),
          ...pixels,
          ..._riffChunk('EXIF', [...prefix, ..._tiffPayload(exif)]),
          if (includeXmp) ..._riffChunk('XMP ', ascii.encode('GPS')),
        ]);
      }

      final input = webp(_pngLocationExif, includeXmp: true);
      final original = Uint8List.fromList(input);
      final upload = stripImageLocationMetadata(input, 'image/webp');
      expect(upload, webp(_pngOrientationExif, includeXmp: false));
      expect(input, original);
    });
  }

  test('TIFF 디렉터리 범위나 방향 값이 잘못되면 EXIF를 통째로 버리고 사진은 유지한다', () {
    final pixels = base64Decode(_singlePixelWebp).skip(12);
    final cleaned = _riff([..._riffChunk('VP8X', Uint8List(10)), ...pixels]);
    for (final tiff in [
      _tiffPayload(_pngLocationExif)..[4] = 255, // 디렉터리 시작 위치
      _tiffPayload(_pngLocationExif)..[8] = 255, // 디렉터리 항목 수
      _tiffPayload(_pngLocationExif)..[30] = 9, // 유효한 방향 범위 초과
    ]) {
      final input = _riff([
        ..._riffChunk('VP8X', [0x08, ...Uint8List(9)]),
        ...pixels,
        ..._riffChunk('EXIF', tiff),
      ]);
      expect(stripImageLocationMetadata(input, 'image/webp'), cleaned);
    }
  });

  test('메타데이터만 있는 WebP는 거부하되 원본 RIFF 길이는 수정하지 않는다', () async {
    final input = _riff(_riffChunk('XMP ', ascii.encode('GPS')));
    final original = Uint8List.fromList(input);
    final picker = _Picker(
      () async => XFile.fromData(input, name: 'empty.webp'),
    );
    await expectLater(
      ImageSelectionGateway(picker: picker).pickImage(),
      throwsA(
        isA<ImageSelectionException>().having(
          (error) => error.message,
          'message',
          '손상된 사진이에요. 다른 사진을 선택해 주세요.',
        ),
      ),
    );
    expect(input, original);
  });

  test('구간 길이 또는 끝 표시가 잘린 JPEG·PNG·WebP를 정제된 사진으로 반환하지 않는다', () {
    final png = testSelectedImage().bytes;
    final webp = base64Decode(_singlePixelWebp);
    final cases = [
      ('image/jpeg', Uint8List.fromList([0xff, 0xd8, 0xff, 0xe1, 0, 1])),
      ('image/jpeg', Uint8List.fromList([0xff, 0xd8, 0xff, 0xda, 0, 2, 0xff])),
      ('image/png', png.sublist(0, png.length - 12)),
      ('image/png', png.sublist(0, png.length - 1)),
      ('image/webp', webp.sublist(0, webp.length - 1)),
      ('image/webp', _riff([...ascii.encode('XMP '), 1, 0, 0, 0, 0])),
    ];
    for (final (type, bytes) in cases) {
      expect(
        () => stripImageLocationMetadata(bytes, type),
        throwsFormatException,
        reason: '$type (${bytes.length}바이트)',
      );
    }
  });

  test('빈 파일·10MB 초과·미지원 형식·손상된 파일은 거부한다', () async {
    final gateway = ImageSelectionGateway();
    for (final data in [
      Uint8List(0),
      Uint8List(imageMaxSizeBytes + 1),
      Uint8List.fromList([1, 2, 3]),
      Uint8List.fromList([0xff, 0xd8, 0xff, 0]),
    ]) {
      await expectLater(
        gateway.readImage(XFile.fromData(data, name: 'fake.jpg')),
        throwsA(isA<ImageSelectionException>()),
      );
    }
  });

  test('중복 선택을 막고 취소 뒤 다시 열 수 있다', () async {
    final pending = Completer<XFile?>();
    final picker = _Picker(() => pending.future);
    final gateway = ImageSelectionGateway(picker: picker);
    final first = gateway.pickImage();
    expect(await gateway.pickImage(), isNull);
    expect(picker.calls, 1);
    pending.complete(null);
    expect(await first, isNull);
    expect(await gateway.pickImage(), isNull);
    expect(picker.calls, 2);
  });

  test('권한 오류·SDK 오류는 사용자 안내로 바꾸고 선택 잠금을 해제한다', () async {
    for (final code in [
      'photo_access_denied',
      'photo_access_restricted',
      'unknown',
    ]) {
      final picker = _Picker(
        () => Future.error(
          PlatformException(code: code, message: 'private path'),
        ),
      );
      final gateway = ImageSelectionGateway(picker: picker);
      await expectLater(
        gateway.pickImage(),
        throwsA(
          isA<ImageSelectionException>()
              .having(
                (e) => e.message,
                'message',
                isNot(contains('private path')),
              )
              .having(
                (e) => e.message,
                'message',
                code == 'unknown'
                    ? imageSelectionFailureMessage
                    : '사진 접근이 제한되어 있어요. 기기 설정에서 접근 권한을 확인해 주세요.',
              ),
        ),
      );
      await expectLater(
        gateway.pickImage(),
        throwsA(isA<ImageSelectionException>()),
      );
      expect(picker.calls, 2);
    }
  });
}

// 리틀엔디언 TIFF의 설명(GPS)·방향(8)과 방향만 남긴 표준 eXIf 청크.
const _pngLocationExif =
    'AAAAJmVYSWZJSSoACAAAAAIADgECAAQAAABHUFMAEgEDAAEAAAAIAAAAAAAAAPfFbMo=';
const _pngOrientationExif =
    'AAAAGmVYSWZNTQAqAAAACAABARIAAwAAAAEACAAAAAAAAIZYMDQ=';
const _singlePixelWebp =
    'UklGRiIAAABXRUJQVlA4IBYAAAAwAQCdASoBAAEADsD+JaQAA3AAAAAA';

Uint8List _tiffPayload(String exif) {
  // PNG 청크의 길이·이름·CRC를 제외한 TIFF 본문을 WebP에서도 사용한다.
  final chunk = base64Decode(exif);
  return chunk.sublist(8, chunk.length - 4);
}

List<int> _riffChunk(String name, List<int> payload) {
  final size = ByteData(4)..setUint32(0, payload.length, Endian.little);
  return [
    ...ascii.encode(name),
    ...size.buffer.asUint8List(),
    ...payload,
    if (payload.length.isOdd) 0,
  ];
}

Uint8List _riff(List<int> chunks) {
  final size = ByteData(4)..setUint32(0, chunks.length + 4, Endian.little);
  return Uint8List.fromList([
    ...ascii.encode('RIFF'),
    ...size.buffer.asUint8List(),
    ...ascii.encode('WEBP'),
    ...chunks,
  ]);
}

Future<Uint8List> _photoUpload(Uint8List bytes, String name) async {
  final photo = await ImageSelectionGateway().readImage(
    XFile.fromData(bytes, name: name),
  );
  return Uint8List.fromList(
    await photo.toMultipartFile().finalize().expand((bytes) => bytes).toList(),
  );
}

Uint8List _jpegLocationMetadata() {
  final tiff = ByteData(56)
    ..setUint16(0, 0x4d4d)
    ..setUint16(2, 42)
    ..setUint32(4, 8)
    ..setUint16(8, 2)
    ..setUint16(10, 0x112)
    ..setUint16(12, 3)
    ..setUint32(14, 1)
    ..setUint16(18, 6)
    ..setUint16(22, 0x8825)
    ..setUint16(24, 4)
    ..setUint32(26, 1)
    ..setUint32(30, 38)
    ..setUint16(38, 1)
    ..setUint16(40, 1)
    ..setUint16(42, 2)
    ..setUint32(44, 2)
    ..setUint8(48, 0x4e);
  return Uint8List.fromList([
    0xff,
    0xe1,
    0,
    64,
    ...ascii.encode('Exif'),
    0,
    0,
    ...tiff.buffer.asUint8List(),
  ]);
}

class _Picker extends ImagePicker {
  _Picker(this.action);
  final Future<XFile?> Function() action;
  int calls = 0;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) {
    expect(source, ImageSource.gallery);
    expect(requestFullMetadata, isFalse);
    calls++;
    return action();
  }
}
