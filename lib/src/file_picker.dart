import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import 'models/picked_file_info.dart';
import 'models/file_picker_type.dart';

/// A file picker that complies with Google Play's Photo and Video Permissions policy.
/// Uses Android Photo Picker for media and Storage Access Framework for documents.
class FilePickerNext {
  static const _platform =
      MethodChannel('com.swarupdev.file_picker_next/picker');
  static const _downloadChannel =
      MethodChannel('com.swarupdev.file_picker_next/download');

  /// Convert platform file map to PickedFileInfo
  static PickedFileInfo? _fromPlatformFile(dynamic file) {
    if (file == null) return null;
    return PickedFileInfo(
      path: file['path'] as String,
      name: file['name'] as String,
      size: file['size'] as int,
      bytes: file['bytes'] as List<int>?,
    );
  }

  /// Pick multiple files (images, videos, or documents)
  ///
  /// For media files, uses Android Photo Picker / iOS native picker
  /// For documents, uses Storage Access Framework
  ///
  /// [allowMultiple] - Allow selecting multiple files (default: false)
  /// [type] - Type of files to pick (default: FilePickerType.any)
  /// [allowedExtensions] - List of allowed file extensions (for custom type)
  ///
  /// Returns list of picked files or null if cancelled
  static Future<List<PickedFileInfo>?> pickFiles({
    bool allowMultiple = false,
    FilePickerType type = FilePickerType.any,
    List<String>? allowedExtensions,
  }) async {
    try {
      if (type == FilePickerType.image || type == FilePickerType.video) {
        return await _pickMediaFiles(type: type, allowMultiple: allowMultiple);
      } else if (type == FilePickerType.custom && allowedExtensions != null) {
        // Check if extensions are only media files
        bool onlyMedia = allowedExtensions.every(
          (ext) => _isMediaExtension(ext),
        );
        if (onlyMedia) {
          return await _pickMediaFiles(
            type: FilePickerType.media,
            allowMultiple: allowMultiple,
          );
        }
      }

      // For documents and other file types, use platform-specific SAF
      return await _pickDocumentsViaSAF(
        allowMultiple: allowMultiple,
        allowedExtensions: allowedExtensions,
      );
    } catch (e) {
      debugPrint('Error picking files: $e');
      return null;
    }
  }

  /// Pick media files (images/videos) using native photo pickers
  static Future<List<PickedFileInfo>?> _pickMediaFiles({
    required FilePickerType type,
    required bool allowMultiple,
  }) async {
    final ImagePicker picker = ImagePicker();
    List<PickedFileInfo> results = [];

    try {
      if (type == FilePickerType.image) {
        if (allowMultiple) {
          final List<XFile> images = await picker.pickMultiImage();
          for (var image in images) {
            final fileInfo = await _xFileToPickedFileInfo(image);
            if (fileInfo != null) results.add(fileInfo);
          }
        } else {
          final XFile? image = await picker.pickImage(
            source: ImageSource.gallery,
          );
          if (image != null) {
            final fileInfo = await _xFileToPickedFileInfo(image);
            if (fileInfo != null) results.add(fileInfo);
          }
        }
      } else if (type == FilePickerType.video) {
        final XFile? video = await picker.pickVideo(
          source: ImageSource.gallery,
        );
        if (video != null) {
          final fileInfo = await _xFileToPickedFileInfo(video);
          if (fileInfo != null) results.add(fileInfo);
        }
      } else if (type == FilePickerType.media) {
        // Pick any media (mix of images and videos)
        if (allowMultiple) {
          final List<XFile> media = await picker.pickMultiImage();
          for (var item in media) {
            final fileInfo = await _xFileToPickedFileInfo(item);
            if (fileInfo != null) results.add(fileInfo);
          }
        } else {
          final XFile? media = await picker.pickMedia();
          if (media != null) {
            final fileInfo = await _xFileToPickedFileInfo(media);
            if (fileInfo != null) results.add(fileInfo);
          }
        }
      }

      return results.isEmpty ? null : results;
    } catch (e) {
      debugPrint('Error picking media files: $e');
      return null;
    }
  }

