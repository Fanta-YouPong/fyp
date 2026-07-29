import 'package:flutter_test/flutter_test.dart';
import 'package:fyp/future_features/news/domain/editorial_article.dart';
import 'package:fyp/future_features/news/fakes/fake_news.dart';

void main() {
  test('only a published editorial article has a public projection', () {
    expect(FakeNews.draft.toPublicProjection(), isNull);

    final public = FakeNews.published.toPublicProjection();

    expect(public, isNotNull);
    expect(public!.id, FakeNews.published.id);
    expect(public.title, FakeNews.published.title);
    expect(public.bodyBlocks, isNotEmpty);
  });

  test('public projection omits private editorial fields', () {
    final editorial = FakeNews.published;
    final public = editorial.toPublicProjection()!;

    expect(editorial.status, EditorialStatus.published);
    expect(editorial.internalNotes, isNotEmpty);
    expect(public.toJson(), isNot(contains('internalNotes')));
    expect(public.toJson(), isNot(contains('reviewerId')));
    expect(public.pushRequested, isTrue);
  });
}
