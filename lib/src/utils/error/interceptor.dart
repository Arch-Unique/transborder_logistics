import 'dart:io';

import 'package:dio/dio.dart' hide Response;
import 'package:dio/dio.dart' as dio show Response;
import 'package:get/get.dart' hide Response;
import 'package:transborder_logistics/src/global/services/barrel.dart';

class AppDioInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    late String failure;
    bool isServerError = false;
    print(err);
    switch (err.type) {
      case DioExceptionType.badResponse:
        {
          print(err.response);
          String message = "An error ocurred";
          // if (err.response != null) {
          //   if (err.response?.data != null) {
          //     if (err.response?.data is Map<String, dynamic>) {
          //       // Check if it's a map
          //       if (err.response?.data["errors"] != null) {
          //         message = handleError(err.response?.data["errors"]);
          //       }
          //     } else {
          //       // Check if it's a list
          //       isServerError = true;
          //       message = "Server Internal Error";
          //     }
          //   }
          // }
          failure = message;
          break;
        }
      case DioExceptionType.cancel:
        // Handle cancellation error
        failure = "Request cancelled.";
        break;

      case DioExceptionType.sendTimeout:
        // Handle send timeout error
        failure = "Request timed out while sending data.";
        break;

      case DioExceptionType.receiveTimeout:
        // Handle receive timeout error
        failure = "Request timed out while receiving data.";
        break;

      case DioExceptionType.unknown:
        // Handle unknown error
        failure = "An unknown error occurred.";
        if (err.error is SocketException) {
          failure = "Network Unavailable";
        }

        break;

      case DioExceptionType.connectionTimeout:
        // Handle connection timeout error
        failure = "Connection to the server timed out.";
        break;

      case DioExceptionType.badCertificate:
        // Handle bad certificate error
        failure = "Encountered a bad SSL certificate.";
        break;

      case DioExceptionType.connectionError:
        // Handle connection error
        failure = "Encountered a connection error.";
        break;
    }
    if (!isServerError) {
      // Ui.showError(failure);
    }
    if (err.response?.statusCode == 401 && Get.isRegistered<AppService>()) {
      Get.find<AppService>().endSession();
    }
    if (err.response == null) {
      handler.resolve(
        dio.Response(
          requestOptions: RequestOptions(),
          statusCode: 0,
          statusMessage: "Network Unavailable",
        ),
      );
    } else {
      handler.resolve(err.response!);
    }
    // super.onError(err, handler);
  }

  static String handleError(dynamic msg) {
    if (msg is List) {
      if (msg.length == 1) {
        return msg[0];
      }
      return msg.join("\n");
    }
    return msg.toString();
  }
}
