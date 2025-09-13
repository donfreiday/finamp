import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:logging/logging.dart';

import '../../models/jellyfin_models.dart';
import '../../services/music_player_background_task.dart';
import '../../services/jellyfin_api_helper.dart';

class DeleteTrackButton extends StatelessWidget {
  const DeleteTrackButton({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final audioHandler = GetIt.instance<MusicPlayerBackgroundTask>();

    return StreamBuilder<MediaItem?>(
      stream: audioHandler.mediaItem,
      builder: (context, snapshot) {
        final item = snapshot.data?.extras?["itemJson"] == null
            ? null
            : BaseItemDto.fromJson(snapshot.data!.extras!["itemJson"]);

        return IconButton(
          tooltip: "Delete track and skip",
          icon: const Icon(
            Icons.delete_forever,
            color: Colors.red,
          ),
          onPressed: item != null
              ? () async => await _deleteTrackAndSkip(context, item, audioHandler)
              : null,
          iconSize: 24,
        );
      },
    );
  }

  Future<void> _deleteTrackAndSkip(
    BuildContext context,
    BaseItemDto item,
    MusicPlayerBackgroundTask audioHandler,
  ) async {
    final jellyfinApiHelper = GetIt.instance<JellyfinApiHelper>();
    final logger = Logger("DeleteTrackButton");

    try {
      // Skip to next track first
      await audioHandler.skipToNext();

      // Then delete the item from Jellyfin server
      await jellyfinApiHelper.deleteItem(item.id!);

      logger.info("Successfully deleted track: ${item.name} (${item.id})");

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Deleted '${item.name ?? "Unknown"}'"),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      logger.severe("Failed to delete track: ${item.name} (${item.id})", e);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to delete '${item.name ?? "Unknown"}': $e"),
            backgroundColor: Colors.red[900],
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }
}