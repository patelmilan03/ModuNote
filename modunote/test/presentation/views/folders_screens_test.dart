import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:modunote/data/datasources/local/database_providers.dart';
import 'package:modunote/data/models/category.dart';
import 'package:modunote/data/models/note.dart';
import 'package:modunote/data/models/tag.dart';
import 'package:modunote/data/repositories/interfaces/i_category_repository.dart';
import 'package:modunote/presentation/views/folder/folder_screen.dart';
import 'package:modunote/presentation/views/note_list/note_list_screen.dart';
import 'package:modunote/services/sync/cloud_sync_service.dart';

import '../../util/mocks.dart';

class _MockCategoryRepository extends Mock implements ICategoryRepository {}

class _MockCloudSync extends Mock implements CloudSyncService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    registerFallbackValue(Category(id: 'x', name: 'x', createdAt: DateTime(2024)));
  });

  Note note(String id, {String? folder, int day = 1}) => Note(
        id: id,
        title: id,
        content: const {'ops': []},
        categoryId: folder,
        createdAt: DateTime.utc(2024),
        updatedAt: DateTime.utc(2024, 3, day),
      );

  final videos = Category(
    id: 'videos',
    name: 'Videos',
    createdAt: DateTime.utc(2024),
  );
  final scripts = Category(
    id: 'scripts',
    name: 'Scripts',
    parentId: 'videos',
    createdAt: DateTime.utc(2024),
  );

  late _MockCategoryRepository cats;
  late MockNoteRepository notes;
  late MockTagRepository tags;
  late _MockCloudSync cloud;

  setUp(() {
    cats = _MockCategoryRepository();
    notes = MockNoteRepository();
    tags = MockTagRepository();
    cloud = _MockCloudSync();
    when(() => cats.watchAll())
        .thenAnswer((_) => Stream.value([videos, scripts]));
    when(() => notes.watchAll()).thenAnswer((_) => Stream.value([
          note('loose note', day: 5),
          note('filed note', folder: 'videos', day: 9),
          note('script note', folder: 'scripts', day: 7),
        ]));
    when(() => tags.watchAll()).thenAnswer(
        (_) => Stream.value([Tag(id: 't1', name: 'ideas', createdAt: DateTime(2024))]));
    when(() => tags.deleteOrphanTags()).thenAnswer((_) async => const []);
    when(() => cloud.deleteFromCloud(
          noteIds: any(named: 'noteIds'),
          folderIds: any(named: 'folderIds'),
        )).thenAnswer((_) async {});
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(900, 2200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoryRepositoryProvider.overrideWithValue(cats),
          noteRepositoryProvider.overrideWithValue(notes),
          tagRepositoryProvider.overrideWithValue(tags),
          cloudSyncServiceProvider.overrideWithValue(cloud),
        ],
        child: MaterialApp.router(
          routerConfig: GoRouter(routes: [
            GoRoute(
              path: '/',
              builder: (_, __) => Scaffold(body: screen),
            ),
          ]),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  group('Home', () {
    testWidgets('shows top-level folders and loose notes, not filed notes',
        (tester) async {
      await pump(tester, const NoteListScreen());

      expect(find.text('Videos'), findsOneWidget); // the folder card…
      expect(find.text('loose note'), findsOneWidget);
      expect(find.text('filed note'), findsNothing); // …lives inside it
      expect(find.text('script note'), findsNothing);
      expect(find.text('Scripts'), findsNothing); // a subfolder
      // 2 notes in the whole subtree, 1 direct subfolder.
      expect(find.textContaining('2 notes · 1 folder'), findsOneWidget);
    });

    testWidgets('the tag row has the tag but no folder chips', (tester) async {
      await pump(tester, const NoteListScreen());

      expect(find.text('#ideas'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      // "Videos" appears once (the card) — a folder chip would make it two.
      expect(find.text('Videos'), findsOneWidget);
    });

    testWidgets('sorting by type splits the grid into FOLDERS and NOTES',
        (tester) async {
      await pump(tester, const NoteListScreen());
      expect(find.text('RECENT'), findsOneWidget);

      await tester.tap(find.text('Last updated'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Folders first').last);
      await tester.pumpAndSettle();

      expect(find.text('FOLDERS'), findsOneWidget);
      expect(find.text('NOTES'), findsOneWidget);
      expect(find.text('RECENT'), findsNothing);
    });

    testWidgets('New folder asks for a name and creates a top-level folder',
        (tester) async {
      when(() => cats.insert(
            name: any(named: 'name'),
            parentId: any(named: 'parentId'),
            sortOrder: any(named: 'sortOrder'),
          )).thenAnswer((_) async => videos);
      await pump(tester, const NoteListScreen());

      await tester.tap(find.text('New folder'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '  Shorts ');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      verify(() => cats.insert(
            name: 'Shorts',
            parentId: null,
            sortOrder: 0,
          )).called(1);
    });
  });

  group('Folder screen', () {
    testWidgets('shows the folder\'s own notes and subfolders only',
        (tester) async {
      await pump(tester, const FolderScreen(folderId: 'videos'));

      expect(find.text('Videos'), findsOneWidget); // title
      expect(find.text('filed note'), findsOneWidget);
      expect(find.text('Scripts'), findsOneWidget); // subfolder card
      expect(find.text('loose note'), findsNothing);
      expect(find.text('script note'), findsNothing); // one level down
    });

    testWidgets('an unknown folder shows a not-found state', (tester) async {
      await pump(tester, const FolderScreen(folderId: 'nope'));

      expect(find.text('Folder not found'), findsOneWidget);
    });

    testWidgets('Delete folder confirms with the counts, then deletes',
        (tester) async {
      when(() => cats.countContents('videos'))
          .thenAnswer((_) async => (folders: 1, notes: 2));
      when(() => cats.delete('videos')).thenAnswer((_) async =>
          const FolderDeletion(
              folderIds: ['videos', 'scripts'],
              noteIds: ['filed note', 'script note']));
      await pump(tester, const FolderScreen(folderId: 'videos'));

      await tester.tap(find.byTooltip('Folder options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete folder'));
      await tester.pumpAndSettle();

      expect(find.text('Delete "Videos"?'), findsOneWidget);
      expect(find.textContaining('2 notes in it and 1 subfolder'),
          findsOneWidget);
      verifyNever(() => cats.delete(any()));

      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();

      verify(() => cats.delete('videos')).called(1);
      verify(() => cloud.deleteFromCloud(
            noteIds: ['filed note', 'script note'],
            folderIds: ['videos', 'scripts'],
          )).called(1);
    });

    testWidgets('cancelling the confirmation deletes nothing', (tester) async {
      when(() => cats.countContents('videos'))
          .thenAnswer((_) async => (folders: 0, notes: 0));
      await pump(tester, const FolderScreen(folderId: 'videos'));

      await tester.tap(find.byTooltip('Folder options').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete folder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      verifyNever(() => cats.delete(any()));
    });
  });
}
