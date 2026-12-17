/// 學生照片來源：校務資訊系統 A0207S（個人資料）頁的 `imgSTD_PIC`。
///
/// 需要 webap 的登入 Session（`.PaAuth`）；App 只有在使用者已於校務入口
/// 以驗證碼登入時才會有這個 Session。沒有 Session、頁面沒有照片、或回傳
/// 的不是圖片時一律回傳 null，由 UI 顯示預設頭像。
///
/// 隱私：照片只在記憶體中回傳，不快取到檔案、不寫日誌、不輸出 base64。
library;

import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/constants/app_constants.dart';
import '../../core/network/webforms_client.dart';
import '../parsers/student_profile_parser.dart';
import '../parsers/webforms_parsers.dart';

class WebFormsStudentPhotoApi {
  WebFormsStudentPhotoApi(this._dio);

  final Dio _dio;

  /// 單張照片上限 5 MB，避免佔用過多記憶體。
  static const int maxBytes = 5 * 1024 * 1024;

  Future<Uint8List?> load() async {
    try {
      final page = await webFormsSend<String>(
        _dio,
        AppConstants.studentProfilePath,
        options: Options(responseType: ResponseType.plain),
      );
      final pageUri = webFormsResolve(_dio, AppConstants.studentProfilePath);
      final html = page.data ?? '';
      if (html.isEmpty ||
          isRedirectShell(html) ||
          html.contains('未檢測到您的登入資訊')) {
        return null;
      }

      final source = parseStudentProfile(html).photoSource?.trim() ?? '';
      if (source.isEmpty) return null;

      final imageUri = pageUri.resolve(source);
      // 只接受校務系統同主機的圖片，避免被外部網址帶走 Session。
      if (imageUri.host != pageUri.host ||
          (imageUri.scheme != 'https' && imageUri.scheme != 'http')) {
        return null;
      }

      final image = await webFormsSend<List<int>>(
        _dio,
        imageUri.toString(),
        options: Options(
          responseType: ResponseType.bytes,
          headers: {'Accept': 'image/*', 'Referer': pageUri.toString()},
        ),
      );
      final bytes = image.data;
      if (bytes == null || bytes.isEmpty || bytes.length > maxBytes) {
        return null;
      }
      if (!_isImage(bytes)) return null;
      return Uint8List.fromList(bytes);
    } catch (_) {
      // 沒有 webap Session（需要圖形驗證碼）或照片讀取失敗：使用預設頭像。
      return null;
    }
  }

  /// 只接受 JPEG / PNG 檔頭，避免把登入頁 HTML 當成圖片顯示。
  bool _isImage(List<int> bytes) {
    if (bytes.length < 4) return false;
    final isJpeg = bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF;
    final isPng =
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47;
    return isJpeg || isPng;
  }
}
