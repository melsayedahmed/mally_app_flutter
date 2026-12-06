import 'dart:convert';
import 'dart:typed_data';

import '../../core/api/api_client.dart';
import '../server_repo.dart';

/// An asset's own records beyond its value and plan (web AssetDetailPage):
/// its documents, its timeline notes and a Time Share's year-by-year choices.
/// The asset's details themselves are saved through PUT /assets/:id.
class AssetExtrasRepository extends ServerRepo {
  const AssetExtrasRepository(super.api);

  /// A PDF or image of at most 2 MB (the server checks the content and the size).
  Future<void> addDocument(int assetId, {required String name, required String type, required Uint8List bytes}) => post('/assets/$assetId/documents', {'name': name, 'type': type, 'data': base64Encode(bytes)});

  Future<DownloadedFile> document(int assetId, int documentId) => download('/assets/$assetId/documents/$documentId');

  Future<void> deleteDocument(int assetId, int documentId) => delete('/assets/$assetId/documents/$documentId');

  Future<void> addNote(int assetId, {required String date, required String text}) => post('/assets/$assetId/updates', {'date': date, 'text': text});

  Future<void> deleteNote(int assetId, int noteId) => delete('/assets/$assetId/updates/$noteId');

  /// A Time Share year: will you use the unit (null = not decided), an amount typed instead, its due date and a note.
  Future<void> setTimeShareYear(int assetId, {required int year, required bool? willUse, String? overrideAmount, String? dueDate, String? notes}) =>
      put('/assets/$assetId/timeshare/years', {'year': year, 'willUse': willUse, 'overrideAmount': overrideAmount, 'dueDate': dueDate, 'notes': notes});

  Future<void> deleteTimeShareYear(int assetId, int year) => delete('/assets/$assetId/timeshare/years/$year');
}
