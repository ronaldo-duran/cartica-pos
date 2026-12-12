import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Un SMS tal como llega al celular. El texto vive solo en memoria mientras
/// se lee; nunca se guarda (RNF-014-01).
class RawSms {
  const RawSms({
    required this.sender,
    required this.body,
    required this.receivedAt,
  });

  final String sender;
  final String body;
  final DateTime receivedAt;
}

/// Los SMS que llegan a este equipo (RF-014-05). Solo Android los entrega.
abstract class SmsInbox {
  bool get supported;

  /// Si ya tiene el permiso de leer SMS.
  Future<bool> granted();

  /// Pide el permiso; true si la persona lo dio.
  Future<bool> request();

  /// SMS nuevos mientras la app este abierta.
  Stream<RawSms> get messages;
}

/// Windows, o pruebas: no hay SMS.
class NoSmsInbox implements SmsInbox {
  const NoSmsInbox();

  @override
  bool get supported => false;

  @override
  Future<bool> granted() async => false;

  @override
  Future<bool> request() async => false;

  @override
  Stream<RawSms> get messages => const Stream.empty();
}

/// Android: `MainActivity.kt` registra el receptor de SMS solo mientras
/// alguien escucha.
class ChannelSmsInbox implements SmsInbox {
  ChannelSmsInbox();

  static const _methods = MethodChannel('cartica_pos/sms');
  static const _events = EventChannel('cartica_pos/sms/events');

  @override
  bool get supported => true;

  @override
  Future<bool> granted() async =>
      await _methods.invokeMethod<bool>('granted') ?? false;

  @override
  Future<bool> request() async =>
      await _methods.invokeMethod<bool>('request') ?? false;

  @override
  Stream<RawSms> get messages => _events.receiveBroadcastStream().map((e) {
    final map = (e as Map<Object?, Object?>).cast<String, Object?>();
    final millis = map['received_at'];
    return RawSms(
      sender: map['sender'] as String? ?? '',
      body: map['body'] as String? ?? '',
      receivedAt: millis is int
          ? DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true)
          : DateTime.now().toUtc(),
    );
  });
}

final smsInboxProvider = Provider<SmsInbox>(
  (ref) => Platform.isAndroid ? ChannelSmsInbox() : const NoSmsInbox(),
);
