import '../domain/editorial_article.dart';

abstract final class FakeNews {
  static final draft = EditorialArticle(
    id: 'fixture-news-draft',
    title: 'La giornata vista dal tavolo',
    category: 'fyp',
    bodyBlocks: const ['Una bozza editoriale con soli dati fittizi.'],
    status: EditorialStatus.draft,
    authorId: 'fixture-editor',
    internalNotes: 'Da verificare prima della revisione.',
  );

  static final published = EditorialArticle(
    id: 'fixture-news-published',
    title: 'Tre scambi da ricordare',
    category: 'table-tennis',
    bodyBlocks: const [
      'Una cronaca dimostrativa.',
      'Nessun contenuto è pubblicato.',
    ],
    status: EditorialStatus.published,
    authorId: 'fixture-editor',
    reviewerId: 'fixture-reviewer',
    internalNotes: 'Nota privata esclusa dalla proiezione.',
    publishedAt: DateTime.utc(2026, 7, 29, 8, 30),
    pushRequested: true,
  );
}
