import 'dart:typed_data';

import 'json.dart';
import 'values.dart';

SupportTicketCategory? _category(JsonMap json) {
  final value = readStringOrNull(json, 'category');
  return value == null ? null : SupportTicketCategory(value);
}

/// One ticket in the user's ticket list (`SupportTicketSummary`).
final class SupportTicketSummary {
  /// Creates a summary.
  const SupportTicketSummary({
    required this.reference,
    this.subject,
    this.category,
    required this.status,
    required this.source,
    required this.createdAt,
    required this.lastMessageAt,
    this.unread = false,
    this.preview = '',
  });

  /// Decodes the API's JSON.
  factory SupportTicketSummary.fromJson(JsonMap json) => SupportTicketSummary(
        reference: readString(json, 'reference'),
        subject: readStringOrNull(json, 'subject'),
        category: _category(json),
        status: SupportTicketStatus(readString(json, 'status')),
        source: SupportTicketSource(readString(json, 'source')),
        createdAt: readDate(json, 'created_at'),
        lastMessageAt: readDate(json, 'last_message_at'),
        unread: readBool(json, 'unread', fallback: false),
        preview: readStringOrNull(json, 'preview') ?? '',
      );

  /// The ticket reference, for example `MV-7KQ2D`.
  final String reference;

  /// The subject given on the website, else the first line of the opening
  /// message.
  final String? subject;

  /// `billing`, `technical` or `general` for app tickets; website tickets may
  /// also have `account` or none.
  final SupportTicketCategory? category;

  /// The ticket's status.
  final SupportTicketStatus status;

  /// Where the ticket was opened.
  final SupportTicketSource source;

  /// When it was opened.
  final DateTime createdAt;

  /// The last customer or staff message.
  final DateTime lastMessageAt;

  /// Staff replied after the user last opened the ticket.
  final bool unread;

  /// The first 140 characters of the latest message the user can see.
  final String preview;

  /// The API's JSON.
  JsonMap toJson() => {
        'reference': reference,
        'subject': subject,
        'category': category?.value,
        'status': status.value,
        'source': source.value,
        'created_at': formatDate(createdAt),
        'last_message_at': formatDate(lastMessageAt),
        'unread': unread,
        'preview': preview,
      };

  @override
  String toString() => 'SupportTicketSummary($reference, status: $status, '
      'unread: $unread)';
}

/// The user's tickets and how many have unread replies
/// (`listSupportTickets`).
final class SupportTicketList {
  /// Creates a list.
  const SupportTicketList({required this.tickets, this.unreadCount = 0});

  /// Decodes the API's JSON.
  factory SupportTicketList.fromJson(JsonMap json) => SupportTicketList(
        tickets: readList(json, 'tickets', SupportTicketSummary.fromJson),
        unreadCount: readIntOrNull(json, 'unread_count') ?? 0,
      );

  /// Newest activity first.
  final List<SupportTicketSummary> tickets;

  /// Tickets with unread staff replies (for a badge).
  final int unreadCount;

  /// The API's JSON.
  JsonMap toJson() => {
        'tickets': [for (final t in tickets) t.toJson()],
        'unread_count': unreadCount,
      };

  @override
  String toString() =>
      'SupportTicketList(tickets: ${tickets.length}, unreadCount: $unreadCount)';
}

/// A file in a ticket conversation (`SupportTicketAttachment`).
final class SupportTicketAttachment {
  /// Creates an attachment.
  const SupportTicketAttachment({
    required this.id,
    required this.filename,
    required this.mime,
    required this.size,
  });

  /// Decodes the API's JSON.
  factory SupportTicketAttachment.fromJson(JsonMap json) =>
      SupportTicketAttachment(
        id: readInt(json, 'id'),
        filename: readString(json, 'filename'),
        mime: readString(json, 'mime'),
        size: readInt(json, 'size'),
      );

  /// Pass to `downloadSupportAttachment`.
  final int id;

  /// The file name.
  final String filename;

  /// The MIME type, for example `image/png`.
  final String mime;

  /// Size in bytes.
  final int size;

