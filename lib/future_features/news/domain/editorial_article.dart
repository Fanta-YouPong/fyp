import 'public_news_article.dart';

enum EditorialStatus { draft, review, scheduled, published, archived }

class EditorialArticle {
  const EditorialArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.bodyBlocks,
    required this.status,
    required this.authorId,
    required this.internalNotes,
    this.reviewerId,
    this.publishedAt,
    this.pushRequested = false,
  });

  final String id;
  final String title;
  final String category;
  final List<String> bodyBlocks;
  final EditorialStatus status;
  final String authorId;
  final String internalNotes;
  final String? reviewerId;
  final DateTime? publishedAt;
  final bool pushRequested;

  PublicNewsArticle? toPublicProjection() {
    if (status != EditorialStatus.published || publishedAt == null) {
      return null;
    }
    return PublicNewsArticle(
      id: id,
      title: title,
      category: category,
      bodyBlocks: List.unmodifiable(bodyBlocks),
      publishedAt: publishedAt!,
      pushRequested: pushRequested,
    );
  }
}
