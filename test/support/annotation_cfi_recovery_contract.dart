import 'package:fbooks/app/providers.dart';
import 'package:fbooks/application/reader/annotation_cfi_export.dart';
import 'package:fbooks/data/persistence/annotation_anchor_proof_codec.dart';
import 'package:fbooks/data/persistence/local_database.dart';
import 'package:fbooks/data/reader/local_flow_reading_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 使用正式绑定查找与严格 CFI 导出检查恢复后的库，不依赖先前进程的阅读缓存。
Future<Map<String, Object?>> recoveredAnnotationCfis(LocalDatabase db) async {
  final container = ProviderContainer(
    overrides: [
      localDatabaseProvider.overrideWithValue(db),
      flowReadingSessionFactoryProvider.overrideWithValue(
        LocalFlowReadingSessionFactory(),
      ),
    ],
  );
  try {
    final publication = (await container
        .read(publicationRepositoryProvider)
        .findById('book'))!;
    final factory = container.read(flowReadingSessionFactoryProvider);
    final reading = await factory.open(publication);
    try {
      final annotations = await container
          .read(readingAnnotationRepositoryProvider)
          .list('book');
      final resolver = container.read(flowAnnotationResolverProvider(reading));
      return await AnnotationCfiExport(
        sessions: factory,
        mappings: container.read(epubCfiMappingFactoryProvider),
        codec: const JsonAnnotationAnchorProofCodec(),
      ).call(publication, annotations, {
        for (final a in annotations) a.id: await resolver.resolve(a),
      });
    } finally {
      await reading.close();
    }
  } finally {
    container.dispose();
  }
}
