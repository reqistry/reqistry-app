import 'dart:async';

import 'package:api_scout/app/blocs/search/search_bloc.dart';
import 'package:api_scout/app/data/models/apis_search_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('refresh completing after navigation does not mutate closed search',
      () async {
    final release = Completer<SearchResponse>();
    final tracked = <String?>[];
    final bloc = SearchBloc(
      search: (_, __) => release.future,
      trackSearch: (
          {required query, required hasFilters, required resultCount}) {
        tracked.add(query);
      },
    );

    bloc.add(const SearchPerformed(query: 'weather'));
    await bloc.stream.firstWhere((state) => state.isSearching);

    // Navigation pops the search screen while the refresh is in flight.
    final close = bloc.close();
    // Let close() cancel the in-flight emitter before the response lands.
    await Future<void>.delayed(Duration.zero);
    release.complete(SearchResponse(
      count: 1,
      pagination: SearchPagination(
        page: 1,
        limit: 20,
        total: 1,
        totalPages: 1,
      ),
      data: const [],
    ));
    await close;

    expect(tracked, isEmpty);
    expect(bloc.isClosed, isTrue);
  });
}
