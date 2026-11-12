class OpdsCatalog {
  const OpdsCatalog({
    required this.title,
    required this.publications,
    required this.navigation,
    this.search,
    this.next,
  });

  final String title;
  final List<OpdsPublication> publications;
  final List<OpdsNavigationLink> navigation;
  final OpdsSearchLink? search;
  final Uri? next;
}

class OpdsSearchLink {
  const OpdsSearchLink({required this.href, this.description = false});
  final String href;
  final bool description;
}

class OpdsPublication {
  const OpdsPublication({
    required this.title,
    required this.authors,
    required this.acquisitions,
    this.description,
    this.coverUri,
    this.publishedAt,
    this.tags = const [],
  });

  final String title;
  final List<String> authors;
  final List<OpdsAcquisition> acquisitions;
  final String? description;
  final Uri? coverUri;
  final DateTime? publishedAt;
  final List<String> tags;
}

class OpdsAcquisition {
  const OpdsAcquisition({required this.href, this.mediaType});

  final Uri href;
  final String? mediaType;
}

class OpdsNavigationLink {
  const OpdsNavigationLink({required this.title, required this.href});

  final String title;
  final Uri href;
}
