import 'dart:io';

/// Class representing a picked file with its metadata
class PickedFileInfo {
  /// Absolute path to the file
  final String path;

  /// File name with extension
  final String name;

  /// File size in bytes
  final int size;

  /// File content as bytes (optional)
  final List<int>? bytes;

  /// Creates a new PickedFileInfo instance
  PickedFileInfo({
    required this.path,
    required this.name,
    required this.size,
    this.bytes,
  });

  /// Get file extension (lowercase)
  String get extension {
    return name.split('.').last.toLowerCase();
  }

  /// Check if file is an image
  bool get isImage {
    const imageExtensions = ['jpg', 'jpeg', 'png', 'gif', 'bmp', 'webp'];
    return imageExtensions.contains(extension);
  }

  /// Check if file is a video
  bool get isVideo {
    const videoExtensions = ['mp4', 'mov', 'avi', 'mkv', 'webm'];
    return videoExtensions.contains(extension);
  }

  /// Check if file is a document
  bool get isDocument {
    const docExtensions = [
      'pdf',
      'doc',
      'docx',
      'txt',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
    ];
    return docExtensions.contains(extension);
  }

  /// Get File object
  File get file => File(path);

  /// Get MIME type based on extension
  String get mimeType {
    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'ppt':
        return 'application/vnd.ms-powerpoint';
      case 'pptx':
        return 'application/vnd.openxmlformats-officedocument.presentationml.presentation';
      case 'txt':
        return 'text/plain';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      case 'gif':
        return 'image/gif';
      case 'mp3':
        return 'audio/mpeg';
      case 'mp4':
        return 'video/mp4';
      default:
        return 'application/octet-stream';
    }
  }

  @override
  String toString() {
    return 'PickedFileInfo(name: $name, size: $size, path: $path)';
  }
}
