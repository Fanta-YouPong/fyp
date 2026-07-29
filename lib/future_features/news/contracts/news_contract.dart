abstract final class NewsContract {
  static const schemaVersion = 1;
  static const privateCollection = 'editorialArticles/{articleId}';
  static const publicCollection = 'newsArticles/{articleId}';
  static const supportedBlockTypes = <String>[
    'paragraph',
    'heading',
    'quote',
    'image',
  ];
}
