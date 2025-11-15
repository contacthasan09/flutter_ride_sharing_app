// models/notification_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final Map<String, dynamic> data;
  final String type;
  final DateTime createdAt;
  final bool read;
  final DateTime? readAt;
  final bool isSystemNotification;
  final String source;
  final bool critical;
  final String priority;
  final String? messageId;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.data,
    required this.type,
    required this.createdAt,
    required this.read,
    this.readAt,
    required this.isSystemNotification,
    required this.source,
    required this.critical,
    required this.priority,
    this.messageId,
  });

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      id: doc.id,
      userId: data['userId'] ?? '',
      title: data['title'] ?? '',
      body: data['body'] ?? '',
      data: Map<String, dynamic>.from(data['data'] ?? {}),
      type: data['type'] ?? 'general',
      createdAt: (data['createdAt'] as Timestamp).toDate(),
      read: data['read'] ?? false,
      readAt: data['readAt'] != null ? (data['readAt'] as Timestamp).toDate() : null,
      isSystemNotification: data['isSystemNotification'] ?? false,
      source: data['source'] ?? 'direct',
      critical: data['critical'] ?? false,
      priority: data['priority'] ?? 'normal',
      messageId: data['messageId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'body': body,
      'data': data,
      'type': type,
      'createdAt': Timestamp.fromDate(createdAt),
      'read': read,
      'readAt': readAt != null ? Timestamp.fromDate(readAt!) : null,
      'isSystemNotification': isSystemNotification,
      'source': source,
      'critical': critical,
      'priority': priority,
      if (messageId != null) 'messageId': messageId,
    };
  }

  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    Map<String, dynamic>? data,
    String? type,
    DateTime? createdAt,
    bool? read,
    DateTime? readAt,
    bool? isSystemNotification,
    String? source,
    bool? critical,
    String? priority,
    String? messageId,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      data: data ?? this.data,
      type: type ?? this.type,
      createdAt: createdAt ?? this.createdAt,
      read: read ?? this.read,
      readAt: readAt ?? this.readAt,
      isSystemNotification: isSystemNotification ?? this.isSystemNotification,
      source: source ?? this.source,
      critical: critical ?? this.critical,
      priority: priority ?? this.priority,
      messageId: messageId ?? this.messageId,
    );
  }
}