import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../app/solo_services_scope.dart';
import '../../core/auth/solo_session_scope.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_transport.dart';

/// Private images use the existing protected API, never a public URL or a token in a URL.
final class ProfilePhotoApi {
  const ProfilePhotoApi(this.client);
  final ApiClient client;
  static const path = ['v1', 'me', 'profile', 'photo'];
  static const maxBytes = 512 * 1024;

  Future<Uint8List?> load({String? travelerId}) async {
    final result = await client.request(ApiMethod.get, [
      ...path, if (travelerId != null) travelerId,
    ]);
    if (result == null) return null;
    if (result is! Map || result['base64'] is! String) {
      throw const FormatException('Invalid photo response');
    }
    final encoded = result['base64'] as String;
    if (encoded.length > 700000) throw const FormatException('Photo too large');
    final bytes = base64Decode(encoded);
    if (bytes.length > maxBytes) throw const FormatException('Photo too large');
    return bytes;
  }

  Future<void> upload(Uint8List bytes) async {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const FormatException('Photo too large');
    }
    await client.request(ApiMethod.put, path, body: {'base64': base64Encode(bytes)});
  }

  Future<void> remove() async { await client.request(ApiMethod.delete, path); }
}

class ProfilePhotoAvatar extends StatefulWidget {
  const ProfilePhotoAvatar({super.key, this.travelerId, this.own = false,
    this.revision, required this.radius, required this.backgroundColor,
    required this.child, this.previewImage, this.foregroundImage,
    this.onForegroundImageError});
  final String? travelerId;
  final bool own;
  final String? revision;
  final double radius;
  final Color backgroundColor;
  final Widget child;
  final ImageProvider? previewImage;
  final ImageProvider? foregroundImage;
  final ImageErrorListener? onForegroundImageError;

  @override
  State<ProfilePhotoAvatar> createState() => _ProfilePhotoAvatarState();
}

class _ProfilePhotoAvatarState extends State<ProfilePhotoAvatar> {
  Future<Uint8List?>? _photo;
  Object? _requestKey;

  void _refresh() {
    final services = context.dependOnInheritedWidgetOfExactType<SoloServicesScope>()?.services;
    final session = context.dependOnInheritedWidgetOfExactType<SoloSessionScope>()?.notifier;
    final account = session?.identity?.userId;
    final target = widget.own ? account : widget.travelerId;
    final requestKey = (services, account, session?.generation, target, widget.revision);
    if (_requestKey == requestKey) return;
    _requestKey = requestKey;
    _photo = services == null || account == null || target == null ? null :
        ProfilePhotoApi(services.protectedApi).load(travelerId: widget.own ? null : target);
  }

  @override
  void didChangeDependencies() { super.didChangeDependencies(); _refresh(); }

  @override
  void didUpdateWidget(covariant ProfilePhotoAvatar oldWidget) {
    super.didUpdateWidget(oldWidget); _refresh();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
    key: ValueKey(_requestKey), future: _photo,
    builder: (context, snapshot) {
      final bytes = snapshot.connectionState == ConnectionState.done && !snapshot.hasError
          ? snapshot.data : null;
      final preview = widget.previewImage;
      final fallback = widget.foregroundImage ??
          (preview is NetworkImage || (!widget.own && widget.travelerId == null) ? preview : null);
      final image = bytes != null ? MemoryImage(bytes) : fallback;
      return CircleAvatar(radius: widget.radius, backgroundColor: widget.backgroundColor,
        foregroundImage: image,
        onForegroundImageError: image == null ? null : (widget.onForegroundImageError ?? (_, _) {}),
        child: widget.child);
    },
  );
}
