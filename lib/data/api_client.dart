import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:get/get_connect/http/src/request/request.dart';
import 'package:ride_sharing_user_app/data/error_response.dart';

import 'package:ride_sharing_user_app/util/app_constants.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'package:path/path.dart';

class ApiClient extends GetxService {
  final String appBaseUrl;
  final SharedPreferences sharedPreferences;
  static String get noInternetMessage => 'connection_to_api_server_failed'.tr;

  /// Prints why a request failed. Before, every error (a slow server, a
  /// parsing bug) silently became "no internet".
  void _logFailure(String? uri, Object error) {
    if (kDebugMode) {
      print('====> API Failed: $uri -> ${error.runtimeType}: $error');
    }
  }
  final int timeoutInSeconds = 30;

  late String token;
  late Map<String, String> _mainHeaders;

  /// The headers with the language the app shows now, so the server answers
  /// in that language (it used to keep the language from app start).
  Map<String, String> get _currentHeaders => {
        ..._mainHeaders,
        AppConstants.localization:
            sharedPreferences.getString(AppConstants.languageCode) ??
                AppConstants.languages[1].languageCode,
      };

  ApiClient({required this.appBaseUrl, required this.sharedPreferences}) {
    token = sharedPreferences.getString(AppConstants.token) ?? '';
    if (kDebugMode) {
      print('Token: $token');
    }
    updateHeader(
      token,
      sharedPreferences.getString(AppConstants.languageCode) ?? '',
      '0',
      '0',
      '',
    );
  }

  void updateHeader(String token, String? languageCode, String? latitude,
      String? longitude, String zoneId) {
    Map<String, String> header = {
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
      AppConstants.localization:
          languageCode ?? AppConstants.languages[0].languageCode,
      'zoneId': zoneId,
      'Authorization': 'Bearer $token',
    };
    _mainHeaders = header;
  }

  Future<Response> getData(
    String uri, {
    Map<String, dynamic>? query,
    Map<String, String>? headers,
  }) async {
    try {
      final fullUri = Uri.parse(appBaseUrl + uri).replace(
        queryParameters:
            query?.map((key, value) => MapEntry(key, value.toString())),
      );

      if (kDebugMode) {
        log('====> API Call: $fullUri\nHeaders: ${headers ?? _currentHeaders}');
      }

      http.Response response = await http
          .get(
            fullUri,
            headers: headers ?? _currentHeaders,
          )
          .timeout(Duration(seconds: timeoutInSeconds));

      return handleResponse(response, uri);
    } catch (e) {
      _logFailure(uri, e);
      return Response(statusCode: 1, statusText: noInternetMessage);
    }
  }

  Future<Response> postData(String uri, dynamic body,
      {Map<String, String>? headers}) async {
    try {
      if (kDebugMode) {
        log('====> API Call: $uri\nHeader: $_mainHeaders');
        log('====> API Body: $body');
      }
      http.Response response = await http
          .post(
            Uri.parse(appBaseUrl + uri),
            body: jsonEncode(body),
            headers: headers ?? _currentHeaders,
          )
          .timeout(Duration(seconds: timeoutInSeconds));
      return handleResponse(response, uri);
    } catch (e) {
      _logFailure(uri, e);
      return Response(statusCode: 1, statusText: noInternetMessage);
    }
  }

  Future<Response> postMultipartData(
      String uri,
      Map<String, String> body,
      List<MultipartBody> multipartBody,
      MultipartBody? logo,
      List<MultipartDocument> otherFile,
      {Map<String, String>? headers}) async {
    try {
      if (kDebugMode) {
        log('====> API Call: $uri\nHeader: $_mainHeaders');
        log('====> API Body: $body with ${multipartBody.length} picture');
      }
      http.MultipartRequest request =
          http.MultipartRequest('POST', Uri.parse(appBaseUrl + uri));
      final Map<String, String> reqHeaders = Map.from(headers ?? _currentHeaders);
      reqHeaders.remove('Content-Type');
      request.headers.addAll(reqHeaders);

      if (logo != null && logo.file != null && File(logo.file!.path).existsSync()) {
        Uint8List list = await logo.file!.readAsBytes();
        request.files.add(http.MultipartFile(
          logo.key,
          logo.file!.readAsBytes().asStream(),
          list.length,
          filename: '${DateTime.now().toString()}.png',
        ));
      }

      for (MultipartBody multipart in multipartBody) {
        if (multipart.file != null && File(multipart.file!.path).existsSync()) {
          Uint8List list = await multipart.file!.readAsBytes();
          String fileName = basename(multipart.file!.path);
          if (!fileName.contains('.')) {
            fileName = '${DateTime.now().toString()}.png';
          }
          request.files.add(http.MultipartFile(
            multipart.key,
            multipart.file!.readAsBytes().asStream(),
            list.length,
            filename: fileName,
          ));
        }
      }

      if (otherFile.isNotEmpty) {
        for (MultipartDocument file in otherFile) {
          if (file.file?.path != null && File(file.file!.path!).existsSync()) {
            File aaa = File(file.file!.path!);
            Uint8List list0 = await aaa.readAsBytes();
            var part = http.MultipartFile(
                'other_documents[]', aaa.readAsBytes().asStream(), list0.length,
                filename: basename(aaa.path));
            request.files.add(part);
          }
        }
      }

      request.fields.addAll(body);
      http.Response response = await http.Response.fromStream(
          await request.send().timeout(const Duration(seconds: 60)));
      return handleResponse(response, uri);
    } catch (e) {
      if (kDebugMode) {
        log('====> Multipart Error ($uri): $e');
      }
      return Response(statusCode: 1, statusText: noInternetMessage);
    }
  }