  /// The API's JSON.
  JsonMap toJson() =>
      {'id': id, 'filename': filename, 'mime': mime, 'size': size};

  @override
  String toString() => 'SupportTicketAttachment($id, $filename, $mime, $size)';
}

/// A message in a ticket conversation (`SupportTicketMessage`).
final class SupportTicketMessage {
  /// Creates a message.
  const SupportTicketMessage({
    required this.id,
    required this.from,
    this.authorName,
    this.body = '',
    required this.createdAt,
    this.attachments = const [],
  });

  /// Decodes the API's JSON.
  factory SupportTicketMessage.fromJson(JsonMap json) => SupportTicketMessage(
        id: readInt(json, 'id'),
        from: SupportMessageSender(readString(json, 'from')),
        authorName: readStringOrNull(json, 'author_name'),
        body: readStringOrNull(json, 'body') ?? '',
        createdAt: readDate(json, 'created_at'),
        attachments:
            readList(json, 'attachments', SupportTicketAttachment.fromJson),
      );

  /// 0 for the ticket's opening message.
  final int id;

  /// Who wrote it.
  final SupportMessageSender from;

  /// The staff member's display name; `null` for the customer.
  final String? authorName;

  /// Plain text. May be empty for an emailed reply that was only a picture.
  final String body;

  /// When it was sent.
  final DateTime createdAt;

  /// Files sent with the message.
  final List<SupportTicketAttachment> attachments;

  /// The API's JSON.
  JsonMap toJson() => {
        'id': id,
        'from': from.value,
        'author_name': authorName,
        'body': body,
        'created_at': formatDate(createdAt),
        'attachments': [for (final a in attachments) a.toJson()],
      };

  @override
  String toString() => 'SupportTicketMessage($id, from: $from)';
}

/// A support ticket and its conversation (`SupportTicket`).
final class SupportTicket {
  /// Creates a ticket.
  const SupportTicket({
    required this.reference,
    this.subject,
    this.category,
    required this.status,
    required this.source,
    required this.createdAt,
    required this.lastMessageAt,
    this.hasLogs = false,
    this.messages = const [],
  });

  /// Decodes the API's JSON.
  factory SupportTicket.fromJson(JsonMap json) => SupportTicket(
        reference: readString(json, 'reference'),
        subject: readStringOrNull(json, 'subject'),
        category: _category(json),
        status: SupportTicketStatus(readString(json, 'status')),
        source: SupportTicketSource(readString(json, 'source')),
        createdAt: readDate(json, 'created_at'),
        lastMessageAt: readDate(json, 'last_message_at'),
        hasLogs: readBool(json, 'has_logs', fallback: false),
        messages: readList(json, 'messages', SupportTicketMessage.fromJson),
      );

  /// The ticket reference, for example `MV-7KQ2D`.
  final String reference;

  /// The subject.
  final String? subject;

  /// The category.
  final SupportTicketCategory? category;

  /// The ticket's status.
  final SupportTicketStatus status;

  /// Where the ticket was opened.
  final SupportTicketSource source;

  /// When it was opened.
  final DateTime createdAt;

  /// The last customer or staff message.
  final DateTime lastMessageAt;

  /// App logs are stored with the ticket (cleared 30 days after they were
  /// sent).
  final bool hasLogs;

  /// Oldest first; the opening message is first.
  final List<SupportTicketMessage> messages;

  /// The API's JSON.
  JsonMap toJson() => {
        'reference': reference,
        'subject': subject,
        'category': category?.value,
        'status': status.value,
        'source': source.value,
        'created_at': formatDate(createdAt),
        'last_message_at': formatDate(lastMessageAt),
        'has_logs': hasLogs,
        'messages': [for (final m in messages) m.toJson()],
      };

  @override
  String toString() => 'SupportTicket($reference, status: $status, '
      'messages: ${messages.length})';
}

/// A file to attach to a support ticket: an image (PNG, JPEG, GIF, WebP,
/// HEIC/HEIF) or a PDF, at most 10 MB, at most 3 per request.
final class SupportAttachmentUpload {
  /// Creates an upload.
  const SupportAttachmentUpload({
    required this.filename,
    required this.mimeType,
    required this.bytes,
  });