  /// Pick documents using Storage Access Framework (Android) or Document Picker (iOS)
  static Future<List<PickedFileInfo>?> _pickDocumentsViaSAF({
    required bool allowMultiple,
    List<String>? allowedExtensions,
  }) async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        final result = await _platform.invokeMethod<List>('pickDocuments', {
          'allowMultiple': allowMultiple,
          'allowedExtensions': allowedExtensions,
        });

        if (result != null && result.isNotEmpty) {
          List<PickedFileInfo> files = [];
          for (var file in result) {
            final fileInfo = _fromPlatformFile(file);
            if (fileInfo != null) files.add(fileInfo);
          }
          return files;
        }
      }
      return null;
    } on PlatformException catch (e) {
      debugPrint('Error picking documents: ${e.message}');
      return null;
    }
  }

  /// Convert XFile to PickedFileInfo
  static Future<PickedFileInfo?> _xFileToPickedFileInfo(XFile xFile) async {
    try {
      final file = File(xFile.path);
      final size = await file.length();
      final bytes = await file.readAsBytes();

      return PickedFileInfo(
        path: xFile.path,
        name: xFile.name,
        size: size,
        bytes: bytes,
      );
    } catch (e) {
      debugPrint('Error converting XFile: $e');
      return null;
    }
  }

  /// Check if extension is a media file
  static bool _isMediaExtension(String ext) {
    const mediaExtensions = [
      'jpg',
      'jpeg',
      'png',
      'gif',
      'bmp',
      'webp', // Images
      'mp4',
      'mov',
      'avi',
      'mkv',
      'webm', // Videos
    ];
    return mediaExtensions.contains(ext.toLowerCase());
  }

  /// Show a dialog to let user choose between camera and gallery
  ///
  /// [context] - BuildContext for showing dialog
  /// [isVideo] - Whether to pick video or photo (default: false for photo)
  ///
  /// Returns picked file or null if cancelled
  static Future<PickedFileInfo?> showMediaSourceDialog(
    BuildContext context, {
    bool isVideo = false,
  }) async {
    final ImagePicker picker = ImagePicker();

    return await showModalBottomSheet<PickedFileInfo>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Wrap(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.photo_camera),
                title: Text(isVideo ? 'Record Video' : 'Take Photo'),
                onTap: () async {
                  Navigator.pop(context);
                  XFile? file;
                  if (isVideo) {
                    file = await picker.pickVideo(source: ImageSource.camera);
                  } else {
                    file = await picker.pickImage(source: ImageSource.camera);
                  }
                  if (file != null && context.mounted) {
                    final fileInfo = await _xFileToPickedFileInfo(file);
                    if (context.mounted) {
                      Navigator.pop(context, fileInfo);
                    }
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(
                  isVideo ? 'Choose from Gallery' : 'Choose from Photos',
                ),
                onTap: () async {
                  Navigator.pop(context);
                  XFile? file;
                  if (isVideo) {
                    file = await picker.pickVideo(source: ImageSource.gallery);
                  } else {
                    file = await picker.pickImage(source: ImageSource.gallery);
                  }
                  if (file != null && context.mounted) {
                    final fileInfo = await _xFileToPickedFileInfo(file);
                    if (context.mounted) {
                      Navigator.pop(context, fileInfo);
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  /// Save file to Downloads folder (Android) or Documents folder (iOS)
  ///
  /// [fileName] - Name of the file to save
  /// [bytes] - File content as bytes
  /// [mimeType] - MIME type of the file (default: application/octet-stream)
  ///
  /// Returns the saved file path or null on error
  static Future<String?> saveToDownloads({
    required String fileName,
    required List<int> bytes,
    String mimeType = 'application/octet-stream',
  }) async {
    try {
      final result = await _downloadChannel.invokeMethod<String>(
        'saveToDownloads',
        {
          'fileName': fileName,
          'bytes': Uint8List.fromList(bytes),
          'mimeType': mimeType,
        },
      );
      return result;
    } on PlatformException catch (e) {
      debugPrint('Error saving to downloads: ${e.message}');
      return null;
    }
  }
}
