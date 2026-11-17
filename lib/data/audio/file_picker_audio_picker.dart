import 'package:fbooks/application/audio/local_audio_importer.dart';
import 'package:file_picker/file_picker.dart';

class FilePickerAudioPicker implements LocalAudioPicker {
  @override
  Future<List<AudioImportCandidate>> pick() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: LocalAudioImporter.extensions,
      allowMultiple: true,
    );
    return [
      for (final file in result?.files ?? <PlatformFile>[])
        if (file.path != null)
          AudioImportCandidate(Uri.file(file.path!), file.name),
    ];
  }
}
