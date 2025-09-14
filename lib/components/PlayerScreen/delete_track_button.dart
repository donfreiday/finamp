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

        return GestureDetector(
          onTap: item != null
              ? () async => await _deleteTrackAndSkip(context, item, audioHandler)
              : null,
          onLongPress: item != null
              ? () => _showDeleteOptions(context, item, audioHandler)
              : null,
          child: Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.delete_forever,
              color: item != null ? Colors.red : Colors.grey,
              size: 24,
            ),
          ),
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

  void _showDeleteOptions(
    BuildContext context,
    BaseItemDto item,
    MusicPlayerBackgroundTask audioHandler,
  ) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.music_note, color: Colors.red),
                title: const Text('Delete Track'),
                subtitle: Text(item.name ?? 'Unknown'),
                onTap: () {
                  Navigator.pop(context);
                  _deleteTrackAndSkip(context, item, audioHandler);
                },
              ),
              if (item.albumId != null)
                ListTile(
                  leading: const Icon(Icons.album, color: Colors.red),
                  title: const Text('Delete Album'),
                  subtitle: Text(item.album ?? 'Unknown Album'),
                  onTap: () {
                    Navigator.pop(context);
                    _deleteAlbum(context, item, audioHandler);
                  },
                ),
              if (item.albumArtists?.isNotEmpty == true)
                ListTile(
                  leading: const Icon(Icons.person, color: Colors.red),
                  title: const Text('Delete Artist'),
                  subtitle: Text(item.albumArtists!.first.name ?? 'Unknown Artist'),
                  onTap: () {
                    Navigator.pop(context);
                    _deleteArtist(context, item, audioHandler);
                  },
                ),
              ListTile(
                leading: const Icon(Icons.cancel),
                title: const Text('Cancel'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _deleteAlbum(
    BuildContext context,
    BaseItemDto item,
    MusicPlayerBackgroundTask audioHandler,
  ) async {
    if (item.albumId == null) return;

    final jellyfinApiHelper = GetIt.instance<JellyfinApiHelper>();
    final logger = Logger("DeleteTrackButton");

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Album'),
          content: Text('Are you sure you want to delete the entire album "${item.album ?? "Unknown"}"? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      // Skip to next track first
      await audioHandler.skipToNext();

      // Delete the album from Jellyfin server
      await jellyfinApiHelper.deleteItem(item.albumId!);

      logger.info("Successfully deleted album: ${item.album} (${item.albumId})");

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Deleted album '${item.album ?? "Unknown"}'"),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      logger.severe("Failed to delete album: ${item.album} (${item.albumId})", e);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to delete album '${item.album ?? "Unknown"}': $e"),
            backgroundColor: Colors.red[900],
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }

  Future<void> _deleteArtist(
    BuildContext context,
    BaseItemDto item,
    MusicPlayerBackgroundTask audioHandler,
  ) async {
    if (item.albumArtists?.isEmpty != false) return;

    final artist = item.albumArtists!.first;
    final jellyfinApiHelper = GetIt.instance<JellyfinApiHelper>();
    final logger = Logger("DeleteTrackButton");

    // Show confirmation dialog
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Artist'),
          content: Text('Are you sure you want to delete the entire artist "${artist.name ?? "Unknown"}"? This will delete all albums and tracks by this artist. This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      // Skip to next track first
      await audioHandler.skipToNext();

      // Delete the artist from Jellyfin server
      await jellyfinApiHelper.deleteItem(artist.id!);

      logger.info("Successfully deleted artist: ${artist.name} (${artist.id})");

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Deleted artist '${artist.name ?? "Unknown"}'"),
            backgroundColor: Colors.red[700],
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      logger.severe("Failed to delete artist: ${artist.name} (${artist.id})", e);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to delete artist '${artist.name ?? "Unknown"}': $e"),
            backgroundColor: Colors.red[900],
            duration: const Duration(seconds: 4),
          ),
        );
      }
    }
  }
}