import 'package:video_player/video_player.dart';

/// Sumber video dari URL media (web: Blob URL, mobile: file://).
VideoPlayerController createVideoController(String url) =>
    VideoPlayerController.networkUrl(Uri.parse(url));
