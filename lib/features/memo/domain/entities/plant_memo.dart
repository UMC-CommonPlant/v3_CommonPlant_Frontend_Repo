class PlantMemo {
  const PlantMemo({
    required this.id,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.mine,
    this.imageKey,
    this.imageUrl,
    this.avatarUrl,
  });
  final String id;
  final String author;
  final String content;
  final DateTime createdAt;
  final bool mine;
  final String? imageKey;
  final String? imageUrl;
  final String? avatarUrl;
}
