import 'package:path/path.dart' as p;

/// File extension groups shared by the index summary and the UI filters so
/// both always agree on what counts as an image, video, audio, or document.
const Set<String> photoExtensions = {
  '.png',
  '.jpg',
  '.jpeg',
  '.gif',
  '.webp',
  '.bmp',
  '.heic',
  '.heif',
};

const Set<String> videoExtensions = {
  '.mp4',
  '.m4v',
  '.f4v',
  '.mov',
  '.qt',
  '.mkv',
  '.mk3d',
  '.webm',
  '.avi',
  '.divx',
  '.wmv',
  '.asf',
  '.3gp',
  '.3g2',
  '.ts',
  '.m2ts',
  '.mts',
  '.flv',
  '.mpg',
  '.mpeg',
  '.m2v',
  '.vob',
  '.ogv',
};

const Set<String> audioExtensions = {
  '.mp3',
  '.m4a',
  '.m4b',
  '.mka',
  '.wav',
  '.wave',
  '.aac',
  '.ogg',
  '.oga',
  '.flac',
  '.opus',
  '.amr',
  '.awb',
};

const Set<String> documentExtensions = {
  '.txt',
  '.md',
  '.markdown',
  '.log',
  '.csv',
  '.tsv',
  '.json',
  '.jsonc',
  '.yaml',
  '.yml',
  '.xml',
  '.svg',
  '.pdf',
  '.doc',
  '.docx',
  '.docm',
  '.dotx',
  '.dotm',
  '.xls',
  '.xlsx',
  '.xlsm',
  '.xltx',
  '.xlsb',
  '.ppt',
  '.pptx',
  '.pptm',
  '.pps',
  '.ppsx',
  '.pot',
  '.potx',
  '.odt',
  '.ods',
  '.odp',
  '.odg',
  '.ott',
  '.ots',
  '.otp',
  '.fodt',
  '.fods',
  '.fodp',
  '.fodg',
  '.rtf',
  '.epub',
};

enum FileCategory { images, videos, audio, documents, other }

/// Category selector shared by the database and UI. Kept in this pure Dart
/// library so CLI and database code never import Flutter.
enum FileFilter { all, images, videos, audio, documents, other }

String lowerExtensionOf(String name) => p.extension(name).toLowerCase();

FileCategory categoryForExtension(String extension) {
  if (photoExtensions.contains(extension)) return FileCategory.images;
  if (videoExtensions.contains(extension)) return FileCategory.videos;
  if (audioExtensions.contains(extension)) return FileCategory.audio;
  if (documentExtensions.contains(extension)) return FileCategory.documents;
  return FileCategory.other;
}

/// Indexed extension for a node row: empty for folders, lowercase extension
/// with the leading dot for files.
String indexedExtensionFor(String name, int kindIndex) =>
    kindIndex == 0 ? '' : lowerExtensionOf(name);

/// Indexed category value for a node row: `-1` for folders, or
/// [FileCategory.index] (0=images, 1=videos, 2=audio, 3=documents, 4=other)
/// for files.
int categoryIndexForNode(String ext, int kindIndex) =>
    kindIndex == 0 ? -1 : categoryForExtension(ext).index;
