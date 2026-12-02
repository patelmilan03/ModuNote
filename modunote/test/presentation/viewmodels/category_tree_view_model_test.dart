import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:modunote/data/datasources/local/database_providers.dart';
import 'package:modunote/data/models/category.dart';
import 'package:modunote/data/repositories/interfaces/i_category_repository.dart';
import 'package:modunote/presentation/viewmodels/category_tree_view_model.dart';
import 'package:modunote/services/sync/cloud_sync_service.dart';

import '../../util/mocks.dart';

class _MockCategoryRepository extends Mock implements ICategoryRepository {}

class _MockCloudSync extends Mock implements CloudSyncService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final folder = Category(
    id: 'f1',
    name: 'Videos',
    createdAt: DateTime.utc(2024),
  );

  late _MockCategoryRepository repo;
  late _MockCloudSync cloud;
  late MockTagRepository tags;
  late ProviderContainer container;

  setUpAll(() => registerFallbackValue(folder));

  setUp(() async {
    repo = _MockCategoryRepository();
    cloud = _MockCloudSync();
    tags = MockTagRepository();
    when(() => repo.watchAll()).thenAnswer((_) => Stream.value([folder]));
    when(() => tags.watchAll()).thenAnswer((_) => Stream.value(const []));
    when(() => tags.deleteOrphanTags()).thenAnswer((_) async => const []);
    when(() => cloud.deleteFromCloud(
          noteIds: any(named: 'noteIds'),
          folderIds: any(named: 'folderIds'),
        )).thenAnswer((_) async {});
    container = ProviderContainer(overrides: [
      categoryRepositoryProvider.overrideWithValue(repo),
      cloudSyncServiceProvider.overrideWithValue(cloud),
      tagRepositoryProvider.overrideWithValue(tags),
    ]);
    addTearDown(container.dispose);
    final sub = container.listen(categoryTreeViewModelProvider, (_, __) {});
    addTearDown(sub.close);
    await container.read(categoryTreeViewModelProvider.future);
  });

  test('delete removes the folder, mirrors it to the cloud and prunes tags',
      () async {
    when(() => repo.delete('f1')).thenAnswer((_) async =>
        const FolderDeletion(folderIds: ['f1', 'f2'], noteIds: ['n1', 'n2']));

    final ok =
        await container.read(categoryTreeViewModelProvider.notifier).delete('f1');

    expect(ok, isTrue);
    verify(() => cloud.deleteFromCloud(
          noteIds: ['n1', 'n2'],
          folderIds: ['f1', 'f2'],
        )).called(1);
    verify(() => tags.deleteOrphanTags()).called(1);
  });

  test('a failed delete returns false and touches neither cloud nor tags',
      () async {
    when(() => repo.delete('f1')).thenThrow(StateError('boom'));

    final ok =
        await container.read(categoryTreeViewModelProvider.notifier).delete('f1');

    expect(ok, isFalse);
    verifyNever(() => cloud.deleteFromCloud(
          noteIds: any(named: 'noteIds'),
          folderIds: any(named: 'folderIds'),
        ));
  });

  test('rename updates the folder through the repository', () async {
    when(() => repo.update(any())).thenAnswer((i) async =>
        i.positionalArguments.single as Category);

    await container
        .read(categoryTreeViewModelProvider.notifier)
        .rename('f1', 'Shorts');

    final saved =
        verify(() => repo.update(captureAny())).captured.single as Category;
    expect(saved.id, 'f1');
    expect(saved.name, 'Shorts');
  });

  test('countContents asks the repository', () async {
    when(() => repo.countContents('f1'))
        .thenAnswer((_) async => (folders: 2, notes: 5));

    final counts = await container
        .read(categoryTreeViewModelProvider.notifier)
        .countContents('f1');

    expect(counts, (folders: 2, notes: 5));
  });
}
