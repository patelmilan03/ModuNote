import 'package:equatable/equatable.dart';

/// Domain model for a folder (stored in the `categories` table / Firestore
/// `categories` collection — the storage name is kept so existing data and
/// backups stay valid; the product calls them folders).
///
/// Adjacency-list hierarchy: [parentId] null = top level.
/// Max nesting depth: AppConstants.maxCategoryDepth (5).
class Category extends Equatable {
  const Category({
    required this.id,
    required this.name,
    this.parentId,
    this.sortOrder = 0,
    required this.createdAt,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? createdAt;

  final String id;
  final String name;

  /// Null means this is a top-level folder.
  final String? parentId;

  /// Used to order siblings. Lower = higher in list.
  final int sortOrder;

  final DateTime createdAt;

  /// Last rename / move of the folder itself (not its contents).
  final DateTime updatedAt;

  bool get isRoot => parentId == null;

  Category copyWith({
    String? id,
    String? name,
    String? parentId,
    int? sortOrder,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      Category(
        id: id ?? this.id,
        name: name ?? this.name,
        parentId: parentId ?? this.parentId,
        sortOrder: sortOrder ?? this.sortOrder,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );

  @override
  List<Object?> get props =>
      [id, name, parentId, sortOrder, createdAt, updatedAt];
}
