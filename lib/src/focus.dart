import 'dart:convert';

import 'package:flutter_single_instance/flutter_single_instance.dart';
import 'package:flutter_single_instance/src/generated/focus.pbgrpc.dart';
import 'package:grpc/grpc.dart';

/// Handles focus and data requests from other instances.
class FocusService extends FocusServiceBase {
  /// Creates the service used by both discovery APIs.
  FocusService({this.accepting, this.strictFocus = false});

  /// Returns false once the application starts shutting down.
  final bool Function()? accepting;

  /// The simple API historically activates the window even if delivery fails.
  final bool strictFocus;

  @override
  Future<InstanceResponse> sendRequest(
    ServiceCall call,
    InstanceRequest request,
  ) async {
    if (accepting?.call() == false) {
      throw GrpcError.unavailable('Instance is stopping');
    }
    final handler = FlutterSingleInstance.onRequest;
    if (handler == null) {
      throw GrpcError.unimplemented('No request handler registered');
    }

    final Object? metadata;
    try {
      metadata = jsonDecode(utf8.decode(request.metadata));
    } on FormatException {
      throw GrpcError.invalidArgument('Invalid JSON metadata');
    }
    if (metadata is! Map<String, dynamic>) {
      throw GrpcError.invalidArgument('Expected a JSON object');
    }

    try {
      final reply = await handler(metadata);
      return InstanceResponse(data: utf8.encode(jsonEncode(reply)));
    } catch (_) {
      // Handler errors may contain private application data.
      throw GrpcError.internal('Request handler failed');
    }
  }

  @override
  Future<FocusResponse> focus(ServiceCall call, FocusRequest request) async {
    // whe're still in the same package and should log with the same logger
    // ignore: invalid_use_of_protected_member
    final logger = FlutterSingleInstance().logger;

    logger.finest('Received focus request from another instance');

    if (accepting?.call() == false) {
      return FocusResponse(success: false, error: 'Instance unavailable');
    }
    final handler = FlutterSingleInstance.onFocus;
    if (handler != null || strictFocus) {
      try {
        final metadata = request.metadata.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(utf8.decode(request.metadata)) as Map<String, dynamic>;
        if (handler != null) {
          await handler(metadata);
        } else if (metadata.isNotEmpty) {
          return FocusResponse(success: false, error: 'No focus handler');
        }
      } catch (e, s) {
        logger.finest('Failed to run onFocus hook', e, s);
        if (strictFocus) {
          return FocusResponse(success: false, error: 'Focus handler failed');
        }
      }
    }

    if (request.bringToFront) {
      try {
        await windowManager.focus();

        logger.finest('Window focused');
      } catch (e) {
        logger.finest('Failed to focus window', e);

        return FocusResponse(success: false, error: e.toString());
      }
    }

    return FocusResponse(success: true);
  }
}