  Future<Response> postMultipartDataConversation(
      String? uri, Map<String, String> body, List<MultipartBody>? multipartBody,
      {Map<String, String>? headers, PlatformFile? otherFile}) async {
    http.MultipartRequest request =
        http.MultipartRequest('POST', Uri.parse(appBaseUrl + uri!));
    request.headers.addAll(headers ?? _currentHeaders);

    if (otherFile != null) {
      request.files.add(http.MultipartFile('files[${multipartBody!.length}]',
          otherFile.readStream!, otherFile.size,
          filename: basename(otherFile.name)));
    }
    if (multipartBody != null) {
      for (MultipartBody multipart in multipartBody) {
        Uint8List list = await multipart.file!.readAsBytes();
        request.files.add(http.MultipartFile(
          multipart.key,
          multipart.file!.readAsBytes().asStream(),
          list.length,
          filename: multipart.file!.name,
        ));
      }
    }
    request.fields.addAll(body);
    http.Response response =
        await http.Response.fromStream(await request.send());
    return handleResponse(response, uri);
  }

  Future<Response> postMultipartMergeWithImageAndDocument(
      String? uri, Map<String, String> body, List<MultipartBody>? multipartBody,
      {Map<String, String>? headers,
      List<MultipartDocument>? documents}) async {
    if (kDebugMode) {
      print('====> API Call: $uri\nHeader: $_mainHeaders');
      print(
          '====> API Body: $body with ${multipartBody?.length} picture with ${documents?.length} Document');
    }

    int i = 0;
    http.MultipartRequest request =
        http.MultipartRequest('POST', Uri.parse(appBaseUrl + uri!));
    request.headers.addAll(headers ?? _currentHeaders);

    if (multipartBody != null) {
      for (MultipartBody multipart in multipartBody) {
        Uint8List list = await multipart.file!.readAsBytes();
        request.files.add(http.MultipartFile(
          'files[$i]',
          multipart.file!.readAsBytes().asStream(),
          list.length,
          filename: '${DateTime.now().toString()}.png',
        ));
        i++;
      }
    }

    if (documents != null) {
      for (MultipartDocument document in documents) {
        request.files.add(http.MultipartFile(
            'files[$i]', document.file!.readStream!, document.file!.size,
            filename: basename(document.file!.name)));
        i++;
      }
    }

    request.fields.addAll(body);
    http.Response response =
        await http.Response.fromStream(await request.send());
    return handleResponse(response, uri);
  }

  Future<Response> putData(String uri, dynamic body,
      {Map<String, String>? headers}) async {
    try {
      if (kDebugMode) {
        log('====> API Call: $uri\nHeader: $_mainHeaders');
        log('====> API Body: $body');
      }
      http.Response response = await http
          .put(
            Uri.parse(appBaseUrl + uri),
            body: jsonEncode(body),
            headers: headers ?? _currentHeaders,
          )
          .timeout(Duration(seconds: timeoutInSeconds));
      return handleResponse(response, uri);
    } catch (e) {
      _logFailure(uri, e);
      return Response(statusCode: 1, statusText: noInternetMessage);
    }
  }

  Future<Response> deleteData(String uri,
      {Map<String, String>? headers}) async {
    try {
      if (kDebugMode) {
        log('====> API Call: $uri\nHeader: $_mainHeaders');
      }
      http.Response response = await http
          .delete(
            Uri.parse(appBaseUrl + uri),
            headers: headers ?? _currentHeaders,
          )
          .timeout(Duration(seconds: timeoutInSeconds));
      return handleResponse(response, uri);
    } catch (e) {
      _logFailure(uri, e);
      return Response(statusCode: 1, statusText: noInternetMessage);
    }
  }

  Response handleResponse(http.Response response, String uri) {
    try {
      return _handleResponse(response, uri);
    } catch (e) {
      _logFailure(uri, e);
      dynamic body;
      try {
        body = jsonDecode(response.body);
      } catch (_) {
        body = response.body;
      }
      return Response(
        statusCode: response.statusCode,
        body: body,
        bodyString: response.body,
        statusText: response.reasonPhrase,
      );
    }
  }

  Response _handleResponse(http.Response response, String uri) {
    dynamic body;
    try {
      body = jsonDecode(response.body);
      // ignore: empty_catches
    } catch (e) {}
    Response localResponse = Response(
      body: body ?? response.body,
      bodyString: response.body.toString(),
      request: Request(
          headers: response.request!.headers,
          method: response.request!.method,
          url: response.request!.url),
      headers: response.headers,
      statusCode: response.statusCode,
      statusText: response.reasonPhrase,
    );
    if (localResponse.statusCode != 200 &&
        localResponse.body != null &&
        localResponse.body is! String) {
      if (localResponse.body.toString().startsWith('{errors: [{code:')) {
        ErrorResponse errorResponse =
            ErrorResponse.fromJson(localResponse.body);
        localResponse = Response(
            statusCode: localResponse.statusCode,
            body: localResponse.body,
            statusText: errorResponse.errors![0].message);
      } else if (localResponse.body.toString().startsWith('{message')) {
        localResponse = Response(
            statusCode: localResponse.statusCode,
            body: localResponse.body,
            statusText: localResponse.body['message']?.toString());
      }
    } else if (localResponse.statusCode != 200 && localResponse.body == null) {
      localResponse = Response(statusCode: 0, statusText: noInternetMessage);
    }
    if (kDebugMode) {
      log('====> API Response: [${localResponse.statusCode}] $uri\n${localResponse.body}');
    }
    return localResponse;
  }
}

class MultipartBody {
  String key;
  XFile? file;
  MultipartBody(this.key, this.file);
}

class MultipartDocument {
  String key;
  PlatformFile? file;
  MultipartDocument(this.key, this.file);
}
