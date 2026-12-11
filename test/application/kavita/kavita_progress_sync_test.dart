import 'package:fbooks/application/kavita/kavita_client.dart';
import 'package:fbooks/application/kavita/kavita_progress_sync.dart';
import 'package:fbooks/application/mansou/mansou_client.dart';
import 'package:fbooks/data/persistence/drift_publication_repository.dart';
import 'package:fbooks/domain/reading/reading_locator.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/kavita_sync_fixture.dart';

void main() {
  late SyncFixture f;
  setUp(() async {
    f = SyncFixture();
    await f.open();
  });
  tearDown(() => f.close());
  test('首次预览与离线恢复均不自动写入，缺少本机位置不允许上传', () async {
    expect((await f.preview()).status, KavitaSyncStatus.firstSync);
    f.network.offline = true;
    await expectLater(f.preview(), throwsStateError);
    f.network.offline = false;
    await expectLater(
      f.confirm(await f.preview(), KavitaSyncDirection.upload),
      throwsA(isA<KavitaSyncUnsupported>()),
    );
    expect(f.network.writes, 0);
    expect((await f.store.load(f.publication.id)).progress, isNull);
  });
  test('无原件基线的在线旧位置禁止上传，明确采用服务器后才能建立基线', () async {
    await f.local(1);
    f.proof.localOriginal = false;
    final preview = await f.preview();
    expect(preview.canUpload, isFalse);
    await expectLater(
      f.confirm(preview, KavitaSyncDirection.upload),
      throwsA(isA<KavitaSyncUnsupported>()),
    );
    expect(f.network.writes, 0);
    await f.confirm(await f.preview(), KavitaSyncDirection.adopt);
    expect((await f.preview()).canUpload, isTrue);
  });
  test('确认上传保存两端快照和基线且保留本地完整 locator', () async {
    await f.local(1, fingerprint: true);
    final before = await f.store.load(f.publication.id);
    await f.confirm(await f.preview(), KavitaSyncDirection.upload);
    final after = await f.store.load(f.publication.id);
    expect(f.network.writes, 1);
    expect(f.network.remote.page, 1);
    expect(after.progress!.updatedAt, before.progress!.updatedAt);
    expect(
      (after.progress!.locator as ComicPageLocator).pageFingerprint,
      'page-1',
    );
    expect(after.record!.beforeRemote!.page, 0);
    expect(after.record!.beforeLocal!.locator, isA<ComicPageLocator>());
    expect((await f.preview()).status, KavitaSyncStatus.same);
  });
  test('采用远端原子更新位置和基线，保留确认前的本机快照', () async {
    await f.local(0);
    f.network.remote = const KavitaRemoteProgress(2, 'remote');
    await f.confirm(await f.preview(), KavitaSyncDirection.adopt);
    final after = await f.store.load(f.publication.id);
    expect((after.progress!.locator as ComicPageLocator).pageIndex, 2);
    expect(
      (after.progress!.locator as ComicPageLocator).pageFingerprint,
      'page-2',
    );
    expect(
      (after.record!.beforeLocal!.locator as ComicPageLocator).pageIndex,
      0,
    );
    expect(f.network.writes, 0);
    expect((await f.preview()).status, KavitaSyncStatus.same);
  });
  test('基线区分本机改动、服务器改动和双方冲突，不按时间覆盖', () async {
    await f.baseline();
    await f.local(0);
    expect((await f.preview()).status, KavitaSyncStatus.localChanged);
    f.network.remote = const KavitaRemoteProgress(2, 'remote');
    expect((await f.preview()).status, KavitaSyncStatus.conflict);
    await f.local(1);
    expect((await f.preview()).status, KavitaSyncStatus.remoteChanged);
    expect(f.network.writes, 0);
  });
  test('预览后服务器位置或时间变化拒绝旧确认', () async {
    await f.local(1);
    final p = await f.preview();
    f.network.remote = const KavitaRemoteProgress(0, 'new timestamp');
    await expectLater(
      f.confirm(p, KavitaSyncDirection.upload),
      throwsA(isA<KavitaSyncChanged>()),
    );
    expect(f.network.writes, 0);
  });
  test('预览后本机继续阅读拒绝旧确认', () async {
    await f.local(1);
    final p = await f.preview();
    await f.local(2);
    await expectLater(
      f.confirm(p, KavitaSyncDirection.adopt),
      throwsA(isA<KavitaSyncChanged>()),
    );
    expect((await f.store.load(f.publication.id)).record, isNull);
  });
  test('原件变化不把旧基线当首次同步而覆盖', () async {
    await f.baseline();
    f.proof.identity = 'different-original';
    await expectLater(f.preview(), throwsA(isA<KavitaOriginalChanged>()));
    expect(f.network.writes, 0);
  });
  test('服务器已写但回执丢失保持待核实，重预览不重放', () async {
    await f.local(1);
    f.network.loseReceipt = true;
    await expectLater(
      f.confirm(await f.preview(), KavitaSyncDirection.upload),
      throwsStateError,
    );
    expect(f.network.remote.page, 1);
    expect(
      (await f.store.load(f.publication.id)).record!.operation,
      'upload-unconfirmed',
    );
    expect((await f.preview()).status, KavitaSyncStatus.pending);
    expect(f.network.writes, 1);
    f.network.loseReceipt = false;
    await f.confirm(await f.preview(), KavitaSyncDirection.adopt);
    expect((await f.store.load(f.publication.id)).record!.operation, isNull);
    expect(f.network.writes, 1);
  });
  test('上传后本机再变化不得发布过期基线或覆盖新位置', () async {
    await f.local(1);
    f.network.afterWrite = () => f.local(2);
    await expectLater(
      f.confirm(await f.preview(), KavitaSyncDirection.upload),
      throwsA(isA<KavitaSyncChanged>()),
    );
    final state = await f.store.load(f.publication.id);
    expect((state.progress!.locator as ComicPageLocator).pageIndex, 2);
    expect(state.record!.operation, isNotNull);
  });
  test('删除书籍后不可复活进度或同步记录', () async {
    await f.local(1);
    final p = await f.preview();
    await DriftPublicationRepository(f.db).delete(f.publication.id);
    await expectLater(
      f.confirm(p, KavitaSyncDirection.upload),
      throwsA(isA<KavitaSyncChanged>()),
    );
    expect(await f.db.select(f.db.storedKavitaSyncs).get(), isEmpty);
    expect(f.network.writes, 0);
  });
  test('活动阅读会话阻止同步，取消不写任一端', () async {
    await f.local(1);
    final p = await f.preview();
    f.activeReader = true;
    await expectLater(
      f.confirm(p, KavitaSyncDirection.adopt),
      throwsA(isA<KavitaSyncChanged>()),
    );
    f.activeReader = false;
    final cancel = MansouImportCancellation()..isCancelled = true;
    await expectLater(
      f.sync.confirm(p, KavitaSyncDirection.upload, cancel),
      throwsA(isA<MansouImportCancelled>()),
    );
    expect((await f.store.load(f.publication.id)).record, isNull);
    expect(f.network.writes, 0);
  });
  test('漫画末页位置不会伪造已完成标记，远端完成可以采用', () async {
    await f.local(2);
    await f.confirm(await f.preview(), KavitaSyncDirection.upload);
    expect(f.network.remote.page, 2);
    f.network.remote = const KavitaRemoteProgress(3, 'completed');
    await f.confirm(await f.preview(), KavitaSyncDirection.adopt);
    expect((await f.preview()).status, KavitaSyncStatus.same);
    expect((await f.store.load(f.publication.id)).record!.remote!.page, 3);
  });
  test('PDF 使用 1 起始页码，服务器未读映射首页且不制造变化', () async {
    await f.close();
    f = SyncFixture();
    await f.open(pdf: true);
    await f.local(2);
    await f.confirm(await f.preview(), KavitaSyncDirection.upload);
    expect(f.network.remote.page, 2);
    f.network.remote = const KavitaRemoteProgress(0, 'unread');
    await f.confirm(await f.preview(), KavitaSyncDirection.adopt);
    final state = await f.store.load(f.publication.id);
    expect((state.progress!.locator as PdfPageLocator).pageNumber, 1);
    expect(state.record!.localPage, 1);
    expect((await f.preview()).status, KavitaSyncStatus.same);
  });
  test('越界或 EPUB 式服务器位置不允许同步', () async {
    f.network.remote = const KavitaRemoteProgress(4, 'out');
    await expectLater(f.preview(), throwsA(isA<KavitaSyncUnsupported>()));
    f.network.remote = const KavitaRemoteProgress(
      1,
      'text',
      scrollId: 'part-marker',
    );
    await expectLater(f.preview(), throwsA(isA<KavitaSyncUnsupported>()));
  });
}
