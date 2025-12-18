/// A Flutter plugin for picking files that complies with Google Play's
/// Photo and Video Permissions policy.
///
/// This plugin uses:
/// - Android Photo Picker and Storage Access Framework (no READ_MEDIA permissions)
/// - iOS Document Picker and native photo picker
/// - image_picker package for photo/video selection
library;

export 'src/file_picker.dart';
export 'src/models/picked_file_info.dart';
export 'src/models/file_picker_type.dart';
