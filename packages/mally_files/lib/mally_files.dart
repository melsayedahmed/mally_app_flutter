/// The iPhone side of the app's `mally/files` channel (ios/…/MallyFilesPlugin.swift). The app calls it
/// through `FileActions` (lib/core/files/file_actions.dart); on Android the app's MainActivity answers
/// the same channel. Nothing to import from here.
library;

/// The channel both platforms answer.
const mallyFilesChannel = 'mally/files';