  /// File name shown to support, for example `screenshot.png`.
  final String filename;

  /// MIME type, for example `image/png`. The server detects the real type
  /// from the contents.
  final String mimeType;

  /// The file's bytes.
  final Uint8List bytes;

  @override
  String toString() => 'SupportAttachmentUpload(filename: $filename, '
      'mimeType: $mimeType, size: ${bytes.length})';
}

/// A downloaded ticket file.
final class SupportAttachmentDownload {
  /// Creates a download.
  const SupportAttachmentDownload({
    this.filename,
    this.mimeType,
    required this.bytes,
  });

  /// From `Content-Disposition`; `null` when absent.
  final String? filename;

  /// From `Content-Type`, for example `image/png`.
  final String? mimeType;

  /// The file's bytes.
  final Uint8List bytes;

  @override
  String toString() => 'SupportAttachmentDownload(filename: $filename, '
      'mimeType: $mimeType, size: ${bytes.length})';
}

/// The body of `sendSupportLogs` (`POST /v2/support/logs`).
///
/// [appVersion] and [platform] are required by the API; when `null` the
/// client fills them from its configuration (`appVersion`, else `unknown`;
/// the platform's value). [osVersion] defaults to the operating system's
/// version where `dart:io` knows it.
final class SupportLogsRequest {
  /// Creates a log report.
  const SupportLogsRequest({
    required this.logs,
    this.message,
    this.contactEmail,
    this.appVersion,
    this.platform,
    this.osVersion,
    this.deviceModel,
  });

  /// Plain-text logs, at most 2 MB (UTF-8). Do not put secrets in them.
  final String logs;

  /// What the user describes (at most 2000 characters).
  final String? message;

  /// Reply-to address; defaults to the account's email when signed in.
  final String? contactEmail;

  /// At most 50 characters.
  final String? appVersion;

  /// Free text, at most 32 characters (`ios`, `androidtv`, …).
  final String? platform;

  /// For example `iOS 26.1` (at most 100 characters).
  final String? osVersion;

  /// For example `iPhone16,2` (at most 100 characters).
  final String? deviceModel;

  @override
  String toString() => 'SupportLogsRequest(message: $message, '
      'logs: <${logs.length} chars>)';
}

/// The body of `createSupportTicket` (`SupportTicketCreate`).
///
/// When [appVersion], [platform] or [osVersion] is `null` the client fills
/// it from its configuration, like [SupportLogsRequest].
final class SupportTicketCreate {
  /// Creates a ticket request.
  const SupportTicketCreate({
    required this.message,
    this.category,
    this.logs,
    this.appVersion,
    this.platform,
    this.osVersion,
    this.deviceModel,
    this.attachments = const [],
  });

  /// At most 5000 characters.
  final String message;

  /// The server defaults to [SupportTicketCategory.technical].
  final SupportTicketCategory? category;

  /// Plain-text app logs, at most 2 MB.
  final String? logs;

  /// At most 50 characters.
  final String? appVersion;

  /// At most 32 characters.
  final String? platform;

  /// At most 100 characters.
  final String? osVersion;

  /// At most 100 characters.
  final String? deviceModel;

  /// At most 3 files; sent as `multipart/form-data` when not empty.
  final List<SupportAttachmentUpload> attachments;

  @override
  String toString() => 'SupportTicketCreate(category: $category, '
      'attachments: ${attachments.length})';
}

/// The body of `replySupportTicket` (`SupportTicketReply`).
final class SupportTicketReply {
  /// Creates a reply.
  const SupportTicketReply({
    required this.body,
    this.logs,
    this.attachments = const [],
  });

  /// At most 5000 characters.
  final String body;

  /// Replaces the ticket's logs (at most 2 MB).
  final String? logs;

  /// At most 3 files; sent as `multipart/form-data` when not empty.
  final List<SupportAttachmentUpload> attachments;

  @override
  String toString() => 'SupportTicketReply(attachments: ${attachments.length})';
}
