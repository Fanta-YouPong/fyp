class PublicNewsArticle {
  const PublicNewsArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.bodyBlocks,
    required this.publishedAt,
    required this.pushRequested,
  });

  final String id;
  final String title;
  final String category;
  final List<String> bodyBlocks;
  final DateTime publishedAt;
  final bool pushRequested;

  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'category': category,
    'bodyBlocks': bodyBlocks,
    'publishedAt': publishedAt.toUtc().toIso8601String(),
    'pushRequested': pushRequested,
  };
}
