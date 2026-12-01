import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/model.dart';
import '../l10n/ui_strings.dart';
import '../ui/widgets.dart';

/// Reload the public product image on page entry. A failed or slow request
/// keeps the bundled picture visible without holding up recorder controls.
class NoteHaloImage extends StatefulWidget {
  const NoteHaloImage({super.key, required this.server});
  final String server;

  @override
  State<NoteHaloImage> createState() => _NoteHaloImageState();
}

class _NoteHaloImageState extends State<NoteHaloImage> {
  late Future<NetworkImage?> remote = refresh();

  Future<NetworkImage?> refresh() async {
    final base = Uri.tryParse(widget.server);
    if (base == null ||
        !['http', 'https'].contains(base.scheme) ||
        base.host.isEmpty)
      return null;
    final image = NetworkImage(
      base.resolve('/team/device-media/note-halo.jpg').toString(),
    );
    await image.evict();
    return image;
  }

  @override
  void didUpdateWidget(NoteHaloImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.server != widget.server) remote = refresh();
  }

  @override
  Widget build(BuildContext context) {
    final bundled = Image.asset(
      'assets/device-media/note-halo.jpg',
      package: kIsWeb ? 'teno_mobile' : null,
      fit: BoxFit.contain,
      excludeFromSemantics: true,
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 216),
        child: AspectRatio(
          aspectRatio: 1,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: FutureBuilder<NetworkImage?>(
              future: remote,
              builder: (context, snapshot) {
                final image = snapshot.data;
                if (snapshot.connectionState != ConnectionState.done ||
                    image == null)
                  return bundled;
                return Image(
                  image: image,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                  frameBuilder: (_, child, frame, sync) =>
                      frame == null && !sync ? bundled : child,
                  errorBuilder: (_, error, stack) => bundled,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class RecorderProductPage extends StatelessWidget {
  const RecorderProductPage({super.key, required this.model});
  final TenoModel model;

  @override
  Widget build(BuildContext context) => PageFrame(
    title: 'Note Halo',
    child: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        NoteHaloImage(server: model.runtime?.session.server ?? ''),
        const SizedBox(height: 18),
        const UiText(
          'Use the Teno mobile app to connect and sync your recorder.',
          textAlign: TextAlign.center,
        ),
      ],
    ),
  );
}
