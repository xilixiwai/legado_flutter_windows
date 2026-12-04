// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $BooksTable extends Books with TableInfo<$BooksTable, Book> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _tocUrlMeta = const VerificationMeta('tocUrl');
  @override
  late final GeneratedColumn<String> tocUrl = GeneratedColumn<String>(
    'toc_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('loc_book'),
  );
  static const VerificationMeta _originNameMeta = const VerificationMeta(
    'originName',
  );
  @override
  late final GeneratedColumn<String> originName = GeneratedColumn<String>(
    'origin_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customTagMeta = const VerificationMeta(
    'customTag',
  );
  @override
  late final GeneratedColumn<String> customTag = GeneratedColumn<String>(
    'custom_tag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customCoverUrlMeta = const VerificationMeta(
    'customCoverUrl',
  );
  @override
  late final GeneratedColumn<String> customCoverUrl = GeneratedColumn<String>(
    'custom_cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _introMeta = const VerificationMeta('intro');
  @override
  late final GeneratedColumn<String> intro = GeneratedColumn<String>(
    'intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customIntroMeta = const VerificationMeta(
    'customIntro',
  );
  @override
  late final GeneratedColumn<String> customIntro = GeneratedColumn<String>(
    'custom_intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _charsetMeta = const VerificationMeta(
    'charset',
  );
  @override
  late final GeneratedColumn<String> charset = GeneratedColumn<String>(
    'charset',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<int> group = GeneratedColumn<int>(
    'group',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latestChapterTitleMeta =
      const VerificationMeta('latestChapterTitle');
  @override
  late final GeneratedColumn<String> latestChapterTitle =
      GeneratedColumn<String>(
        'latest_chapter_title',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _latestChapterTimeMeta = const VerificationMeta(
    'latestChapterTime',
  );
  @override
  late final GeneratedColumn<int> latestChapterTime = GeneratedColumn<int>(
    'latest_chapter_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastCheckTimeMeta = const VerificationMeta(
    'lastCheckTime',
  );
  @override
  late final GeneratedColumn<int> lastCheckTime = GeneratedColumn<int>(
    'last_check_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastCheckCountMeta = const VerificationMeta(
    'lastCheckCount',
  );
  @override
  late final GeneratedColumn<int> lastCheckCount = GeneratedColumn<int>(
    'last_check_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalChapterNumMeta = const VerificationMeta(
    'totalChapterNum',
  );
  @override
  late final GeneratedColumn<int> totalChapterNum = GeneratedColumn<int>(
    'total_chapter_num',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterTitleMeta = const VerificationMeta(
    'durChapterTitle',
  );
  @override
  late final GeneratedColumn<String> durChapterTitle = GeneratedColumn<String>(
    'dur_chapter_title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durChapterIndexMeta = const VerificationMeta(
    'durChapterIndex',
  );
  @override
  late final GeneratedColumn<int> durChapterIndex = GeneratedColumn<int>(
    'dur_chapter_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterPosMeta = const VerificationMeta(
    'durChapterPos',
  );
  @override
  late final GeneratedColumn<int> durChapterPos = GeneratedColumn<int>(
    'dur_chapter_pos',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durChapterTimeMeta = const VerificationMeta(
    'durChapterTime',
  );
  @override
  late final GeneratedColumn<int> durChapterTime = GeneratedColumn<int>(
    'dur_chapter_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _canUpdateMeta = const VerificationMeta(
    'canUpdate',
  );
  @override
  late final GeneratedColumn<bool> canUpdate = GeneratedColumn<bool>(
    'can_update',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("can_update" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _originOrderMeta = const VerificationMeta(
    'originOrder',
  );
  @override
  late final GeneratedColumn<int> originOrder = GeneratedColumn<int>(
    'origin_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _readConfigMeta = const VerificationMeta(
    'readConfig',
  );
  @override
  late final GeneratedColumn<String> readConfig = GeneratedColumn<String>(
    'read_config',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncTimeMeta = const VerificationMeta(
    'syncTime',
  );
  @override
  late final GeneratedColumn<int> syncTime = GeneratedColumn<int>(
    'sync_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookUrl,
    tocUrl,
    origin,
    originName,
    name,
    author,
    kind,
    customTag,
    coverUrl,
    customCoverUrl,
    intro,
    customIntro,
    charset,
    type,
    group,
    latestChapterTitle,
    latestChapterTime,
    lastCheckTime,
    lastCheckCount,
    totalChapterNum,
    durChapterTitle,
    durChapterIndex,
    durChapterPos,
    durChapterTime,
    wordCount,
    canUpdate,
    order,
    originOrder,
    variable,
    readConfig,
    syncTime,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'books';
  @override
  VerificationContext validateIntegrity(
    Insertable<Book> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    }
    if (data.containsKey('toc_url')) {
      context.handle(
        _tocUrlMeta,
        tocUrl.isAcceptableOrUnknown(data['toc_url']!, _tocUrlMeta),
      );
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    }
    if (data.containsKey('origin_name')) {
      context.handle(
        _originNameMeta,
        originName.isAcceptableOrUnknown(data['origin_name']!, _originNameMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('custom_tag')) {
      context.handle(
        _customTagMeta,
        customTag.isAcceptableOrUnknown(data['custom_tag']!, _customTagMeta),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('custom_cover_url')) {
      context.handle(
        _customCoverUrlMeta,
        customCoverUrl.isAcceptableOrUnknown(
          data['custom_cover_url']!,
          _customCoverUrlMeta,
        ),
      );
    }
    if (data.containsKey('intro')) {
      context.handle(
        _introMeta,
        intro.isAcceptableOrUnknown(data['intro']!, _introMeta),
      );
    }
    if (data.containsKey('custom_intro')) {
      context.handle(
        _customIntroMeta,
        customIntro.isAcceptableOrUnknown(
          data['custom_intro']!,
          _customIntroMeta,
        ),
      );
    }
    if (data.containsKey('charset')) {
      context.handle(
        _charsetMeta,
        charset.isAcceptableOrUnknown(data['charset']!, _charsetMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('latest_chapter_title')) {
      context.handle(
        _latestChapterTitleMeta,
        latestChapterTitle.isAcceptableOrUnknown(
          data['latest_chapter_title']!,
          _latestChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('latest_chapter_time')) {
      context.handle(
        _latestChapterTimeMeta,
        latestChapterTime.isAcceptableOrUnknown(
          data['latest_chapter_time']!,
          _latestChapterTimeMeta,
        ),
      );
    }
    if (data.containsKey('last_check_time')) {
      context.handle(
        _lastCheckTimeMeta,
        lastCheckTime.isAcceptableOrUnknown(
          data['last_check_time']!,
          _lastCheckTimeMeta,
        ),
      );
    }
    if (data.containsKey('last_check_count')) {
      context.handle(
        _lastCheckCountMeta,
        lastCheckCount.isAcceptableOrUnknown(
          data['last_check_count']!,
          _lastCheckCountMeta,
        ),
      );
    }
    if (data.containsKey('total_chapter_num')) {
      context.handle(
        _totalChapterNumMeta,
        totalChapterNum.isAcceptableOrUnknown(
          data['total_chapter_num']!,
          _totalChapterNumMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_title')) {
      context.handle(
        _durChapterTitleMeta,
        durChapterTitle.isAcceptableOrUnknown(
          data['dur_chapter_title']!,
          _durChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_index')) {
      context.handle(
        _durChapterIndexMeta,
        durChapterIndex.isAcceptableOrUnknown(
          data['dur_chapter_index']!,
          _durChapterIndexMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_pos')) {
      context.handle(
        _durChapterPosMeta,
        durChapterPos.isAcceptableOrUnknown(
          data['dur_chapter_pos']!,
          _durChapterPosMeta,
        ),
      );
    }
    if (data.containsKey('dur_chapter_time')) {
      context.handle(
        _durChapterTimeMeta,
        durChapterTime.isAcceptableOrUnknown(
          data['dur_chapter_time']!,
          _durChapterTimeMeta,
        ),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('can_update')) {
      context.handle(
        _canUpdateMeta,
        canUpdate.isAcceptableOrUnknown(data['can_update']!, _canUpdateMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    }
    if (data.containsKey('origin_order')) {
      context.handle(
        _originOrderMeta,
        originOrder.isAcceptableOrUnknown(
          data['origin_order']!,
          _originOrderMeta,
        ),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('read_config')) {
      context.handle(
        _readConfigMeta,
        readConfig.isAcceptableOrUnknown(data['read_config']!, _readConfigMeta),
      );
    }
    if (data.containsKey('sync_time')) {
      context.handle(
        _syncTimeMeta,
        syncTime.isAcceptableOrUnknown(data['sync_time']!, _syncTimeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl};
  @override
  Book map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Book(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      tocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}toc_url'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      originName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_name'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      customTag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_tag'],
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      customCoverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_cover_url'],
      ),
      intro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}intro'],
      ),
      customIntro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}custom_intro'],
      ),
      charset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}charset'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group'],
      )!,
      latestChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_chapter_title'],
      ),
      latestChapterTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}latest_chapter_time'],
      )!,
      lastCheckTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_check_time'],
      )!,
      lastCheckCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_check_count'],
      )!,
      totalChapterNum: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_chapter_num'],
      )!,
      durChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dur_chapter_title'],
      ),
      durChapterIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_index'],
      )!,
      durChapterPos: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_pos'],
      )!,
      durChapterTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dur_chapter_time'],
      )!,
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      canUpdate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}can_update'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      originOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_order'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      readConfig: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}read_config'],
      ),
      syncTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_time'],
      )!,
    );
  }

  @override
  $BooksTable createAlias(String alias) {
    return $BooksTable(attachedDatabase, alias);
  }
}

class Book extends DataClass implements Insertable<Book> {
  final String bookUrl;
  final String tocUrl;
  final String origin;
  final String originName;
  final String name;
  final String author;
  final String? kind;
  final String? customTag;
  final String? coverUrl;
  final String? customCoverUrl;
  final String? intro;
  final String? customIntro;
  final String? charset;
  final int type;
  final int group;
  final String? latestChapterTitle;
  final int latestChapterTime;
  final int lastCheckTime;
  final int lastCheckCount;
  final int totalChapterNum;
  final String? durChapterTitle;
  final int durChapterIndex;
  final int durChapterPos;
  final int durChapterTime;
  final String? wordCount;
  final bool canUpdate;
  final int order;
  final int originOrder;
  final String? variable;
  final String? readConfig;
  final int syncTime;
  const Book({
    required this.bookUrl,
    required this.tocUrl,
    required this.origin,
    required this.originName,
    required this.name,
    required this.author,
    this.kind,
    this.customTag,
    this.coverUrl,
    this.customCoverUrl,
    this.intro,
    this.customIntro,
    this.charset,
    required this.type,
    required this.group,
    this.latestChapterTitle,
    required this.latestChapterTime,
    required this.lastCheckTime,
    required this.lastCheckCount,
    required this.totalChapterNum,
    this.durChapterTitle,
    required this.durChapterIndex,
    required this.durChapterPos,
    required this.durChapterTime,
    this.wordCount,
    required this.canUpdate,
    required this.order,
    required this.originOrder,
    this.variable,
    this.readConfig,
    required this.syncTime,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['toc_url'] = Variable<String>(tocUrl);
    map['origin'] = Variable<String>(origin);
    map['origin_name'] = Variable<String>(originName);
    map['name'] = Variable<String>(name);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    if (!nullToAbsent || customTag != null) {
      map['custom_tag'] = Variable<String>(customTag);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || customCoverUrl != null) {
      map['custom_cover_url'] = Variable<String>(customCoverUrl);
    }
    if (!nullToAbsent || intro != null) {
      map['intro'] = Variable<String>(intro);
    }
    if (!nullToAbsent || customIntro != null) {
      map['custom_intro'] = Variable<String>(customIntro);
    }
    if (!nullToAbsent || charset != null) {
      map['charset'] = Variable<String>(charset);
    }
    map['type'] = Variable<int>(type);
    map['group'] = Variable<int>(group);
    if (!nullToAbsent || latestChapterTitle != null) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle);
    }
    map['latest_chapter_time'] = Variable<int>(latestChapterTime);
    map['last_check_time'] = Variable<int>(lastCheckTime);
    map['last_check_count'] = Variable<int>(lastCheckCount);
    map['total_chapter_num'] = Variable<int>(totalChapterNum);
    if (!nullToAbsent || durChapterTitle != null) {
      map['dur_chapter_title'] = Variable<String>(durChapterTitle);
    }
    map['dur_chapter_index'] = Variable<int>(durChapterIndex);
    map['dur_chapter_pos'] = Variable<int>(durChapterPos);
    map['dur_chapter_time'] = Variable<int>(durChapterTime);
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    map['can_update'] = Variable<bool>(canUpdate);
    map['order'] = Variable<int>(order);
    map['origin_order'] = Variable<int>(originOrder);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || readConfig != null) {
      map['read_config'] = Variable<String>(readConfig);
    }
    map['sync_time'] = Variable<int>(syncTime);
    return map;
  }

  BooksCompanion toCompanion(bool nullToAbsent) {
    return BooksCompanion(
      bookUrl: Value(bookUrl),
      tocUrl: Value(tocUrl),
      origin: Value(origin),
      originName: Value(originName),
      name: Value(name),
      author: Value(author),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      customTag: customTag == null && nullToAbsent
          ? const Value.absent()
          : Value(customTag),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      customCoverUrl: customCoverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(customCoverUrl),
      intro: intro == null && nullToAbsent
          ? const Value.absent()
          : Value(intro),
      customIntro: customIntro == null && nullToAbsent
          ? const Value.absent()
          : Value(customIntro),
      charset: charset == null && nullToAbsent
          ? const Value.absent()
          : Value(charset),
      type: Value(type),
      group: Value(group),
      latestChapterTitle: latestChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(latestChapterTitle),
      latestChapterTime: Value(latestChapterTime),
      lastCheckTime: Value(lastCheckTime),
      lastCheckCount: Value(lastCheckCount),
      totalChapterNum: Value(totalChapterNum),
      durChapterTitle: durChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(durChapterTitle),
      durChapterIndex: Value(durChapterIndex),
      durChapterPos: Value(durChapterPos),
      durChapterTime: Value(durChapterTime),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      canUpdate: Value(canUpdate),
      order: Value(order),
      originOrder: Value(originOrder),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      readConfig: readConfig == null && nullToAbsent
          ? const Value.absent()
          : Value(readConfig),
      syncTime: Value(syncTime),
    );
  }

  factory Book.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Book(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      tocUrl: serializer.fromJson<String>(json['tocUrl']),
      origin: serializer.fromJson<String>(json['origin']),
      originName: serializer.fromJson<String>(json['originName']),
      name: serializer.fromJson<String>(json['name']),
      author: serializer.fromJson<String>(json['author']),
      kind: serializer.fromJson<String?>(json['kind']),
      customTag: serializer.fromJson<String?>(json['customTag']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      customCoverUrl: serializer.fromJson<String?>(json['customCoverUrl']),
      intro: serializer.fromJson<String?>(json['intro']),
      customIntro: serializer.fromJson<String?>(json['customIntro']),
      charset: serializer.fromJson<String?>(json['charset']),
      type: serializer.fromJson<int>(json['type']),
      group: serializer.fromJson<int>(json['group']),
      latestChapterTitle: serializer.fromJson<String?>(
        json['latestChapterTitle'],
      ),
      latestChapterTime: serializer.fromJson<int>(json['latestChapterTime']),
      lastCheckTime: serializer.fromJson<int>(json['lastCheckTime']),
      lastCheckCount: serializer.fromJson<int>(json['lastCheckCount']),
      totalChapterNum: serializer.fromJson<int>(json['totalChapterNum']),
      durChapterTitle: serializer.fromJson<String?>(json['durChapterTitle']),
      durChapterIndex: serializer.fromJson<int>(json['durChapterIndex']),
      durChapterPos: serializer.fromJson<int>(json['durChapterPos']),
      durChapterTime: serializer.fromJson<int>(json['durChapterTime']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      canUpdate: serializer.fromJson<bool>(json['canUpdate']),
      order: serializer.fromJson<int>(json['order']),
      originOrder: serializer.fromJson<int>(json['originOrder']),
      variable: serializer.fromJson<String?>(json['variable']),
      readConfig: serializer.fromJson<String?>(json['readConfig']),
      syncTime: serializer.fromJson<int>(json['syncTime']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'tocUrl': serializer.toJson<String>(tocUrl),
      'origin': serializer.toJson<String>(origin),
      'originName': serializer.toJson<String>(originName),
      'name': serializer.toJson<String>(name),
      'author': serializer.toJson<String>(author),
      'kind': serializer.toJson<String?>(kind),
      'customTag': serializer.toJson<String?>(customTag),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'customCoverUrl': serializer.toJson<String?>(customCoverUrl),
      'intro': serializer.toJson<String?>(intro),
      'customIntro': serializer.toJson<String?>(customIntro),
      'charset': serializer.toJson<String?>(charset),
      'type': serializer.toJson<int>(type),
      'group': serializer.toJson<int>(group),
      'latestChapterTitle': serializer.toJson<String?>(latestChapterTitle),
      'latestChapterTime': serializer.toJson<int>(latestChapterTime),
      'lastCheckTime': serializer.toJson<int>(lastCheckTime),
      'lastCheckCount': serializer.toJson<int>(lastCheckCount),
      'totalChapterNum': serializer.toJson<int>(totalChapterNum),
      'durChapterTitle': serializer.toJson<String?>(durChapterTitle),
      'durChapterIndex': serializer.toJson<int>(durChapterIndex),
      'durChapterPos': serializer.toJson<int>(durChapterPos),
      'durChapterTime': serializer.toJson<int>(durChapterTime),
      'wordCount': serializer.toJson<String?>(wordCount),
      'canUpdate': serializer.toJson<bool>(canUpdate),
      'order': serializer.toJson<int>(order),
      'originOrder': serializer.toJson<int>(originOrder),
      'variable': serializer.toJson<String?>(variable),
      'readConfig': serializer.toJson<String?>(readConfig),
      'syncTime': serializer.toJson<int>(syncTime),
    };
  }

  Book copyWith({
    String? bookUrl,
    String? tocUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    Value<String?> kind = const Value.absent(),
    Value<String?> customTag = const Value.absent(),
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> customCoverUrl = const Value.absent(),
    Value<String?> intro = const Value.absent(),
    Value<String?> customIntro = const Value.absent(),
    Value<String?> charset = const Value.absent(),
    int? type,
    int? group,
    Value<String?> latestChapterTitle = const Value.absent(),
    int? latestChapterTime,
    int? lastCheckTime,
    int? lastCheckCount,
    int? totalChapterNum,
    Value<String?> durChapterTitle = const Value.absent(),
    int? durChapterIndex,
    int? durChapterPos,
    int? durChapterTime,
    Value<String?> wordCount = const Value.absent(),
    bool? canUpdate,
    int? order,
    int? originOrder,
    Value<String?> variable = const Value.absent(),
    Value<String?> readConfig = const Value.absent(),
    int? syncTime,
  }) => Book(
    bookUrl: bookUrl ?? this.bookUrl,
    tocUrl: tocUrl ?? this.tocUrl,
    origin: origin ?? this.origin,
    originName: originName ?? this.originName,
    name: name ?? this.name,
    author: author ?? this.author,
    kind: kind.present ? kind.value : this.kind,
    customTag: customTag.present ? customTag.value : this.customTag,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    customCoverUrl: customCoverUrl.present
        ? customCoverUrl.value
        : this.customCoverUrl,
    intro: intro.present ? intro.value : this.intro,
    customIntro: customIntro.present ? customIntro.value : this.customIntro,
    charset: charset.present ? charset.value : this.charset,
    type: type ?? this.type,
    group: group ?? this.group,
    latestChapterTitle: latestChapterTitle.present
        ? latestChapterTitle.value
        : this.latestChapterTitle,
    latestChapterTime: latestChapterTime ?? this.latestChapterTime,
    lastCheckTime: lastCheckTime ?? this.lastCheckTime,
    lastCheckCount: lastCheckCount ?? this.lastCheckCount,
    totalChapterNum: totalChapterNum ?? this.totalChapterNum,
    durChapterTitle: durChapterTitle.present
        ? durChapterTitle.value
        : this.durChapterTitle,
    durChapterIndex: durChapterIndex ?? this.durChapterIndex,
    durChapterPos: durChapterPos ?? this.durChapterPos,
    durChapterTime: durChapterTime ?? this.durChapterTime,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    canUpdate: canUpdate ?? this.canUpdate,
    order: order ?? this.order,
    originOrder: originOrder ?? this.originOrder,
    variable: variable.present ? variable.value : this.variable,
    readConfig: readConfig.present ? readConfig.value : this.readConfig,
    syncTime: syncTime ?? this.syncTime,
  );
  Book copyWithCompanion(BooksCompanion data) {
    return Book(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      tocUrl: data.tocUrl.present ? data.tocUrl.value : this.tocUrl,
      origin: data.origin.present ? data.origin.value : this.origin,
      originName: data.originName.present
          ? data.originName.value
          : this.originName,
      name: data.name.present ? data.name.value : this.name,
      author: data.author.present ? data.author.value : this.author,
      kind: data.kind.present ? data.kind.value : this.kind,
      customTag: data.customTag.present ? data.customTag.value : this.customTag,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      customCoverUrl: data.customCoverUrl.present
          ? data.customCoverUrl.value
          : this.customCoverUrl,
      intro: data.intro.present ? data.intro.value : this.intro,
      customIntro: data.customIntro.present
          ? data.customIntro.value
          : this.customIntro,
      charset: data.charset.present ? data.charset.value : this.charset,
      type: data.type.present ? data.type.value : this.type,
      group: data.group.present ? data.group.value : this.group,
      latestChapterTitle: data.latestChapterTitle.present
          ? data.latestChapterTitle.value
          : this.latestChapterTitle,
      latestChapterTime: data.latestChapterTime.present
          ? data.latestChapterTime.value
          : this.latestChapterTime,
      lastCheckTime: data.lastCheckTime.present
          ? data.lastCheckTime.value
          : this.lastCheckTime,
      lastCheckCount: data.lastCheckCount.present
          ? data.lastCheckCount.value
          : this.lastCheckCount,
      totalChapterNum: data.totalChapterNum.present
          ? data.totalChapterNum.value
          : this.totalChapterNum,
      durChapterTitle: data.durChapterTitle.present
          ? data.durChapterTitle.value
          : this.durChapterTitle,
      durChapterIndex: data.durChapterIndex.present
          ? data.durChapterIndex.value
          : this.durChapterIndex,
      durChapterPos: data.durChapterPos.present
          ? data.durChapterPos.value
          : this.durChapterPos,
      durChapterTime: data.durChapterTime.present
          ? data.durChapterTime.value
          : this.durChapterTime,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      canUpdate: data.canUpdate.present ? data.canUpdate.value : this.canUpdate,
      order: data.order.present ? data.order.value : this.order,
      originOrder: data.originOrder.present
          ? data.originOrder.value
          : this.originOrder,
      variable: data.variable.present ? data.variable.value : this.variable,
      readConfig: data.readConfig.present
          ? data.readConfig.value
          : this.readConfig,
      syncTime: data.syncTime.present ? data.syncTime.value : this.syncTime,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Book(')
          ..write('bookUrl: $bookUrl, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('customTag: $customTag, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('customCoverUrl: $customCoverUrl, ')
          ..write('intro: $intro, ')
          ..write('customIntro: $customIntro, ')
          ..write('charset: $charset, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('latestChapterTime: $latestChapterTime, ')
          ..write('lastCheckTime: $lastCheckTime, ')
          ..write('lastCheckCount: $lastCheckCount, ')
          ..write('totalChapterNum: $totalChapterNum, ')
          ..write('durChapterTitle: $durChapterTitle, ')
          ..write('durChapterIndex: $durChapterIndex, ')
          ..write('durChapterPos: $durChapterPos, ')
          ..write('durChapterTime: $durChapterTime, ')
          ..write('wordCount: $wordCount, ')
          ..write('canUpdate: $canUpdate, ')
          ..write('order: $order, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable, ')
          ..write('readConfig: $readConfig, ')
          ..write('syncTime: $syncTime')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    bookUrl,
    tocUrl,
    origin,
    originName,
    name,
    author,
    kind,
    customTag,
    coverUrl,
    customCoverUrl,
    intro,
    customIntro,
    charset,
    type,
    group,
    latestChapterTitle,
    latestChapterTime,
    lastCheckTime,
    lastCheckCount,
    totalChapterNum,
    durChapterTitle,
    durChapterIndex,
    durChapterPos,
    durChapterTime,
    wordCount,
    canUpdate,
    order,
    originOrder,
    variable,
    readConfig,
    syncTime,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Book &&
          other.bookUrl == this.bookUrl &&
          other.tocUrl == this.tocUrl &&
          other.origin == this.origin &&
          other.originName == this.originName &&
          other.name == this.name &&
          other.author == this.author &&
          other.kind == this.kind &&
          other.customTag == this.customTag &&
          other.coverUrl == this.coverUrl &&
          other.customCoverUrl == this.customCoverUrl &&
          other.intro == this.intro &&
          other.customIntro == this.customIntro &&
          other.charset == this.charset &&
          other.type == this.type &&
          other.group == this.group &&
          other.latestChapterTitle == this.latestChapterTitle &&
          other.latestChapterTime == this.latestChapterTime &&
          other.lastCheckTime == this.lastCheckTime &&
          other.lastCheckCount == this.lastCheckCount &&
          other.totalChapterNum == this.totalChapterNum &&
          other.durChapterTitle == this.durChapterTitle &&
          other.durChapterIndex == this.durChapterIndex &&
          other.durChapterPos == this.durChapterPos &&
          other.durChapterTime == this.durChapterTime &&
          other.wordCount == this.wordCount &&
          other.canUpdate == this.canUpdate &&
          other.order == this.order &&
          other.originOrder == this.originOrder &&
          other.variable == this.variable &&
          other.readConfig == this.readConfig &&
          other.syncTime == this.syncTime);
}

class BooksCompanion extends UpdateCompanion<Book> {
  final Value<String> bookUrl;
  final Value<String> tocUrl;
  final Value<String> origin;
  final Value<String> originName;
  final Value<String> name;
  final Value<String> author;
  final Value<String?> kind;
  final Value<String?> customTag;
  final Value<String?> coverUrl;
  final Value<String?> customCoverUrl;
  final Value<String?> intro;
  final Value<String?> customIntro;
  final Value<String?> charset;
  final Value<int> type;
  final Value<int> group;
  final Value<String?> latestChapterTitle;
  final Value<int> latestChapterTime;
  final Value<int> lastCheckTime;
  final Value<int> lastCheckCount;
  final Value<int> totalChapterNum;
  final Value<String?> durChapterTitle;
  final Value<int> durChapterIndex;
  final Value<int> durChapterPos;
  final Value<int> durChapterTime;
  final Value<String?> wordCount;
  final Value<bool> canUpdate;
  final Value<int> order;
  final Value<int> originOrder;
  final Value<String?> variable;
  final Value<String?> readConfig;
  final Value<int> syncTime;
  final Value<int> rowid;
  const BooksCompanion({
    this.bookUrl = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.customTag = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.customCoverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.customIntro = const Value.absent(),
    this.charset = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.latestChapterTime = const Value.absent(),
    this.lastCheckTime = const Value.absent(),
    this.lastCheckCount = const Value.absent(),
    this.totalChapterNum = const Value.absent(),
    this.durChapterTitle = const Value.absent(),
    this.durChapterIndex = const Value.absent(),
    this.durChapterPos = const Value.absent(),
    this.durChapterTime = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.canUpdate = const Value.absent(),
    this.order = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.readConfig = const Value.absent(),
    this.syncTime = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BooksCompanion.insert({
    this.bookUrl = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.customTag = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.customCoverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.customIntro = const Value.absent(),
    this.charset = const Value.absent(),
    this.type = const Value.absent(),
    this.group = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.latestChapterTime = const Value.absent(),
    this.lastCheckTime = const Value.absent(),
    this.lastCheckCount = const Value.absent(),
    this.totalChapterNum = const Value.absent(),
    this.durChapterTitle = const Value.absent(),
    this.durChapterIndex = const Value.absent(),
    this.durChapterPos = const Value.absent(),
    this.durChapterTime = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.canUpdate = const Value.absent(),
    this.order = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.readConfig = const Value.absent(),
    this.syncTime = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  static Insertable<Book> custom({
    Expression<String>? bookUrl,
    Expression<String>? tocUrl,
    Expression<String>? origin,
    Expression<String>? originName,
    Expression<String>? name,
    Expression<String>? author,
    Expression<String>? kind,
    Expression<String>? customTag,
    Expression<String>? coverUrl,
    Expression<String>? customCoverUrl,
    Expression<String>? intro,
    Expression<String>? customIntro,
    Expression<String>? charset,
    Expression<int>? type,
    Expression<int>? group,
    Expression<String>? latestChapterTitle,
    Expression<int>? latestChapterTime,
    Expression<int>? lastCheckTime,
    Expression<int>? lastCheckCount,
    Expression<int>? totalChapterNum,
    Expression<String>? durChapterTitle,
    Expression<int>? durChapterIndex,
    Expression<int>? durChapterPos,
    Expression<int>? durChapterTime,
    Expression<String>? wordCount,
    Expression<bool>? canUpdate,
    Expression<int>? order,
    Expression<int>? originOrder,
    Expression<String>? variable,
    Expression<String>? readConfig,
    Expression<int>? syncTime,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (tocUrl != null) 'toc_url': tocUrl,
      if (origin != null) 'origin': origin,
      if (originName != null) 'origin_name': originName,
      if (name != null) 'name': name,
      if (author != null) 'author': author,
      if (kind != null) 'kind': kind,
      if (customTag != null) 'custom_tag': customTag,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (customCoverUrl != null) 'custom_cover_url': customCoverUrl,
      if (intro != null) 'intro': intro,
      if (customIntro != null) 'custom_intro': customIntro,
      if (charset != null) 'charset': charset,
      if (type != null) 'type': type,
      if (group != null) 'group': group,
      if (latestChapterTitle != null)
        'latest_chapter_title': latestChapterTitle,
      if (latestChapterTime != null) 'latest_chapter_time': latestChapterTime,
      if (lastCheckTime != null) 'last_check_time': lastCheckTime,
      if (lastCheckCount != null) 'last_check_count': lastCheckCount,
      if (totalChapterNum != null) 'total_chapter_num': totalChapterNum,
      if (durChapterTitle != null) 'dur_chapter_title': durChapterTitle,
      if (durChapterIndex != null) 'dur_chapter_index': durChapterIndex,
      if (durChapterPos != null) 'dur_chapter_pos': durChapterPos,
      if (durChapterTime != null) 'dur_chapter_time': durChapterTime,
      if (wordCount != null) 'word_count': wordCount,
      if (canUpdate != null) 'can_update': canUpdate,
      if (order != null) 'order': order,
      if (originOrder != null) 'origin_order': originOrder,
      if (variable != null) 'variable': variable,
      if (readConfig != null) 'read_config': readConfig,
      if (syncTime != null) 'sync_time': syncTime,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BooksCompanion copyWith({
    Value<String>? bookUrl,
    Value<String>? tocUrl,
    Value<String>? origin,
    Value<String>? originName,
    Value<String>? name,
    Value<String>? author,
    Value<String?>? kind,
    Value<String?>? customTag,
    Value<String?>? coverUrl,
    Value<String?>? customCoverUrl,
    Value<String?>? intro,
    Value<String?>? customIntro,
    Value<String?>? charset,
    Value<int>? type,
    Value<int>? group,
    Value<String?>? latestChapterTitle,
    Value<int>? latestChapterTime,
    Value<int>? lastCheckTime,
    Value<int>? lastCheckCount,
    Value<int>? totalChapterNum,
    Value<String?>? durChapterTitle,
    Value<int>? durChapterIndex,
    Value<int>? durChapterPos,
    Value<int>? durChapterTime,
    Value<String?>? wordCount,
    Value<bool>? canUpdate,
    Value<int>? order,
    Value<int>? originOrder,
    Value<String?>? variable,
    Value<String?>? readConfig,
    Value<int>? syncTime,
    Value<int>? rowid,
  }) {
    return BooksCompanion(
      bookUrl: bookUrl ?? this.bookUrl,
      tocUrl: tocUrl ?? this.tocUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      customTag: customTag ?? this.customTag,
      coverUrl: coverUrl ?? this.coverUrl,
      customCoverUrl: customCoverUrl ?? this.customCoverUrl,
      intro: intro ?? this.intro,
      customIntro: customIntro ?? this.customIntro,
      charset: charset ?? this.charset,
      type: type ?? this.type,
      group: group ?? this.group,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      latestChapterTime: latestChapterTime ?? this.latestChapterTime,
      lastCheckTime: lastCheckTime ?? this.lastCheckTime,
      lastCheckCount: lastCheckCount ?? this.lastCheckCount,
      totalChapterNum: totalChapterNum ?? this.totalChapterNum,
      durChapterTitle: durChapterTitle ?? this.durChapterTitle,
      durChapterIndex: durChapterIndex ?? this.durChapterIndex,
      durChapterPos: durChapterPos ?? this.durChapterPos,
      durChapterTime: durChapterTime ?? this.durChapterTime,
      wordCount: wordCount ?? this.wordCount,
      canUpdate: canUpdate ?? this.canUpdate,
      order: order ?? this.order,
      originOrder: originOrder ?? this.originOrder,
      variable: variable ?? this.variable,
      readConfig: readConfig ?? this.readConfig,
      syncTime: syncTime ?? this.syncTime,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (tocUrl.present) {
      map['toc_url'] = Variable<String>(tocUrl.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (originName.present) {
      map['origin_name'] = Variable<String>(originName.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (customTag.present) {
      map['custom_tag'] = Variable<String>(customTag.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (customCoverUrl.present) {
      map['custom_cover_url'] = Variable<String>(customCoverUrl.value);
    }
    if (intro.present) {
      map['intro'] = Variable<String>(intro.value);
    }
    if (customIntro.present) {
      map['custom_intro'] = Variable<String>(customIntro.value);
    }
    if (charset.present) {
      map['charset'] = Variable<String>(charset.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (group.present) {
      map['group'] = Variable<int>(group.value);
    }
    if (latestChapterTitle.present) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle.value);
    }
    if (latestChapterTime.present) {
      map['latest_chapter_time'] = Variable<int>(latestChapterTime.value);
    }
    if (lastCheckTime.present) {
      map['last_check_time'] = Variable<int>(lastCheckTime.value);
    }
    if (lastCheckCount.present) {
      map['last_check_count'] = Variable<int>(lastCheckCount.value);
    }
    if (totalChapterNum.present) {
      map['total_chapter_num'] = Variable<int>(totalChapterNum.value);
    }
    if (durChapterTitle.present) {
      map['dur_chapter_title'] = Variable<String>(durChapterTitle.value);
    }
    if (durChapterIndex.present) {
      map['dur_chapter_index'] = Variable<int>(durChapterIndex.value);
    }
    if (durChapterPos.present) {
      map['dur_chapter_pos'] = Variable<int>(durChapterPos.value);
    }
    if (durChapterTime.present) {
      map['dur_chapter_time'] = Variable<int>(durChapterTime.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (canUpdate.present) {
      map['can_update'] = Variable<bool>(canUpdate.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (originOrder.present) {
      map['origin_order'] = Variable<int>(originOrder.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (readConfig.present) {
      map['read_config'] = Variable<String>(readConfig.value);
    }
    if (syncTime.present) {
      map['sync_time'] = Variable<int>(syncTime.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BooksCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('customTag: $customTag, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('customCoverUrl: $customCoverUrl, ')
          ..write('intro: $intro, ')
          ..write('customIntro: $customIntro, ')
          ..write('charset: $charset, ')
          ..write('type: $type, ')
          ..write('group: $group, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('latestChapterTime: $latestChapterTime, ')
          ..write('lastCheckTime: $lastCheckTime, ')
          ..write('lastCheckCount: $lastCheckCount, ')
          ..write('totalChapterNum: $totalChapterNum, ')
          ..write('durChapterTitle: $durChapterTitle, ')
          ..write('durChapterIndex: $durChapterIndex, ')
          ..write('durChapterPos: $durChapterPos, ')
          ..write('durChapterTime: $durChapterTime, ')
          ..write('wordCount: $wordCount, ')
          ..write('canUpdate: $canUpdate, ')
          ..write('order: $order, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable, ')
          ..write('readConfig: $readConfig, ')
          ..write('syncTime: $syncTime, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookGroupsTable extends BookGroups
    with TableInfo<$BookGroupsTable, BookGroup> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookGroupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _groupIdMeta = const VerificationMeta(
    'groupId',
  );
  @override
  late final GeneratedColumn<int> groupId = GeneratedColumn<int>(
    'group_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _groupNameMeta = const VerificationMeta(
    'groupName',
  );
  @override
  late final GeneratedColumn<String> groupName = GeneratedColumn<String>(
    'group_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _showMeta = const VerificationMeta('show');
  @override
  late final GeneratedColumn<bool> show = GeneratedColumn<bool>(
    'show',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _coverMeta = const VerificationMeta('cover');
  @override
  late final GeneratedColumn<String> cover = GeneratedColumn<String>(
    'cover',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookSortMeta = const VerificationMeta(
    'bookSort',
  );
  @override
  late final GeneratedColumn<int> bookSort = GeneratedColumn<int>(
    'book_sort',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookOrderMeta = const VerificationMeta(
    'bookOrder',
  );
  @override
  late final GeneratedColumn<int> bookOrder = GeneratedColumn<int>(
    'book_order',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    groupId,
    groupName,
    show,
    order,
    cover,
    variable,
    bookSort,
    bookOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_groups';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookGroup> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('group_id')) {
      context.handle(
        _groupIdMeta,
        groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta),
      );
    }
    if (data.containsKey('group_name')) {
      context.handle(
        _groupNameMeta,
        groupName.isAcceptableOrUnknown(data['group_name']!, _groupNameMeta),
      );
    }
    if (data.containsKey('show')) {
      context.handle(
        _showMeta,
        show.isAcceptableOrUnknown(data['show']!, _showMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    }
    if (data.containsKey('cover')) {
      context.handle(
        _coverMeta,
        cover.isAcceptableOrUnknown(data['cover']!, _coverMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('book_sort')) {
      context.handle(
        _bookSortMeta,
        bookSort.isAcceptableOrUnknown(data['book_sort']!, _bookSortMeta),
      );
    }
    if (data.containsKey('book_order')) {
      context.handle(
        _bookOrderMeta,
        bookOrder.isAcceptableOrUnknown(data['book_order']!, _bookOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {groupId};
  @override
  BookGroup map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookGroup(
      groupId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}group_id'],
      )!,
      groupName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group_name'],
      )!,
      show: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      cover: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      bookSort: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_sort'],
      ),
      bookOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_order'],
      ),
    );
  }

  @override
  $BookGroupsTable createAlias(String alias) {
    return $BookGroupsTable(attachedDatabase, alias);
  }
}

class BookGroup extends DataClass implements Insertable<BookGroup> {
  final int groupId;
  final String groupName;
  final bool show;
  final int order;
  final String? cover;
  final String? variable;
  final int? bookSort;
  final int? bookOrder;
  const BookGroup({
    required this.groupId,
    required this.groupName,
    required this.show,
    required this.order,
    this.cover,
    this.variable,
    this.bookSort,
    this.bookOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['group_id'] = Variable<int>(groupId);
    map['group_name'] = Variable<String>(groupName);
    map['show'] = Variable<bool>(show);
    map['order'] = Variable<int>(order);
    if (!nullToAbsent || cover != null) {
      map['cover'] = Variable<String>(cover);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || bookSort != null) {
      map['book_sort'] = Variable<int>(bookSort);
    }
    if (!nullToAbsent || bookOrder != null) {
      map['book_order'] = Variable<int>(bookOrder);
    }
    return map;
  }

  BookGroupsCompanion toCompanion(bool nullToAbsent) {
    return BookGroupsCompanion(
      groupId: Value(groupId),
      groupName: Value(groupName),
      show: Value(show),
      order: Value(order),
      cover: cover == null && nullToAbsent
          ? const Value.absent()
          : Value(cover),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      bookSort: bookSort == null && nullToAbsent
          ? const Value.absent()
          : Value(bookSort),
      bookOrder: bookOrder == null && nullToAbsent
          ? const Value.absent()
          : Value(bookOrder),
    );
  }

  factory BookGroup.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookGroup(
      groupId: serializer.fromJson<int>(json['groupId']),
      groupName: serializer.fromJson<String>(json['groupName']),
      show: serializer.fromJson<bool>(json['show']),
      order: serializer.fromJson<int>(json['order']),
      cover: serializer.fromJson<String?>(json['cover']),
      variable: serializer.fromJson<String?>(json['variable']),
      bookSort: serializer.fromJson<int?>(json['bookSort']),
      bookOrder: serializer.fromJson<int?>(json['bookOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'groupId': serializer.toJson<int>(groupId),
      'groupName': serializer.toJson<String>(groupName),
      'show': serializer.toJson<bool>(show),
      'order': serializer.toJson<int>(order),
      'cover': serializer.toJson<String?>(cover),
      'variable': serializer.toJson<String?>(variable),
      'bookSort': serializer.toJson<int?>(bookSort),
      'bookOrder': serializer.toJson<int?>(bookOrder),
    };
  }

  BookGroup copyWith({
    int? groupId,
    String? groupName,
    bool? show,
    int? order,
    Value<String?> cover = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    Value<int?> bookSort = const Value.absent(),
    Value<int?> bookOrder = const Value.absent(),
  }) => BookGroup(
    groupId: groupId ?? this.groupId,
    groupName: groupName ?? this.groupName,
    show: show ?? this.show,
    order: order ?? this.order,
    cover: cover.present ? cover.value : this.cover,
    variable: variable.present ? variable.value : this.variable,
    bookSort: bookSort.present ? bookSort.value : this.bookSort,
    bookOrder: bookOrder.present ? bookOrder.value : this.bookOrder,
  );
  BookGroup copyWithCompanion(BookGroupsCompanion data) {
    return BookGroup(
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      groupName: data.groupName.present ? data.groupName.value : this.groupName,
      show: data.show.present ? data.show.value : this.show,
      order: data.order.present ? data.order.value : this.order,
      cover: data.cover.present ? data.cover.value : this.cover,
      variable: data.variable.present ? data.variable.value : this.variable,
      bookSort: data.bookSort.present ? data.bookSort.value : this.bookSort,
      bookOrder: data.bookOrder.present ? data.bookOrder.value : this.bookOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookGroup(')
          ..write('groupId: $groupId, ')
          ..write('groupName: $groupName, ')
          ..write('show: $show, ')
          ..write('order: $order, ')
          ..write('cover: $cover, ')
          ..write('variable: $variable, ')
          ..write('bookSort: $bookSort, ')
          ..write('bookOrder: $bookOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    groupId,
    groupName,
    show,
    order,
    cover,
    variable,
    bookSort,
    bookOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookGroup &&
          other.groupId == this.groupId &&
          other.groupName == this.groupName &&
          other.show == this.show &&
          other.order == this.order &&
          other.cover == this.cover &&
          other.variable == this.variable &&
          other.bookSort == this.bookSort &&
          other.bookOrder == this.bookOrder);
}

class BookGroupsCompanion extends UpdateCompanion<BookGroup> {
  final Value<int> groupId;
  final Value<String> groupName;
  final Value<bool> show;
  final Value<int> order;
  final Value<String?> cover;
  final Value<String?> variable;
  final Value<int?> bookSort;
  final Value<int?> bookOrder;
  const BookGroupsCompanion({
    this.groupId = const Value.absent(),
    this.groupName = const Value.absent(),
    this.show = const Value.absent(),
    this.order = const Value.absent(),
    this.cover = const Value.absent(),
    this.variable = const Value.absent(),
    this.bookSort = const Value.absent(),
    this.bookOrder = const Value.absent(),
  });
  BookGroupsCompanion.insert({
    this.groupId = const Value.absent(),
    this.groupName = const Value.absent(),
    this.show = const Value.absent(),
    this.order = const Value.absent(),
    this.cover = const Value.absent(),
    this.variable = const Value.absent(),
    this.bookSort = const Value.absent(),
    this.bookOrder = const Value.absent(),
  });
  static Insertable<BookGroup> custom({
    Expression<int>? groupId,
    Expression<String>? groupName,
    Expression<bool>? show,
    Expression<int>? order,
    Expression<String>? cover,
    Expression<String>? variable,
    Expression<int>? bookSort,
    Expression<int>? bookOrder,
  }) {
    return RawValuesInsertable({
      if (groupId != null) 'group_id': groupId,
      if (groupName != null) 'group_name': groupName,
      if (show != null) 'show': show,
      if (order != null) 'order': order,
      if (cover != null) 'cover': cover,
      if (variable != null) 'variable': variable,
      if (bookSort != null) 'book_sort': bookSort,
      if (bookOrder != null) 'book_order': bookOrder,
    });
  }

  BookGroupsCompanion copyWith({
    Value<int>? groupId,
    Value<String>? groupName,
    Value<bool>? show,
    Value<int>? order,
    Value<String?>? cover,
    Value<String?>? variable,
    Value<int?>? bookSort,
    Value<int?>? bookOrder,
  }) {
    return BookGroupsCompanion(
      groupId: groupId ?? this.groupId,
      groupName: groupName ?? this.groupName,
      show: show ?? this.show,
      order: order ?? this.order,
      cover: cover ?? this.cover,
      variable: variable ?? this.variable,
      bookSort: bookSort ?? this.bookSort,
      bookOrder: bookOrder ?? this.bookOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (groupId.present) {
      map['group_id'] = Variable<int>(groupId.value);
    }
    if (groupName.present) {
      map['group_name'] = Variable<String>(groupName.value);
    }
    if (show.present) {
      map['show'] = Variable<bool>(show.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (cover.present) {
      map['cover'] = Variable<String>(cover.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (bookSort.present) {
      map['book_sort'] = Variable<int>(bookSort.value);
    }
    if (bookOrder.present) {
      map['book_order'] = Variable<int>(bookOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookGroupsCompanion(')
          ..write('groupId: $groupId, ')
          ..write('groupName: $groupName, ')
          ..write('show: $show, ')
          ..write('order: $order, ')
          ..write('cover: $cover, ')
          ..write('variable: $variable, ')
          ..write('bookSort: $bookSort, ')
          ..write('bookOrder: $bookOrder')
          ..write(')'))
        .toString();
  }
}

class $BookSourcesTable extends BookSources
    with TableInfo<$BookSourcesTable, BookSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookSourceUrlMeta = const VerificationMeta(
    'bookSourceUrl',
  );
  @override
  late final GeneratedColumn<String> bookSourceUrl = GeneratedColumn<String>(
    'book_source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookSourceNameMeta = const VerificationMeta(
    'bookSourceName',
  );
  @override
  late final GeneratedColumn<String> bookSourceName = GeneratedColumn<String>(
    'book_source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookSourceGroupMeta = const VerificationMeta(
    'bookSourceGroup',
  );
  @override
  late final GeneratedColumn<String> bookSourceGroup = GeneratedColumn<String>(
    'book_source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookSourceTypeMeta = const VerificationMeta(
    'bookSourceType',
  );
  @override
  late final GeneratedColumn<int> bookSourceType = GeneratedColumn<int>(
    'book_source_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bookUrlPatternMeta = const VerificationMeta(
    'bookUrlPattern',
  );
  @override
  late final GeneratedColumn<String> bookUrlPattern = GeneratedColumn<String>(
    'book_url_pattern',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _enabledExploreMeta = const VerificationMeta(
    'enabledExplore',
  );
  @override
  late final GeneratedColumn<bool> enabledExplore = GeneratedColumn<bool>(
    'enabled_explore',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled_explore" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<bool> enabledCookieJar = GeneratedColumn<bool>(
    'enabled_cookie_jar',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled_cookie_jar" IN (0, 1))',
    ),
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverDecodeJsMeta = const VerificationMeta(
    'coverDecodeJs',
  );
  @override
  late final GeneratedColumn<String> coverDecodeJs = GeneratedColumn<String>(
    'cover_decode_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookSourceCommentMeta = const VerificationMeta(
    'bookSourceComment',
  );
  @override
  late final GeneratedColumn<String> bookSourceComment =
      GeneratedColumn<String>(
        'book_source_comment',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _variableCommentMeta = const VerificationMeta(
    'variableComment',
  );
  @override
  late final GeneratedColumn<String> variableComment = GeneratedColumn<String>(
    'variable_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _respondTimeMeta = const VerificationMeta(
    'respondTime',
  );
  @override
  late final GeneratedColumn<int> respondTime = GeneratedColumn<int>(
    'respond_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(180000),
  );
  static const VerificationMeta _weightMeta = const VerificationMeta('weight');
  @override
  late final GeneratedColumn<int> weight = GeneratedColumn<int>(
    'weight',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _exploreUrlMeta = const VerificationMeta(
    'exploreUrl',
  );
  @override
  late final GeneratedColumn<String> exploreUrl = GeneratedColumn<String>(
    'explore_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exploreScreenMeta = const VerificationMeta(
    'exploreScreen',
  );
  @override
  late final GeneratedColumn<String> exploreScreen = GeneratedColumn<String>(
    'explore_screen',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _searchUrlMeta = const VerificationMeta(
    'searchUrl',
  );
  @override
  late final GeneratedColumn<String> searchUrl = GeneratedColumn<String>(
    'search_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleExploreMeta = const VerificationMeta(
    'ruleExplore',
  );
  @override
  late final GeneratedColumn<String> ruleExplore = GeneratedColumn<String>(
    'rule_explore',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleSearchMeta = const VerificationMeta(
    'ruleSearch',
  );
  @override
  late final GeneratedColumn<String> ruleSearch = GeneratedColumn<String>(
    'rule_search',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleBookInfoMeta = const VerificationMeta(
    'ruleBookInfo',
  );
  @override
  late final GeneratedColumn<String> ruleBookInfo = GeneratedColumn<String>(
    'rule_book_info',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleTocMeta = const VerificationMeta(
    'ruleToc',
  );
  @override
  late final GeneratedColumn<String> ruleToc = GeneratedColumn<String>(
    'rule_toc',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleContentMeta = const VerificationMeta(
    'ruleContent',
  );
  @override
  late final GeneratedColumn<String> ruleContent = GeneratedColumn<String>(
    'rule_content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _ruleReviewMeta = const VerificationMeta(
    'ruleReview',
  );
  @override
  late final GeneratedColumn<String> ruleReview = GeneratedColumn<String>(
    'rule_review',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _charsetMeta = const VerificationMeta(
    'charset',
  );
  @override
  late final GeneratedColumn<String> charset = GeneratedColumn<String>(
    'charset',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookSourceUrl,
    bookSourceName,
    bookSourceGroup,
    bookSourceType,
    bookUrlPattern,
    customOrder,
    enabled,
    enabledExplore,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    bookSourceComment,
    variableComment,
    variable,
    lastUpdateTime,
    respondTime,
    weight,
    exploreUrl,
    exploreScreen,
    searchUrl,
    ruleExplore,
    ruleSearch,
    ruleBookInfo,
    ruleToc,
    ruleContent,
    ruleReview,
    charset,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_source_url')) {
      context.handle(
        _bookSourceUrlMeta,
        bookSourceUrl.isAcceptableOrUnknown(
          data['book_source_url']!,
          _bookSourceUrlMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceUrlMeta);
    }
    if (data.containsKey('book_source_name')) {
      context.handle(
        _bookSourceNameMeta,
        bookSourceName.isAcceptableOrUnknown(
          data['book_source_name']!,
          _bookSourceNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_bookSourceNameMeta);
    }
    if (data.containsKey('book_source_group')) {
      context.handle(
        _bookSourceGroupMeta,
        bookSourceGroup.isAcceptableOrUnknown(
          data['book_source_group']!,
          _bookSourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('book_source_type')) {
      context.handle(
        _bookSourceTypeMeta,
        bookSourceType.isAcceptableOrUnknown(
          data['book_source_type']!,
          _bookSourceTypeMeta,
        ),
      );
    }
    if (data.containsKey('book_url_pattern')) {
      context.handle(
        _bookUrlPatternMeta,
        bookUrlPattern.isAcceptableOrUnknown(
          data['book_url_pattern']!,
          _bookUrlPatternMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('enabled_explore')) {
      context.handle(
        _enabledExploreMeta,
        enabledExplore.isAcceptableOrUnknown(
          data['enabled_explore']!,
          _enabledExploreMeta,
        ),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('cover_decode_js')) {
      context.handle(
        _coverDecodeJsMeta,
        coverDecodeJs.isAcceptableOrUnknown(
          data['cover_decode_js']!,
          _coverDecodeJsMeta,
        ),
      );
    }
    if (data.containsKey('book_source_comment')) {
      context.handle(
        _bookSourceCommentMeta,
        bookSourceComment.isAcceptableOrUnknown(
          data['book_source_comment']!,
          _bookSourceCommentMeta,
        ),
      );
    }
    if (data.containsKey('variable_comment')) {
      context.handle(
        _variableCommentMeta,
        variableComment.isAcceptableOrUnknown(
          data['variable_comment']!,
          _variableCommentMeta,
        ),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('respond_time')) {
      context.handle(
        _respondTimeMeta,
        respondTime.isAcceptableOrUnknown(
          data['respond_time']!,
          _respondTimeMeta,
        ),
      );
    }
    if (data.containsKey('weight')) {
      context.handle(
        _weightMeta,
        weight.isAcceptableOrUnknown(data['weight']!, _weightMeta),
      );
    }
    if (data.containsKey('explore_url')) {
      context.handle(
        _exploreUrlMeta,
        exploreUrl.isAcceptableOrUnknown(data['explore_url']!, _exploreUrlMeta),
      );
    }
    if (data.containsKey('explore_screen')) {
      context.handle(
        _exploreScreenMeta,
        exploreScreen.isAcceptableOrUnknown(
          data['explore_screen']!,
          _exploreScreenMeta,
        ),
      );
    }
    if (data.containsKey('search_url')) {
      context.handle(
        _searchUrlMeta,
        searchUrl.isAcceptableOrUnknown(data['search_url']!, _searchUrlMeta),
      );
    }
    if (data.containsKey('rule_explore')) {
      context.handle(
        _ruleExploreMeta,
        ruleExplore.isAcceptableOrUnknown(
          data['rule_explore']!,
          _ruleExploreMeta,
        ),
      );
    }
    if (data.containsKey('rule_search')) {
      context.handle(
        _ruleSearchMeta,
        ruleSearch.isAcceptableOrUnknown(data['rule_search']!, _ruleSearchMeta),
      );
    }
    if (data.containsKey('rule_book_info')) {
      context.handle(
        _ruleBookInfoMeta,
        ruleBookInfo.isAcceptableOrUnknown(
          data['rule_book_info']!,
          _ruleBookInfoMeta,
        ),
      );
    }
    if (data.containsKey('rule_toc')) {
      context.handle(
        _ruleTocMeta,
        ruleToc.isAcceptableOrUnknown(data['rule_toc']!, _ruleTocMeta),
      );
    }
    if (data.containsKey('rule_content')) {
      context.handle(
        _ruleContentMeta,
        ruleContent.isAcceptableOrUnknown(
          data['rule_content']!,
          _ruleContentMeta,
        ),
      );
    }
    if (data.containsKey('rule_review')) {
      context.handle(
        _ruleReviewMeta,
        ruleReview.isAcceptableOrUnknown(data['rule_review']!, _ruleReviewMeta),
      );
    }
    if (data.containsKey('charset')) {
      context.handle(
        _charsetMeta,
        charset.isAcceptableOrUnknown(data['charset']!, _charsetMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookSourceUrl};
  @override
  BookSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookSource(
      bookSourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_url'],
      )!,
      bookSourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_name'],
      )!,
      bookSourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_group'],
      ),
      bookSourceType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_source_type'],
      )!,
      bookUrlPattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url_pattern'],
      ),
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      enabledExplore: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled_explore'],
      )!,
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled_cookie_jar'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      coverDecodeJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_decode_js'],
      ),
      bookSourceComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_comment'],
      ),
      variableComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable_comment'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      respondTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}respond_time'],
      )!,
      weight: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weight'],
      )!,
      exploreUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}explore_url'],
      ),
      exploreScreen: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}explore_screen'],
      ),
      searchUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_url'],
      ),
      ruleExplore: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_explore'],
      ),
      ruleSearch: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_search'],
      ),
      ruleBookInfo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_book_info'],
      ),
      ruleToc: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_toc'],
      ),
      ruleContent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_content'],
      ),
      ruleReview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule_review'],
      ),
      charset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}charset'],
      ),
    );
  }

  @override
  $BookSourcesTable createAlias(String alias) {
    return $BookSourcesTable(attachedDatabase, alias);
  }
}

class BookSource extends DataClass implements Insertable<BookSource> {
  final String bookSourceUrl;
  final String bookSourceName;
  final String? bookSourceGroup;
  final int bookSourceType;
  final String? bookUrlPattern;
  final int customOrder;
  final bool enabled;
  final bool enabledExplore;
  final String? jsLib;
  final bool? enabledCookieJar;
  final String? concurrentRate;
  final String? header;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final String? coverDecodeJs;
  final String? bookSourceComment;
  final String? variableComment;
  final String? variable;
  final int lastUpdateTime;
  final int respondTime;
  final int weight;
  final String? exploreUrl;
  final String? exploreScreen;
  final String? searchUrl;
  final String? ruleExplore;
  final String? ruleSearch;
  final String? ruleBookInfo;
  final String? ruleToc;
  final String? ruleContent;
  final String? ruleReview;
  final String? charset;
  const BookSource({
    required this.bookSourceUrl,
    required this.bookSourceName,
    this.bookSourceGroup,
    required this.bookSourceType,
    this.bookUrlPattern,
    required this.customOrder,
    required this.enabled,
    required this.enabledExplore,
    this.jsLib,
    this.enabledCookieJar,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    this.coverDecodeJs,
    this.bookSourceComment,
    this.variableComment,
    this.variable,
    required this.lastUpdateTime,
    required this.respondTime,
    required this.weight,
    this.exploreUrl,
    this.exploreScreen,
    this.searchUrl,
    this.ruleExplore,
    this.ruleSearch,
    this.ruleBookInfo,
    this.ruleToc,
    this.ruleContent,
    this.ruleReview,
    this.charset,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_source_url'] = Variable<String>(bookSourceUrl);
    map['book_source_name'] = Variable<String>(bookSourceName);
    if (!nullToAbsent || bookSourceGroup != null) {
      map['book_source_group'] = Variable<String>(bookSourceGroup);
    }
    map['book_source_type'] = Variable<int>(bookSourceType);
    if (!nullToAbsent || bookUrlPattern != null) {
      map['book_url_pattern'] = Variable<String>(bookUrlPattern);
    }
    map['custom_order'] = Variable<int>(customOrder);
    map['enabled'] = Variable<bool>(enabled);
    map['enabled_explore'] = Variable<bool>(enabledExplore);
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || enabledCookieJar != null) {
      map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    if (!nullToAbsent || coverDecodeJs != null) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs);
    }
    if (!nullToAbsent || bookSourceComment != null) {
      map['book_source_comment'] = Variable<String>(bookSourceComment);
    }
    if (!nullToAbsent || variableComment != null) {
      map['variable_comment'] = Variable<String>(variableComment);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['respond_time'] = Variable<int>(respondTime);
    map['weight'] = Variable<int>(weight);
    if (!nullToAbsent || exploreUrl != null) {
      map['explore_url'] = Variable<String>(exploreUrl);
    }
    if (!nullToAbsent || exploreScreen != null) {
      map['explore_screen'] = Variable<String>(exploreScreen);
    }
    if (!nullToAbsent || searchUrl != null) {
      map['search_url'] = Variable<String>(searchUrl);
    }
    if (!nullToAbsent || ruleExplore != null) {
      map['rule_explore'] = Variable<String>(ruleExplore);
    }
    if (!nullToAbsent || ruleSearch != null) {
      map['rule_search'] = Variable<String>(ruleSearch);
    }
    if (!nullToAbsent || ruleBookInfo != null) {
      map['rule_book_info'] = Variable<String>(ruleBookInfo);
    }
    if (!nullToAbsent || ruleToc != null) {
      map['rule_toc'] = Variable<String>(ruleToc);
    }
    if (!nullToAbsent || ruleContent != null) {
      map['rule_content'] = Variable<String>(ruleContent);
    }
    if (!nullToAbsent || ruleReview != null) {
      map['rule_review'] = Variable<String>(ruleReview);
    }
    if (!nullToAbsent || charset != null) {
      map['charset'] = Variable<String>(charset);
    }
    return map;
  }

  BookSourcesCompanion toCompanion(bool nullToAbsent) {
    return BookSourcesCompanion(
      bookSourceUrl: Value(bookSourceUrl),
      bookSourceName: Value(bookSourceName),
      bookSourceGroup: bookSourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(bookSourceGroup),
      bookSourceType: Value(bookSourceType),
      bookUrlPattern: bookUrlPattern == null && nullToAbsent
          ? const Value.absent()
          : Value(bookUrlPattern),
      customOrder: Value(customOrder),
      enabled: Value(enabled),
      enabledExplore: Value(enabledExplore),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      enabledCookieJar: enabledCookieJar == null && nullToAbsent
          ? const Value.absent()
          : Value(enabledCookieJar),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      coverDecodeJs: coverDecodeJs == null && nullToAbsent
          ? const Value.absent()
          : Value(coverDecodeJs),
      bookSourceComment: bookSourceComment == null && nullToAbsent
          ? const Value.absent()
          : Value(bookSourceComment),
      variableComment: variableComment == null && nullToAbsent
          ? const Value.absent()
          : Value(variableComment),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      lastUpdateTime: Value(lastUpdateTime),
      respondTime: Value(respondTime),
      weight: Value(weight),
      exploreUrl: exploreUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(exploreUrl),
      exploreScreen: exploreScreen == null && nullToAbsent
          ? const Value.absent()
          : Value(exploreScreen),
      searchUrl: searchUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(searchUrl),
      ruleExplore: ruleExplore == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleExplore),
      ruleSearch: ruleSearch == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleSearch),
      ruleBookInfo: ruleBookInfo == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleBookInfo),
      ruleToc: ruleToc == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleToc),
      ruleContent: ruleContent == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleContent),
      ruleReview: ruleReview == null && nullToAbsent
          ? const Value.absent()
          : Value(ruleReview),
      charset: charset == null && nullToAbsent
          ? const Value.absent()
          : Value(charset),
    );
  }

  factory BookSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookSource(
      bookSourceUrl: serializer.fromJson<String>(json['bookSourceUrl']),
      bookSourceName: serializer.fromJson<String>(json['bookSourceName']),
      bookSourceGroup: serializer.fromJson<String?>(json['bookSourceGroup']),
      bookSourceType: serializer.fromJson<int>(json['bookSourceType']),
      bookUrlPattern: serializer.fromJson<String?>(json['bookUrlPattern']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      enabledExplore: serializer.fromJson<bool>(json['enabledExplore']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      enabledCookieJar: serializer.fromJson<bool?>(json['enabledCookieJar']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      header: serializer.fromJson<String?>(json['header']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      coverDecodeJs: serializer.fromJson<String?>(json['coverDecodeJs']),
      bookSourceComment: serializer.fromJson<String?>(
        json['bookSourceComment'],
      ),
      variableComment: serializer.fromJson<String?>(json['variableComment']),
      variable: serializer.fromJson<String?>(json['variable']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      respondTime: serializer.fromJson<int>(json['respondTime']),
      weight: serializer.fromJson<int>(json['weight']),
      exploreUrl: serializer.fromJson<String?>(json['exploreUrl']),
      exploreScreen: serializer.fromJson<String?>(json['exploreScreen']),
      searchUrl: serializer.fromJson<String?>(json['searchUrl']),
      ruleExplore: serializer.fromJson<String?>(json['ruleExplore']),
      ruleSearch: serializer.fromJson<String?>(json['ruleSearch']),
      ruleBookInfo: serializer.fromJson<String?>(json['ruleBookInfo']),
      ruleToc: serializer.fromJson<String?>(json['ruleToc']),
      ruleContent: serializer.fromJson<String?>(json['ruleContent']),
      ruleReview: serializer.fromJson<String?>(json['ruleReview']),
      charset: serializer.fromJson<String?>(json['charset']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookSourceUrl': serializer.toJson<String>(bookSourceUrl),
      'bookSourceName': serializer.toJson<String>(bookSourceName),
      'bookSourceGroup': serializer.toJson<String?>(bookSourceGroup),
      'bookSourceType': serializer.toJson<int>(bookSourceType),
      'bookUrlPattern': serializer.toJson<String?>(bookUrlPattern),
      'customOrder': serializer.toJson<int>(customOrder),
      'enabled': serializer.toJson<bool>(enabled),
      'enabledExplore': serializer.toJson<bool>(enabledExplore),
      'jsLib': serializer.toJson<String?>(jsLib),
      'enabledCookieJar': serializer.toJson<bool?>(enabledCookieJar),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'header': serializer.toJson<String?>(header),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'coverDecodeJs': serializer.toJson<String?>(coverDecodeJs),
      'bookSourceComment': serializer.toJson<String?>(bookSourceComment),
      'variableComment': serializer.toJson<String?>(variableComment),
      'variable': serializer.toJson<String?>(variable),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'respondTime': serializer.toJson<int>(respondTime),
      'weight': serializer.toJson<int>(weight),
      'exploreUrl': serializer.toJson<String?>(exploreUrl),
      'exploreScreen': serializer.toJson<String?>(exploreScreen),
      'searchUrl': serializer.toJson<String?>(searchUrl),
      'ruleExplore': serializer.toJson<String?>(ruleExplore),
      'ruleSearch': serializer.toJson<String?>(ruleSearch),
      'ruleBookInfo': serializer.toJson<String?>(ruleBookInfo),
      'ruleToc': serializer.toJson<String?>(ruleToc),
      'ruleContent': serializer.toJson<String?>(ruleContent),
      'ruleReview': serializer.toJson<String?>(ruleReview),
      'charset': serializer.toJson<String?>(charset),
    };
  }

  BookSource copyWith({
    String? bookSourceUrl,
    String? bookSourceName,
    Value<String?> bookSourceGroup = const Value.absent(),
    int? bookSourceType,
    Value<String?> bookUrlPattern = const Value.absent(),
    int? customOrder,
    bool? enabled,
    bool? enabledExplore,
    Value<String?> jsLib = const Value.absent(),
    Value<bool?> enabledCookieJar = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    Value<String?> coverDecodeJs = const Value.absent(),
    Value<String?> bookSourceComment = const Value.absent(),
    Value<String?> variableComment = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    int? lastUpdateTime,
    int? respondTime,
    int? weight,
    Value<String?> exploreUrl = const Value.absent(),
    Value<String?> exploreScreen = const Value.absent(),
    Value<String?> searchUrl = const Value.absent(),
    Value<String?> ruleExplore = const Value.absent(),
    Value<String?> ruleSearch = const Value.absent(),
    Value<String?> ruleBookInfo = const Value.absent(),
    Value<String?> ruleToc = const Value.absent(),
    Value<String?> ruleContent = const Value.absent(),
    Value<String?> ruleReview = const Value.absent(),
    Value<String?> charset = const Value.absent(),
  }) => BookSource(
    bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
    bookSourceName: bookSourceName ?? this.bookSourceName,
    bookSourceGroup: bookSourceGroup.present
        ? bookSourceGroup.value
        : this.bookSourceGroup,
    bookSourceType: bookSourceType ?? this.bookSourceType,
    bookUrlPattern: bookUrlPattern.present
        ? bookUrlPattern.value
        : this.bookUrlPattern,
    customOrder: customOrder ?? this.customOrder,
    enabled: enabled ?? this.enabled,
    enabledExplore: enabledExplore ?? this.enabledExplore,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    enabledCookieJar: enabledCookieJar.present
        ? enabledCookieJar.value
        : this.enabledCookieJar,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    header: header.present ? header.value : this.header,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    coverDecodeJs: coverDecodeJs.present
        ? coverDecodeJs.value
        : this.coverDecodeJs,
    bookSourceComment: bookSourceComment.present
        ? bookSourceComment.value
        : this.bookSourceComment,
    variableComment: variableComment.present
        ? variableComment.value
        : this.variableComment,
    variable: variable.present ? variable.value : this.variable,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    respondTime: respondTime ?? this.respondTime,
    weight: weight ?? this.weight,
    exploreUrl: exploreUrl.present ? exploreUrl.value : this.exploreUrl,
    exploreScreen: exploreScreen.present
        ? exploreScreen.value
        : this.exploreScreen,
    searchUrl: searchUrl.present ? searchUrl.value : this.searchUrl,
    ruleExplore: ruleExplore.present ? ruleExplore.value : this.ruleExplore,
    ruleSearch: ruleSearch.present ? ruleSearch.value : this.ruleSearch,
    ruleBookInfo: ruleBookInfo.present ? ruleBookInfo.value : this.ruleBookInfo,
    ruleToc: ruleToc.present ? ruleToc.value : this.ruleToc,
    ruleContent: ruleContent.present ? ruleContent.value : this.ruleContent,
    ruleReview: ruleReview.present ? ruleReview.value : this.ruleReview,
    charset: charset.present ? charset.value : this.charset,
  );
  BookSource copyWithCompanion(BookSourcesCompanion data) {
    return BookSource(
      bookSourceUrl: data.bookSourceUrl.present
          ? data.bookSourceUrl.value
          : this.bookSourceUrl,
      bookSourceName: data.bookSourceName.present
          ? data.bookSourceName.value
          : this.bookSourceName,
      bookSourceGroup: data.bookSourceGroup.present
          ? data.bookSourceGroup.value
          : this.bookSourceGroup,
      bookSourceType: data.bookSourceType.present
          ? data.bookSourceType.value
          : this.bookSourceType,
      bookUrlPattern: data.bookUrlPattern.present
          ? data.bookUrlPattern.value
          : this.bookUrlPattern,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      enabledExplore: data.enabledExplore.present
          ? data.enabledExplore.value
          : this.enabledExplore,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      header: data.header.present ? data.header.value : this.header,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      coverDecodeJs: data.coverDecodeJs.present
          ? data.coverDecodeJs.value
          : this.coverDecodeJs,
      bookSourceComment: data.bookSourceComment.present
          ? data.bookSourceComment.value
          : this.bookSourceComment,
      variableComment: data.variableComment.present
          ? data.variableComment.value
          : this.variableComment,
      variable: data.variable.present ? data.variable.value : this.variable,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      respondTime: data.respondTime.present
          ? data.respondTime.value
          : this.respondTime,
      weight: data.weight.present ? data.weight.value : this.weight,
      exploreUrl: data.exploreUrl.present
          ? data.exploreUrl.value
          : this.exploreUrl,
      exploreScreen: data.exploreScreen.present
          ? data.exploreScreen.value
          : this.exploreScreen,
      searchUrl: data.searchUrl.present ? data.searchUrl.value : this.searchUrl,
      ruleExplore: data.ruleExplore.present
          ? data.ruleExplore.value
          : this.ruleExplore,
      ruleSearch: data.ruleSearch.present
          ? data.ruleSearch.value
          : this.ruleSearch,
      ruleBookInfo: data.ruleBookInfo.present
          ? data.ruleBookInfo.value
          : this.ruleBookInfo,
      ruleToc: data.ruleToc.present ? data.ruleToc.value : this.ruleToc,
      ruleContent: data.ruleContent.present
          ? data.ruleContent.value
          : this.ruleContent,
      ruleReview: data.ruleReview.present
          ? data.ruleReview.value
          : this.ruleReview,
      charset: data.charset.present ? data.charset.value : this.charset,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookSource(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('bookSourceName: $bookSourceName, ')
          ..write('bookSourceGroup: $bookSourceGroup, ')
          ..write('bookSourceType: $bookSourceType, ')
          ..write('bookUrlPattern: $bookUrlPattern, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('enabledExplore: $enabledExplore, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('bookSourceComment: $bookSourceComment, ')
          ..write('variableComment: $variableComment, ')
          ..write('variable: $variable, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('respondTime: $respondTime, ')
          ..write('weight: $weight, ')
          ..write('exploreUrl: $exploreUrl, ')
          ..write('exploreScreen: $exploreScreen, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('ruleExplore: $ruleExplore, ')
          ..write('ruleSearch: $ruleSearch, ')
          ..write('ruleBookInfo: $ruleBookInfo, ')
          ..write('ruleToc: $ruleToc, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('ruleReview: $ruleReview, ')
          ..write('charset: $charset')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    bookSourceUrl,
    bookSourceName,
    bookSourceGroup,
    bookSourceType,
    bookUrlPattern,
    customOrder,
    enabled,
    enabledExplore,
    jsLib,
    enabledCookieJar,
    concurrentRate,
    header,
    loginUrl,
    loginUi,
    loginCheckJs,
    coverDecodeJs,
    bookSourceComment,
    variableComment,
    variable,
    lastUpdateTime,
    respondTime,
    weight,
    exploreUrl,
    exploreScreen,
    searchUrl,
    ruleExplore,
    ruleSearch,
    ruleBookInfo,
    ruleToc,
    ruleContent,
    ruleReview,
    charset,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookSource &&
          other.bookSourceUrl == this.bookSourceUrl &&
          other.bookSourceName == this.bookSourceName &&
          other.bookSourceGroup == this.bookSourceGroup &&
          other.bookSourceType == this.bookSourceType &&
          other.bookUrlPattern == this.bookUrlPattern &&
          other.customOrder == this.customOrder &&
          other.enabled == this.enabled &&
          other.enabledExplore == this.enabledExplore &&
          other.jsLib == this.jsLib &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.concurrentRate == this.concurrentRate &&
          other.header == this.header &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.loginCheckJs == this.loginCheckJs &&
          other.coverDecodeJs == this.coverDecodeJs &&
          other.bookSourceComment == this.bookSourceComment &&
          other.variableComment == this.variableComment &&
          other.variable == this.variable &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.respondTime == this.respondTime &&
          other.weight == this.weight &&
          other.exploreUrl == this.exploreUrl &&
          other.exploreScreen == this.exploreScreen &&
          other.searchUrl == this.searchUrl &&
          other.ruleExplore == this.ruleExplore &&
          other.ruleSearch == this.ruleSearch &&
          other.ruleBookInfo == this.ruleBookInfo &&
          other.ruleToc == this.ruleToc &&
          other.ruleContent == this.ruleContent &&
          other.ruleReview == this.ruleReview &&
          other.charset == this.charset);
}

class BookSourcesCompanion extends UpdateCompanion<BookSource> {
  final Value<String> bookSourceUrl;
  final Value<String> bookSourceName;
  final Value<String?> bookSourceGroup;
  final Value<int> bookSourceType;
  final Value<String?> bookUrlPattern;
  final Value<int> customOrder;
  final Value<bool> enabled;
  final Value<bool> enabledExplore;
  final Value<String?> jsLib;
  final Value<bool?> enabledCookieJar;
  final Value<String?> concurrentRate;
  final Value<String?> header;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> loginCheckJs;
  final Value<String?> coverDecodeJs;
  final Value<String?> bookSourceComment;
  final Value<String?> variableComment;
  final Value<String?> variable;
  final Value<int> lastUpdateTime;
  final Value<int> respondTime;
  final Value<int> weight;
  final Value<String?> exploreUrl;
  final Value<String?> exploreScreen;
  final Value<String?> searchUrl;
  final Value<String?> ruleExplore;
  final Value<String?> ruleSearch;
  final Value<String?> ruleBookInfo;
  final Value<String?> ruleToc;
  final Value<String?> ruleContent;
  final Value<String?> ruleReview;
  final Value<String?> charset;
  final Value<int> rowid;
  const BookSourcesCompanion({
    this.bookSourceUrl = const Value.absent(),
    this.bookSourceName = const Value.absent(),
    this.bookSourceGroup = const Value.absent(),
    this.bookSourceType = const Value.absent(),
    this.bookUrlPattern = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.enabledExplore = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.bookSourceComment = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.variable = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.respondTime = const Value.absent(),
    this.weight = const Value.absent(),
    this.exploreUrl = const Value.absent(),
    this.exploreScreen = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.ruleExplore = const Value.absent(),
    this.ruleSearch = const Value.absent(),
    this.ruleBookInfo = const Value.absent(),
    this.ruleToc = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.ruleReview = const Value.absent(),
    this.charset = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookSourcesCompanion.insert({
    required String bookSourceUrl,
    required String bookSourceName,
    this.bookSourceGroup = const Value.absent(),
    this.bookSourceType = const Value.absent(),
    this.bookUrlPattern = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.enabledExplore = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.bookSourceComment = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.variable = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.respondTime = const Value.absent(),
    this.weight = const Value.absent(),
    this.exploreUrl = const Value.absent(),
    this.exploreScreen = const Value.absent(),
    this.searchUrl = const Value.absent(),
    this.ruleExplore = const Value.absent(),
    this.ruleSearch = const Value.absent(),
    this.ruleBookInfo = const Value.absent(),
    this.ruleToc = const Value.absent(),
    this.ruleContent = const Value.absent(),
    this.ruleReview = const Value.absent(),
    this.charset = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookSourceUrl = Value(bookSourceUrl),
       bookSourceName = Value(bookSourceName);
  static Insertable<BookSource> custom({
    Expression<String>? bookSourceUrl,
    Expression<String>? bookSourceName,
    Expression<String>? bookSourceGroup,
    Expression<int>? bookSourceType,
    Expression<String>? bookUrlPattern,
    Expression<int>? customOrder,
    Expression<bool>? enabled,
    Expression<bool>? enabledExplore,
    Expression<String>? jsLib,
    Expression<bool>? enabledCookieJar,
    Expression<String>? concurrentRate,
    Expression<String>? header,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? loginCheckJs,
    Expression<String>? coverDecodeJs,
    Expression<String>? bookSourceComment,
    Expression<String>? variableComment,
    Expression<String>? variable,
    Expression<int>? lastUpdateTime,
    Expression<int>? respondTime,
    Expression<int>? weight,
    Expression<String>? exploreUrl,
    Expression<String>? exploreScreen,
    Expression<String>? searchUrl,
    Expression<String>? ruleExplore,
    Expression<String>? ruleSearch,
    Expression<String>? ruleBookInfo,
    Expression<String>? ruleToc,
    Expression<String>? ruleContent,
    Expression<String>? ruleReview,
    Expression<String>? charset,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookSourceUrl != null) 'book_source_url': bookSourceUrl,
      if (bookSourceName != null) 'book_source_name': bookSourceName,
      if (bookSourceGroup != null) 'book_source_group': bookSourceGroup,
      if (bookSourceType != null) 'book_source_type': bookSourceType,
      if (bookUrlPattern != null) 'book_url_pattern': bookUrlPattern,
      if (customOrder != null) 'custom_order': customOrder,
      if (enabled != null) 'enabled': enabled,
      if (enabledExplore != null) 'enabled_explore': enabledExplore,
      if (jsLib != null) 'js_lib': jsLib,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (header != null) 'header': header,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (coverDecodeJs != null) 'cover_decode_js': coverDecodeJs,
      if (bookSourceComment != null) 'book_source_comment': bookSourceComment,
      if (variableComment != null) 'variable_comment': variableComment,
      if (variable != null) 'variable': variable,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (respondTime != null) 'respond_time': respondTime,
      if (weight != null) 'weight': weight,
      if (exploreUrl != null) 'explore_url': exploreUrl,
      if (exploreScreen != null) 'explore_screen': exploreScreen,
      if (searchUrl != null) 'search_url': searchUrl,
      if (ruleExplore != null) 'rule_explore': ruleExplore,
      if (ruleSearch != null) 'rule_search': ruleSearch,
      if (ruleBookInfo != null) 'rule_book_info': ruleBookInfo,
      if (ruleToc != null) 'rule_toc': ruleToc,
      if (ruleContent != null) 'rule_content': ruleContent,
      if (ruleReview != null) 'rule_review': ruleReview,
      if (charset != null) 'charset': charset,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookSourcesCompanion copyWith({
    Value<String>? bookSourceUrl,
    Value<String>? bookSourceName,
    Value<String?>? bookSourceGroup,
    Value<int>? bookSourceType,
    Value<String?>? bookUrlPattern,
    Value<int>? customOrder,
    Value<bool>? enabled,
    Value<bool>? enabledExplore,
    Value<String?>? jsLib,
    Value<bool?>? enabledCookieJar,
    Value<String?>? concurrentRate,
    Value<String?>? header,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? loginCheckJs,
    Value<String?>? coverDecodeJs,
    Value<String?>? bookSourceComment,
    Value<String?>? variableComment,
    Value<String?>? variable,
    Value<int>? lastUpdateTime,
    Value<int>? respondTime,
    Value<int>? weight,
    Value<String?>? exploreUrl,
    Value<String?>? exploreScreen,
    Value<String?>? searchUrl,
    Value<String?>? ruleExplore,
    Value<String?>? ruleSearch,
    Value<String?>? ruleBookInfo,
    Value<String?>? ruleToc,
    Value<String?>? ruleContent,
    Value<String?>? ruleReview,
    Value<String?>? charset,
    Value<int>? rowid,
  }) {
    return BookSourcesCompanion(
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      bookSourceName: bookSourceName ?? this.bookSourceName,
      bookSourceGroup: bookSourceGroup ?? this.bookSourceGroup,
      bookSourceType: bookSourceType ?? this.bookSourceType,
      bookUrlPattern: bookUrlPattern ?? this.bookUrlPattern,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      enabledExplore: enabledExplore ?? this.enabledExplore,
      jsLib: jsLib ?? this.jsLib,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      bookSourceComment: bookSourceComment ?? this.bookSourceComment,
      variableComment: variableComment ?? this.variableComment,
      variable: variable ?? this.variable,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      respondTime: respondTime ?? this.respondTime,
      weight: weight ?? this.weight,
      exploreUrl: exploreUrl ?? this.exploreUrl,
      exploreScreen: exploreScreen ?? this.exploreScreen,
      searchUrl: searchUrl ?? this.searchUrl,
      ruleExplore: ruleExplore ?? this.ruleExplore,
      ruleSearch: ruleSearch ?? this.ruleSearch,
      ruleBookInfo: ruleBookInfo ?? this.ruleBookInfo,
      ruleToc: ruleToc ?? this.ruleToc,
      ruleContent: ruleContent ?? this.ruleContent,
      ruleReview: ruleReview ?? this.ruleReview,
      charset: charset ?? this.charset,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookSourceUrl.present) {
      map['book_source_url'] = Variable<String>(bookSourceUrl.value);
    }
    if (bookSourceName.present) {
      map['book_source_name'] = Variable<String>(bookSourceName.value);
    }
    if (bookSourceGroup.present) {
      map['book_source_group'] = Variable<String>(bookSourceGroup.value);
    }
    if (bookSourceType.present) {
      map['book_source_type'] = Variable<int>(bookSourceType.value);
    }
    if (bookUrlPattern.present) {
      map['book_url_pattern'] = Variable<String>(bookUrlPattern.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (enabledExplore.present) {
      map['enabled_explore'] = Variable<bool>(enabledExplore.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (coverDecodeJs.present) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs.value);
    }
    if (bookSourceComment.present) {
      map['book_source_comment'] = Variable<String>(bookSourceComment.value);
    }
    if (variableComment.present) {
      map['variable_comment'] = Variable<String>(variableComment.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (respondTime.present) {
      map['respond_time'] = Variable<int>(respondTime.value);
    }
    if (weight.present) {
      map['weight'] = Variable<int>(weight.value);
    }
    if (exploreUrl.present) {
      map['explore_url'] = Variable<String>(exploreUrl.value);
    }
    if (exploreScreen.present) {
      map['explore_screen'] = Variable<String>(exploreScreen.value);
    }
    if (searchUrl.present) {
      map['search_url'] = Variable<String>(searchUrl.value);
    }
    if (ruleExplore.present) {
      map['rule_explore'] = Variable<String>(ruleExplore.value);
    }
    if (ruleSearch.present) {
      map['rule_search'] = Variable<String>(ruleSearch.value);
    }
    if (ruleBookInfo.present) {
      map['rule_book_info'] = Variable<String>(ruleBookInfo.value);
    }
    if (ruleToc.present) {
      map['rule_toc'] = Variable<String>(ruleToc.value);
    }
    if (ruleContent.present) {
      map['rule_content'] = Variable<String>(ruleContent.value);
    }
    if (ruleReview.present) {
      map['rule_review'] = Variable<String>(ruleReview.value);
    }
    if (charset.present) {
      map['charset'] = Variable<String>(charset.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookSourcesCompanion(')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('bookSourceName: $bookSourceName, ')
          ..write('bookSourceGroup: $bookSourceGroup, ')
          ..write('bookSourceType: $bookSourceType, ')
          ..write('bookUrlPattern: $bookUrlPattern, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('enabledExplore: $enabledExplore, ')
          ..write('jsLib: $jsLib, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('bookSourceComment: $bookSourceComment, ')
          ..write('variableComment: $variableComment, ')
          ..write('variable: $variable, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('respondTime: $respondTime, ')
          ..write('weight: $weight, ')
          ..write('exploreUrl: $exploreUrl, ')
          ..write('exploreScreen: $exploreScreen, ')
          ..write('searchUrl: $searchUrl, ')
          ..write('ruleExplore: $ruleExplore, ')
          ..write('ruleSearch: $ruleSearch, ')
          ..write('ruleBookInfo: $ruleBookInfo, ')
          ..write('ruleToc: $ruleToc, ')
          ..write('ruleContent: $ruleContent, ')
          ..write('ruleReview: $ruleReview, ')
          ..write('charset: $charset, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ChaptersTable extends Chapters
    with TableInfo<$ChaptersTable, BookChapterData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChaptersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVolumeMeta = const VerificationMeta(
    'isVolume',
  );
  @override
  late final GeneratedColumn<bool> isVolume = GeneratedColumn<bool>(
    'is_volume',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_volume" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _baseUrlMeta = const VerificationMeta(
    'baseUrl',
  );
  @override
  late final GeneratedColumn<String> baseUrl = GeneratedColumn<String>(
    'base_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
    'index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isVipMeta = const VerificationMeta('isVip');
  @override
  late final GeneratedColumn<bool> isVip = GeneratedColumn<bool>(
    'is_vip',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_vip" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isPayMeta = const VerificationMeta('isPay');
  @override
  late final GeneratedColumn<bool> isPay = GeneratedColumn<bool>(
    'is_pay',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pay" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _resourceUrlMeta = const VerificationMeta(
    'resourceUrl',
  );
  @override
  late final GeneratedColumn<String> resourceUrl = GeneratedColumn<String>(
    'resource_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _tagMeta = const VerificationMeta('tag');
  @override
  late final GeneratedColumn<String> tag = GeneratedColumn<String>(
    'tag',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startMeta = const VerificationMeta('start');
  @override
  late final GeneratedColumn<int> start = GeneratedColumn<int>(
    'start',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endMeta = const VerificationMeta('end');
  @override
  late final GeneratedColumn<int> end = GeneratedColumn<int>(
    'end',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startFragmentIdMeta = const VerificationMeta(
    'startFragmentId',
  );
  @override
  late final GeneratedColumn<String> startFragmentId = GeneratedColumn<String>(
    'start_fragment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _endFragmentIdMeta = const VerificationMeta(
    'endFragmentId',
  );
  @override
  late final GeneratedColumn<String> endFragmentId = GeneratedColumn<String>(
    'end_fragment_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<int> level = GeneratedColumn<int>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageUrlsMeta = const VerificationMeta(
    'imageUrls',
  );
  @override
  late final GeneratedColumn<String> imageUrls = GeneratedColumn<String>(
    'image_urls',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isFallbackMeta = const VerificationMeta(
    'isFallback',
  );
  @override
  late final GeneratedColumn<bool> isFallback = GeneratedColumn<bool>(
    'is_fallback',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_fallback" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    url,
    title,
    isVolume,
    baseUrl,
    bookUrl,
    index,
    isVip,
    isPay,
    resourceUrl,
    tag,
    wordCount,
    start,
    end,
    startFragmentId,
    endFragmentId,
    level,
    parentId,
    variable,
    imageUrls,
    isFallback,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapters';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookChapterData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    } else if (isInserting) {
      context.missing(_urlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('is_volume')) {
      context.handle(
        _isVolumeMeta,
        isVolume.isAcceptableOrUnknown(data['is_volume']!, _isVolumeMeta),
      );
    }
    if (data.containsKey('base_url')) {
      context.handle(
        _baseUrlMeta,
        baseUrl.isAcceptableOrUnknown(data['base_url']!, _baseUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_baseUrlMeta);
    }
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('index')) {
      context.handle(
        _indexMeta,
        index.isAcceptableOrUnknown(data['index']!, _indexMeta),
      );
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('is_vip')) {
      context.handle(
        _isVipMeta,
        isVip.isAcceptableOrUnknown(data['is_vip']!, _isVipMeta),
      );
    }
    if (data.containsKey('is_pay')) {
      context.handle(
        _isPayMeta,
        isPay.isAcceptableOrUnknown(data['is_pay']!, _isPayMeta),
      );
    }
    if (data.containsKey('resource_url')) {
      context.handle(
        _resourceUrlMeta,
        resourceUrl.isAcceptableOrUnknown(
          data['resource_url']!,
          _resourceUrlMeta,
        ),
      );
    }
    if (data.containsKey('tag')) {
      context.handle(
        _tagMeta,
        tag.isAcceptableOrUnknown(data['tag']!, _tagMeta),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('start')) {
      context.handle(
        _startMeta,
        start.isAcceptableOrUnknown(data['start']!, _startMeta),
      );
    }
    if (data.containsKey('end')) {
      context.handle(
        _endMeta,
        end.isAcceptableOrUnknown(data['end']!, _endMeta),
      );
    }
    if (data.containsKey('start_fragment_id')) {
      context.handle(
        _startFragmentIdMeta,
        startFragmentId.isAcceptableOrUnknown(
          data['start_fragment_id']!,
          _startFragmentIdMeta,
        ),
      );
    }
    if (data.containsKey('end_fragment_id')) {
      context.handle(
        _endFragmentIdMeta,
        endFragmentId.isAcceptableOrUnknown(
          data['end_fragment_id']!,
          _endFragmentIdMeta,
        ),
      );
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('image_urls')) {
      context.handle(
        _imageUrlsMeta,
        imageUrls.isAcceptableOrUnknown(data['image_urls']!, _imageUrlsMeta),
      );
    }
    if (data.containsKey('is_fallback')) {
      context.handle(
        _isFallbackMeta,
        isFallback.isAcceptableOrUnknown(data['is_fallback']!, _isFallbackMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {url, bookUrl};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {bookUrl, index},
  ];
  @override
  BookChapterData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookChapterData(
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      isVolume: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_volume'],
      )!,
      baseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_url'],
      )!,
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      index: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}index'],
      )!,
      isVip: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_vip'],
      )!,
      isPay: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pay'],
      )!,
      resourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resource_url'],
      ),
      tag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}tag'],
      ),
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      start: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start'],
      ),
      end: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end'],
      ),
      startFragmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}start_fragment_id'],
      ),
      endFragmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}end_fragment_id'],
      ),
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      imageUrls: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_urls'],
      ),
      isFallback: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_fallback'],
      )!,
    );
  }

  @override
  $ChaptersTable createAlias(String alias) {
    return $ChaptersTable(attachedDatabase, alias);
  }
}

class BookChapterData extends DataClass implements Insertable<BookChapterData> {
  final String url;
  final String title;
  final bool isVolume;
  final String baseUrl;
  final String bookUrl;
  final int index;
  final bool isVip;
  final bool isPay;
  final String? resourceUrl;
  final String? tag;
  final String? wordCount;
  final int? start;
  final int? end;
  final String? startFragmentId;
  final String? endFragmentId;
  final int level;
  final String? parentId;
  final String? variable;
  final String? imageUrls;
  final bool isFallback;
  const BookChapterData({
    required this.url,
    required this.title,
    required this.isVolume,
    required this.baseUrl,
    required this.bookUrl,
    required this.index,
    required this.isVip,
    required this.isPay,
    this.resourceUrl,
    this.tag,
    this.wordCount,
    this.start,
    this.end,
    this.startFragmentId,
    this.endFragmentId,
    required this.level,
    this.parentId,
    this.variable,
    this.imageUrls,
    required this.isFallback,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['url'] = Variable<String>(url);
    map['title'] = Variable<String>(title);
    map['is_volume'] = Variable<bool>(isVolume);
    map['base_url'] = Variable<String>(baseUrl);
    map['book_url'] = Variable<String>(bookUrl);
    map['index'] = Variable<int>(index);
    map['is_vip'] = Variable<bool>(isVip);
    map['is_pay'] = Variable<bool>(isPay);
    if (!nullToAbsent || resourceUrl != null) {
      map['resource_url'] = Variable<String>(resourceUrl);
    }
    if (!nullToAbsent || tag != null) {
      map['tag'] = Variable<String>(tag);
    }
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    if (!nullToAbsent || start != null) {
      map['start'] = Variable<int>(start);
    }
    if (!nullToAbsent || end != null) {
      map['end'] = Variable<int>(end);
    }
    if (!nullToAbsent || startFragmentId != null) {
      map['start_fragment_id'] = Variable<String>(startFragmentId);
    }
    if (!nullToAbsent || endFragmentId != null) {
      map['end_fragment_id'] = Variable<String>(endFragmentId);
    }
    map['level'] = Variable<int>(level);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || imageUrls != null) {
      map['image_urls'] = Variable<String>(imageUrls);
    }
    map['is_fallback'] = Variable<bool>(isFallback);
    return map;
  }

  ChaptersCompanion toCompanion(bool nullToAbsent) {
    return ChaptersCompanion(
      url: Value(url),
      title: Value(title),
      isVolume: Value(isVolume),
      baseUrl: Value(baseUrl),
      bookUrl: Value(bookUrl),
      index: Value(index),
      isVip: Value(isVip),
      isPay: Value(isPay),
      resourceUrl: resourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(resourceUrl),
      tag: tag == null && nullToAbsent ? const Value.absent() : Value(tag),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      start: start == null && nullToAbsent
          ? const Value.absent()
          : Value(start),
      end: end == null && nullToAbsent ? const Value.absent() : Value(end),
      startFragmentId: startFragmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(startFragmentId),
      endFragmentId: endFragmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(endFragmentId),
      level: Value(level),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      imageUrls: imageUrls == null && nullToAbsent
          ? const Value.absent()
          : Value(imageUrls),
      isFallback: Value(isFallback),
    );
  }

  factory BookChapterData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookChapterData(
      url: serializer.fromJson<String>(json['url']),
      title: serializer.fromJson<String>(json['title']),
      isVolume: serializer.fromJson<bool>(json['isVolume']),
      baseUrl: serializer.fromJson<String>(json['baseUrl']),
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      index: serializer.fromJson<int>(json['index']),
      isVip: serializer.fromJson<bool>(json['isVip']),
      isPay: serializer.fromJson<bool>(json['isPay']),
      resourceUrl: serializer.fromJson<String?>(json['resourceUrl']),
      tag: serializer.fromJson<String?>(json['tag']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      start: serializer.fromJson<int?>(json['start']),
      end: serializer.fromJson<int?>(json['end']),
      startFragmentId: serializer.fromJson<String?>(json['startFragmentId']),
      endFragmentId: serializer.fromJson<String?>(json['endFragmentId']),
      level: serializer.fromJson<int>(json['level']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      variable: serializer.fromJson<String?>(json['variable']),
      imageUrls: serializer.fromJson<String?>(json['imageUrls']),
      isFallback: serializer.fromJson<bool>(json['isFallback']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'url': serializer.toJson<String>(url),
      'title': serializer.toJson<String>(title),
      'isVolume': serializer.toJson<bool>(isVolume),
      'baseUrl': serializer.toJson<String>(baseUrl),
      'bookUrl': serializer.toJson<String>(bookUrl),
      'index': serializer.toJson<int>(index),
      'isVip': serializer.toJson<bool>(isVip),
      'isPay': serializer.toJson<bool>(isPay),
      'resourceUrl': serializer.toJson<String?>(resourceUrl),
      'tag': serializer.toJson<String?>(tag),
      'wordCount': serializer.toJson<String?>(wordCount),
      'start': serializer.toJson<int?>(start),
      'end': serializer.toJson<int?>(end),
      'startFragmentId': serializer.toJson<String?>(startFragmentId),
      'endFragmentId': serializer.toJson<String?>(endFragmentId),
      'level': serializer.toJson<int>(level),
      'parentId': serializer.toJson<String?>(parentId),
      'variable': serializer.toJson<String?>(variable),
      'imageUrls': serializer.toJson<String?>(imageUrls),
      'isFallback': serializer.toJson<bool>(isFallback),
    };
  }

  BookChapterData copyWith({
    String? url,
    String? title,
    bool? isVolume,
    String? baseUrl,
    String? bookUrl,
    int? index,
    bool? isVip,
    bool? isPay,
    Value<String?> resourceUrl = const Value.absent(),
    Value<String?> tag = const Value.absent(),
    Value<String?> wordCount = const Value.absent(),
    Value<int?> start = const Value.absent(),
    Value<int?> end = const Value.absent(),
    Value<String?> startFragmentId = const Value.absent(),
    Value<String?> endFragmentId = const Value.absent(),
    int? level,
    Value<String?> parentId = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    Value<String?> imageUrls = const Value.absent(),
    bool? isFallback,
  }) => BookChapterData(
    url: url ?? this.url,
    title: title ?? this.title,
    isVolume: isVolume ?? this.isVolume,
    baseUrl: baseUrl ?? this.baseUrl,
    bookUrl: bookUrl ?? this.bookUrl,
    index: index ?? this.index,
    isVip: isVip ?? this.isVip,
    isPay: isPay ?? this.isPay,
    resourceUrl: resourceUrl.present ? resourceUrl.value : this.resourceUrl,
    tag: tag.present ? tag.value : this.tag,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    start: start.present ? start.value : this.start,
    end: end.present ? end.value : this.end,
    startFragmentId: startFragmentId.present
        ? startFragmentId.value
        : this.startFragmentId,
    endFragmentId: endFragmentId.present
        ? endFragmentId.value
        : this.endFragmentId,
    level: level ?? this.level,
    parentId: parentId.present ? parentId.value : this.parentId,
    variable: variable.present ? variable.value : this.variable,
    imageUrls: imageUrls.present ? imageUrls.value : this.imageUrls,
    isFallback: isFallback ?? this.isFallback,
  );
  BookChapterData copyWithCompanion(ChaptersCompanion data) {
    return BookChapterData(
      url: data.url.present ? data.url.value : this.url,
      title: data.title.present ? data.title.value : this.title,
      isVolume: data.isVolume.present ? data.isVolume.value : this.isVolume,
      baseUrl: data.baseUrl.present ? data.baseUrl.value : this.baseUrl,
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      index: data.index.present ? data.index.value : this.index,
      isVip: data.isVip.present ? data.isVip.value : this.isVip,
      isPay: data.isPay.present ? data.isPay.value : this.isPay,
      resourceUrl: data.resourceUrl.present
          ? data.resourceUrl.value
          : this.resourceUrl,
      tag: data.tag.present ? data.tag.value : this.tag,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      start: data.start.present ? data.start.value : this.start,
      end: data.end.present ? data.end.value : this.end,
      startFragmentId: data.startFragmentId.present
          ? data.startFragmentId.value
          : this.startFragmentId,
      endFragmentId: data.endFragmentId.present
          ? data.endFragmentId.value
          : this.endFragmentId,
      level: data.level.present ? data.level.value : this.level,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      variable: data.variable.present ? data.variable.value : this.variable,
      imageUrls: data.imageUrls.present ? data.imageUrls.value : this.imageUrls,
      isFallback: data.isFallback.present
          ? data.isFallback.value
          : this.isFallback,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookChapterData(')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('isVolume: $isVolume, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('index: $index, ')
          ..write('isVip: $isVip, ')
          ..write('isPay: $isPay, ')
          ..write('resourceUrl: $resourceUrl, ')
          ..write('tag: $tag, ')
          ..write('wordCount: $wordCount, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('startFragmentId: $startFragmentId, ')
          ..write('endFragmentId: $endFragmentId, ')
          ..write('level: $level, ')
          ..write('parentId: $parentId, ')
          ..write('variable: $variable, ')
          ..write('imageUrls: $imageUrls, ')
          ..write('isFallback: $isFallback')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    url,
    title,
    isVolume,
    baseUrl,
    bookUrl,
    index,
    isVip,
    isPay,
    resourceUrl,
    tag,
    wordCount,
    start,
    end,
    startFragmentId,
    endFragmentId,
    level,
    parentId,
    variable,
    imageUrls,
    isFallback,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookChapterData &&
          other.url == this.url &&
          other.title == this.title &&
          other.isVolume == this.isVolume &&
          other.baseUrl == this.baseUrl &&
          other.bookUrl == this.bookUrl &&
          other.index == this.index &&
          other.isVip == this.isVip &&
          other.isPay == this.isPay &&
          other.resourceUrl == this.resourceUrl &&
          other.tag == this.tag &&
          other.wordCount == this.wordCount &&
          other.start == this.start &&
          other.end == this.end &&
          other.startFragmentId == this.startFragmentId &&
          other.endFragmentId == this.endFragmentId &&
          other.level == this.level &&
          other.parentId == this.parentId &&
          other.variable == this.variable &&
          other.imageUrls == this.imageUrls &&
          other.isFallback == this.isFallback);
}

class ChaptersCompanion extends UpdateCompanion<BookChapterData> {
  final Value<String> url;
  final Value<String> title;
  final Value<bool> isVolume;
  final Value<String> baseUrl;
  final Value<String> bookUrl;
  final Value<int> index;
  final Value<bool> isVip;
  final Value<bool> isPay;
  final Value<String?> resourceUrl;
  final Value<String?> tag;
  final Value<String?> wordCount;
  final Value<int?> start;
  final Value<int?> end;
  final Value<String?> startFragmentId;
  final Value<String?> endFragmentId;
  final Value<int> level;
  final Value<String?> parentId;
  final Value<String?> variable;
  final Value<String?> imageUrls;
  final Value<bool> isFallback;
  final Value<int> rowid;
  const ChaptersCompanion({
    this.url = const Value.absent(),
    this.title = const Value.absent(),
    this.isVolume = const Value.absent(),
    this.baseUrl = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.index = const Value.absent(),
    this.isVip = const Value.absent(),
    this.isPay = const Value.absent(),
    this.resourceUrl = const Value.absent(),
    this.tag = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.startFragmentId = const Value.absent(),
    this.endFragmentId = const Value.absent(),
    this.level = const Value.absent(),
    this.parentId = const Value.absent(),
    this.variable = const Value.absent(),
    this.imageUrls = const Value.absent(),
    this.isFallback = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ChaptersCompanion.insert({
    required String url,
    required String title,
    this.isVolume = const Value.absent(),
    required String baseUrl,
    required String bookUrl,
    required int index,
    this.isVip = const Value.absent(),
    this.isPay = const Value.absent(),
    this.resourceUrl = const Value.absent(),
    this.tag = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.start = const Value.absent(),
    this.end = const Value.absent(),
    this.startFragmentId = const Value.absent(),
    this.endFragmentId = const Value.absent(),
    this.level = const Value.absent(),
    this.parentId = const Value.absent(),
    this.variable = const Value.absent(),
    this.imageUrls = const Value.absent(),
    this.isFallback = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : url = Value(url),
       title = Value(title),
       baseUrl = Value(baseUrl),
       bookUrl = Value(bookUrl),
       index = Value(index);
  static Insertable<BookChapterData> custom({
    Expression<String>? url,
    Expression<String>? title,
    Expression<bool>? isVolume,
    Expression<String>? baseUrl,
    Expression<String>? bookUrl,
    Expression<int>? index,
    Expression<bool>? isVip,
    Expression<bool>? isPay,
    Expression<String>? resourceUrl,
    Expression<String>? tag,
    Expression<String>? wordCount,
    Expression<int>? start,
    Expression<int>? end,
    Expression<String>? startFragmentId,
    Expression<String>? endFragmentId,
    Expression<int>? level,
    Expression<String>? parentId,
    Expression<String>? variable,
    Expression<String>? imageUrls,
    Expression<bool>? isFallback,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (url != null) 'url': url,
      if (title != null) 'title': title,
      if (isVolume != null) 'is_volume': isVolume,
      if (baseUrl != null) 'base_url': baseUrl,
      if (bookUrl != null) 'book_url': bookUrl,
      if (index != null) 'index': index,
      if (isVip != null) 'is_vip': isVip,
      if (isPay != null) 'is_pay': isPay,
      if (resourceUrl != null) 'resource_url': resourceUrl,
      if (tag != null) 'tag': tag,
      if (wordCount != null) 'word_count': wordCount,
      if (start != null) 'start': start,
      if (end != null) 'end': end,
      if (startFragmentId != null) 'start_fragment_id': startFragmentId,
      if (endFragmentId != null) 'end_fragment_id': endFragmentId,
      if (level != null) 'level': level,
      if (parentId != null) 'parent_id': parentId,
      if (variable != null) 'variable': variable,
      if (imageUrls != null) 'image_urls': imageUrls,
      if (isFallback != null) 'is_fallback': isFallback,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ChaptersCompanion copyWith({
    Value<String>? url,
    Value<String>? title,
    Value<bool>? isVolume,
    Value<String>? baseUrl,
    Value<String>? bookUrl,
    Value<int>? index,
    Value<bool>? isVip,
    Value<bool>? isPay,
    Value<String?>? resourceUrl,
    Value<String?>? tag,
    Value<String?>? wordCount,
    Value<int?>? start,
    Value<int?>? end,
    Value<String?>? startFragmentId,
    Value<String?>? endFragmentId,
    Value<int>? level,
    Value<String?>? parentId,
    Value<String?>? variable,
    Value<String?>? imageUrls,
    Value<bool>? isFallback,
    Value<int>? rowid,
  }) {
    return ChaptersCompanion(
      url: url ?? this.url,
      title: title ?? this.title,
      isVolume: isVolume ?? this.isVolume,
      baseUrl: baseUrl ?? this.baseUrl,
      bookUrl: bookUrl ?? this.bookUrl,
      index: index ?? this.index,
      isVip: isVip ?? this.isVip,
      isPay: isPay ?? this.isPay,
      resourceUrl: resourceUrl ?? this.resourceUrl,
      tag: tag ?? this.tag,
      wordCount: wordCount ?? this.wordCount,
      start: start ?? this.start,
      end: end ?? this.end,
      startFragmentId: startFragmentId ?? this.startFragmentId,
      endFragmentId: endFragmentId ?? this.endFragmentId,
      level: level ?? this.level,
      parentId: parentId ?? this.parentId,
      variable: variable ?? this.variable,
      imageUrls: imageUrls ?? this.imageUrls,
      isFallback: isFallback ?? this.isFallback,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (isVolume.present) {
      map['is_volume'] = Variable<bool>(isVolume.value);
    }
    if (baseUrl.present) {
      map['base_url'] = Variable<String>(baseUrl.value);
    }
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (isVip.present) {
      map['is_vip'] = Variable<bool>(isVip.value);
    }
    if (isPay.present) {
      map['is_pay'] = Variable<bool>(isPay.value);
    }
    if (resourceUrl.present) {
      map['resource_url'] = Variable<String>(resourceUrl.value);
    }
    if (tag.present) {
      map['tag'] = Variable<String>(tag.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (start.present) {
      map['start'] = Variable<int>(start.value);
    }
    if (end.present) {
      map['end'] = Variable<int>(end.value);
    }
    if (startFragmentId.present) {
      map['start_fragment_id'] = Variable<String>(startFragmentId.value);
    }
    if (endFragmentId.present) {
      map['end_fragment_id'] = Variable<String>(endFragmentId.value);
    }
    if (level.present) {
      map['level'] = Variable<int>(level.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (imageUrls.present) {
      map['image_urls'] = Variable<String>(imageUrls.value);
    }
    if (isFallback.present) {
      map['is_fallback'] = Variable<bool>(isFallback.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChaptersCompanion(')
          ..write('url: $url, ')
          ..write('title: $title, ')
          ..write('isVolume: $isVolume, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('index: $index, ')
          ..write('isVip: $isVip, ')
          ..write('isPay: $isPay, ')
          ..write('resourceUrl: $resourceUrl, ')
          ..write('tag: $tag, ')
          ..write('wordCount: $wordCount, ')
          ..write('start: $start, ')
          ..write('end: $end, ')
          ..write('startFragmentId: $startFragmentId, ')
          ..write('endFragmentId: $endFragmentId, ')
          ..write('level: $level, ')
          ..write('parentId: $parentId, ')
          ..write('variable: $variable, ')
          ..write('imageUrls: $imageUrls, ')
          ..write('isFallback: $isFallback, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SearchBooksTable extends SearchBooks
    with TableInfo<$SearchBooksTable, SearchBookData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SearchBooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _originNameMeta = const VerificationMeta(
    'originName',
  );
  @override
  late final GeneratedColumn<String> originName = GeneratedColumn<String>(
    'origin_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverUrlMeta = const VerificationMeta(
    'coverUrl',
  );
  @override
  late final GeneratedColumn<String> coverUrl = GeneratedColumn<String>(
    'cover_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _introMeta = const VerificationMeta('intro');
  @override
  late final GeneratedColumn<String> intro = GeneratedColumn<String>(
    'intro',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<int> type = GeneratedColumn<int>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latestChapterTitleMeta =
      const VerificationMeta('latestChapterTitle');
  @override
  late final GeneratedColumn<String> latestChapterTitle =
      GeneratedColumn<String>(
        'latest_chapter_title',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _tocUrlMeta = const VerificationMeta('tocUrl');
  @override
  late final GeneratedColumn<int> tocUrl = GeneratedColumn<int>(
    'toc_url',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _wordCountMeta = const VerificationMeta(
    'wordCount',
  );
  @override
  late final GeneratedColumn<String> wordCount = GeneratedColumn<String>(
    'word_count',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originOrderMeta = const VerificationMeta(
    'originOrder',
  );
  @override
  late final GeneratedColumn<int> originOrder = GeneratedColumn<int>(
    'origin_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookUrl,
    origin,
    originName,
    name,
    author,
    kind,
    coverUrl,
    intro,
    type,
    latestChapterTitle,
    tocUrl,
    time,
    wordCount,
    originOrder,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'search_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchBookData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('origin_name')) {
      context.handle(
        _originNameMeta,
        originName.isAcceptableOrUnknown(data['origin_name']!, _originNameMeta),
      );
    } else if (isInserting) {
      context.missing(_originNameMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('cover_url')) {
      context.handle(
        _coverUrlMeta,
        coverUrl.isAcceptableOrUnknown(data['cover_url']!, _coverUrlMeta),
      );
    }
    if (data.containsKey('intro')) {
      context.handle(
        _introMeta,
        intro.isAcceptableOrUnknown(data['intro']!, _introMeta),
      );
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    }
    if (data.containsKey('latest_chapter_title')) {
      context.handle(
        _latestChapterTitleMeta,
        latestChapterTitle.isAcceptableOrUnknown(
          data['latest_chapter_title']!,
          _latestChapterTitleMeta,
        ),
      );
    }
    if (data.containsKey('toc_url')) {
      context.handle(
        _tocUrlMeta,
        tocUrl.isAcceptableOrUnknown(data['toc_url']!, _tocUrlMeta),
      );
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('word_count')) {
      context.handle(
        _wordCountMeta,
        wordCount.isAcceptableOrUnknown(data['word_count']!, _wordCountMeta),
      );
    }
    if (data.containsKey('origin_order')) {
      context.handle(
        _originOrderMeta,
        originOrder.isAcceptableOrUnknown(
          data['origin_order']!,
          _originOrderMeta,
        ),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl, origin};
  @override
  SearchBookData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchBookData(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      originName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_name'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      coverUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_url'],
      ),
      intro: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}intro'],
      ),
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}type'],
      )!,
      latestChapterTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}latest_chapter_title'],
      ),
      tocUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}toc_url'],
      )!,
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      wordCount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word_count'],
      ),
      originOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}origin_order'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $SearchBooksTable createAlias(String alias) {
    return $SearchBooksTable(attachedDatabase, alias);
  }
}

class SearchBookData extends DataClass implements Insertable<SearchBookData> {
  final String bookUrl;
  final String origin;
  final String originName;
  final String name;
  final String author;
  final String? kind;
  final String? coverUrl;
  final String? intro;
  final int type;
  final String? latestChapterTitle;
  final int tocUrl;
  final int time;
  final String? wordCount;
  final int originOrder;
  final String? variable;
  const SearchBookData({
    required this.bookUrl,
    required this.origin,
    required this.originName,
    required this.name,
    required this.author,
    this.kind,
    this.coverUrl,
    this.intro,
    required this.type,
    this.latestChapterTitle,
    required this.tocUrl,
    required this.time,
    this.wordCount,
    required this.originOrder,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['origin'] = Variable<String>(origin);
    map['origin_name'] = Variable<String>(originName);
    map['name'] = Variable<String>(name);
    map['author'] = Variable<String>(author);
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    if (!nullToAbsent || coverUrl != null) {
      map['cover_url'] = Variable<String>(coverUrl);
    }
    if (!nullToAbsent || intro != null) {
      map['intro'] = Variable<String>(intro);
    }
    map['type'] = Variable<int>(type);
    if (!nullToAbsent || latestChapterTitle != null) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle);
    }
    map['toc_url'] = Variable<int>(tocUrl);
    map['time'] = Variable<int>(time);
    if (!nullToAbsent || wordCount != null) {
      map['word_count'] = Variable<String>(wordCount);
    }
    map['origin_order'] = Variable<int>(originOrder);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  SearchBooksCompanion toCompanion(bool nullToAbsent) {
    return SearchBooksCompanion(
      bookUrl: Value(bookUrl),
      origin: Value(origin),
      originName: Value(originName),
      name: Value(name),
      author: Value(author),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      coverUrl: coverUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(coverUrl),
      intro: intro == null && nullToAbsent
          ? const Value.absent()
          : Value(intro),
      type: Value(type),
      latestChapterTitle: latestChapterTitle == null && nullToAbsent
          ? const Value.absent()
          : Value(latestChapterTitle),
      tocUrl: Value(tocUrl),
      time: Value(time),
      wordCount: wordCount == null && nullToAbsent
          ? const Value.absent()
          : Value(wordCount),
      originOrder: Value(originOrder),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory SearchBookData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchBookData(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      origin: serializer.fromJson<String>(json['origin']),
      originName: serializer.fromJson<String>(json['originName']),
      name: serializer.fromJson<String>(json['name']),
      author: serializer.fromJson<String>(json['author']),
      kind: serializer.fromJson<String?>(json['kind']),
      coverUrl: serializer.fromJson<String?>(json['coverUrl']),
      intro: serializer.fromJson<String?>(json['intro']),
      type: serializer.fromJson<int>(json['type']),
      latestChapterTitle: serializer.fromJson<String?>(
        json['latestChapterTitle'],
      ),
      tocUrl: serializer.fromJson<int>(json['tocUrl']),
      time: serializer.fromJson<int>(json['time']),
      wordCount: serializer.fromJson<String?>(json['wordCount']),
      originOrder: serializer.fromJson<int>(json['originOrder']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'origin': serializer.toJson<String>(origin),
      'originName': serializer.toJson<String>(originName),
      'name': serializer.toJson<String>(name),
      'author': serializer.toJson<String>(author),
      'kind': serializer.toJson<String?>(kind),
      'coverUrl': serializer.toJson<String?>(coverUrl),
      'intro': serializer.toJson<String?>(intro),
      'type': serializer.toJson<int>(type),
      'latestChapterTitle': serializer.toJson<String?>(latestChapterTitle),
      'tocUrl': serializer.toJson<int>(tocUrl),
      'time': serializer.toJson<int>(time),
      'wordCount': serializer.toJson<String?>(wordCount),
      'originOrder': serializer.toJson<int>(originOrder),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  SearchBookData copyWith({
    String? bookUrl,
    String? origin,
    String? originName,
    String? name,
    String? author,
    Value<String?> kind = const Value.absent(),
    Value<String?> coverUrl = const Value.absent(),
    Value<String?> intro = const Value.absent(),
    int? type,
    Value<String?> latestChapterTitle = const Value.absent(),
    int? tocUrl,
    int? time,
    Value<String?> wordCount = const Value.absent(),
    int? originOrder,
    Value<String?> variable = const Value.absent(),
  }) => SearchBookData(
    bookUrl: bookUrl ?? this.bookUrl,
    origin: origin ?? this.origin,
    originName: originName ?? this.originName,
    name: name ?? this.name,
    author: author ?? this.author,
    kind: kind.present ? kind.value : this.kind,
    coverUrl: coverUrl.present ? coverUrl.value : this.coverUrl,
    intro: intro.present ? intro.value : this.intro,
    type: type ?? this.type,
    latestChapterTitle: latestChapterTitle.present
        ? latestChapterTitle.value
        : this.latestChapterTitle,
    tocUrl: tocUrl ?? this.tocUrl,
    time: time ?? this.time,
    wordCount: wordCount.present ? wordCount.value : this.wordCount,
    originOrder: originOrder ?? this.originOrder,
    variable: variable.present ? variable.value : this.variable,
  );
  SearchBookData copyWithCompanion(SearchBooksCompanion data) {
    return SearchBookData(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      origin: data.origin.present ? data.origin.value : this.origin,
      originName: data.originName.present
          ? data.originName.value
          : this.originName,
      name: data.name.present ? data.name.value : this.name,
      author: data.author.present ? data.author.value : this.author,
      kind: data.kind.present ? data.kind.value : this.kind,
      coverUrl: data.coverUrl.present ? data.coverUrl.value : this.coverUrl,
      intro: data.intro.present ? data.intro.value : this.intro,
      type: data.type.present ? data.type.value : this.type,
      latestChapterTitle: data.latestChapterTitle.present
          ? data.latestChapterTitle.value
          : this.latestChapterTitle,
      tocUrl: data.tocUrl.present ? data.tocUrl.value : this.tocUrl,
      time: data.time.present ? data.time.value : this.time,
      wordCount: data.wordCount.present ? data.wordCount.value : this.wordCount,
      originOrder: data.originOrder.present
          ? data.originOrder.value
          : this.originOrder,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchBookData(')
          ..write('bookUrl: $bookUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('intro: $intro, ')
          ..write('type: $type, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('time: $time, ')
          ..write('wordCount: $wordCount, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    bookUrl,
    origin,
    originName,
    name,
    author,
    kind,
    coverUrl,
    intro,
    type,
    latestChapterTitle,
    tocUrl,
    time,
    wordCount,
    originOrder,
    variable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchBookData &&
          other.bookUrl == this.bookUrl &&
          other.origin == this.origin &&
          other.originName == this.originName &&
          other.name == this.name &&
          other.author == this.author &&
          other.kind == this.kind &&
          other.coverUrl == this.coverUrl &&
          other.intro == this.intro &&
          other.type == this.type &&
          other.latestChapterTitle == this.latestChapterTitle &&
          other.tocUrl == this.tocUrl &&
          other.time == this.time &&
          other.wordCount == this.wordCount &&
          other.originOrder == this.originOrder &&
          other.variable == this.variable);
}

class SearchBooksCompanion extends UpdateCompanion<SearchBookData> {
  final Value<String> bookUrl;
  final Value<String> origin;
  final Value<String> originName;
  final Value<String> name;
  final Value<String> author;
  final Value<String?> kind;
  final Value<String?> coverUrl;
  final Value<String?> intro;
  final Value<int> type;
  final Value<String?> latestChapterTitle;
  final Value<int> tocUrl;
  final Value<int> time;
  final Value<String?> wordCount;
  final Value<int> originOrder;
  final Value<String?> variable;
  final Value<int> rowid;
  const SearchBooksCompanion({
    this.bookUrl = const Value.absent(),
    this.origin = const Value.absent(),
    this.originName = const Value.absent(),
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.type = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.time = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SearchBooksCompanion.insert({
    required String bookUrl,
    required String origin,
    required String originName,
    this.name = const Value.absent(),
    this.author = const Value.absent(),
    this.kind = const Value.absent(),
    this.coverUrl = const Value.absent(),
    this.intro = const Value.absent(),
    this.type = const Value.absent(),
    this.latestChapterTitle = const Value.absent(),
    this.tocUrl = const Value.absent(),
    this.time = const Value.absent(),
    this.wordCount = const Value.absent(),
    this.originOrder = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookUrl = Value(bookUrl),
       origin = Value(origin),
       originName = Value(originName);
  static Insertable<SearchBookData> custom({
    Expression<String>? bookUrl,
    Expression<String>? origin,
    Expression<String>? originName,
    Expression<String>? name,
    Expression<String>? author,
    Expression<String>? kind,
    Expression<String>? coverUrl,
    Expression<String>? intro,
    Expression<int>? type,
    Expression<String>? latestChapterTitle,
    Expression<int>? tocUrl,
    Expression<int>? time,
    Expression<String>? wordCount,
    Expression<int>? originOrder,
    Expression<String>? variable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (origin != null) 'origin': origin,
      if (originName != null) 'origin_name': originName,
      if (name != null) 'name': name,
      if (author != null) 'author': author,
      if (kind != null) 'kind': kind,
      if (coverUrl != null) 'cover_url': coverUrl,
      if (intro != null) 'intro': intro,
      if (type != null) 'type': type,
      if (latestChapterTitle != null)
        'latest_chapter_title': latestChapterTitle,
      if (tocUrl != null) 'toc_url': tocUrl,
      if (time != null) 'time': time,
      if (wordCount != null) 'word_count': wordCount,
      if (originOrder != null) 'origin_order': originOrder,
      if (variable != null) 'variable': variable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SearchBooksCompanion copyWith({
    Value<String>? bookUrl,
    Value<String>? origin,
    Value<String>? originName,
    Value<String>? name,
    Value<String>? author,
    Value<String?>? kind,
    Value<String?>? coverUrl,
    Value<String?>? intro,
    Value<int>? type,
    Value<String?>? latestChapterTitle,
    Value<int>? tocUrl,
    Value<int>? time,
    Value<String?>? wordCount,
    Value<int>? originOrder,
    Value<String?>? variable,
    Value<int>? rowid,
  }) {
    return SearchBooksCompanion(
      bookUrl: bookUrl ?? this.bookUrl,
      origin: origin ?? this.origin,
      originName: originName ?? this.originName,
      name: name ?? this.name,
      author: author ?? this.author,
      kind: kind ?? this.kind,
      coverUrl: coverUrl ?? this.coverUrl,
      intro: intro ?? this.intro,
      type: type ?? this.type,
      latestChapterTitle: latestChapterTitle ?? this.latestChapterTitle,
      tocUrl: tocUrl ?? this.tocUrl,
      time: time ?? this.time,
      wordCount: wordCount ?? this.wordCount,
      originOrder: originOrder ?? this.originOrder,
      variable: variable ?? this.variable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (originName.present) {
      map['origin_name'] = Variable<String>(originName.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (coverUrl.present) {
      map['cover_url'] = Variable<String>(coverUrl.value);
    }
    if (intro.present) {
      map['intro'] = Variable<String>(intro.value);
    }
    if (type.present) {
      map['type'] = Variable<int>(type.value);
    }
    if (latestChapterTitle.present) {
      map['latest_chapter_title'] = Variable<String>(latestChapterTitle.value);
    }
    if (tocUrl.present) {
      map['toc_url'] = Variable<int>(tocUrl.value);
    }
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (wordCount.present) {
      map['word_count'] = Variable<String>(wordCount.value);
    }
    if (originOrder.present) {
      map['origin_order'] = Variable<int>(originOrder.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SearchBooksCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('origin: $origin, ')
          ..write('originName: $originName, ')
          ..write('name: $name, ')
          ..write('author: $author, ')
          ..write('kind: $kind, ')
          ..write('coverUrl: $coverUrl, ')
          ..write('intro: $intro, ')
          ..write('type: $type, ')
          ..write('latestChapterTitle: $latestChapterTitle, ')
          ..write('tocUrl: $tocUrl, ')
          ..write('time: $time, ')
          ..write('wordCount: $wordCount, ')
          ..write('originOrder: $originOrder, ')
          ..write('variable: $variable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SearchKeywordsTable extends SearchKeywords
    with TableInfo<$SearchKeywordsTable, SearchKeyword> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SearchKeywordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _wordMeta = const VerificationMeta('word');
  @override
  late final GeneratedColumn<String> word = GeneratedColumn<String>(
    'word',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _usageMeta = const VerificationMeta('usage');
  @override
  late final GeneratedColumn<int> usage = GeneratedColumn<int>(
    'usage',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastUseTimeMeta = const VerificationMeta(
    'lastUseTime',
  );
  @override
  late final GeneratedColumn<int> lastUseTime = GeneratedColumn<int>(
    'last_use_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isRegexMeta = const VerificationMeta(
    'isRegex',
  );
  @override
  late final GeneratedColumn<bool> isRegex = GeneratedColumn<bool>(
    'is_regex',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_regex" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, word, usage, lastUseTime, isRegex];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'search_keywords';
  @override
  VerificationContext validateIntegrity(
    Insertable<SearchKeyword> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('word')) {
      context.handle(
        _wordMeta,
        word.isAcceptableOrUnknown(data['word']!, _wordMeta),
      );
    }
    if (data.containsKey('usage')) {
      context.handle(
        _usageMeta,
        usage.isAcceptableOrUnknown(data['usage']!, _usageMeta),
      );
    }
    if (data.containsKey('last_use_time')) {
      context.handle(
        _lastUseTimeMeta,
        lastUseTime.isAcceptableOrUnknown(
          data['last_use_time']!,
          _lastUseTimeMeta,
        ),
      );
    }
    if (data.containsKey('is_regex')) {
      context.handle(
        _isRegexMeta,
        isRegex.isAcceptableOrUnknown(data['is_regex']!, _isRegexMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SearchKeyword map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SearchKeyword(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      word: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}word'],
      )!,
      usage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}usage'],
      )!,
      lastUseTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_use_time'],
      )!,
      isRegex: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_regex'],
      )!,
    );
  }

  @override
  $SearchKeywordsTable createAlias(String alias) {
    return $SearchKeywordsTable(attachedDatabase, alias);
  }
}

class SearchKeyword extends DataClass implements Insertable<SearchKeyword> {
  final int id;
  final String word;
  final int usage;
  final int lastUseTime;
  final bool isRegex;
  const SearchKeyword({
    required this.id,
    required this.word,
    required this.usage,
    required this.lastUseTime,
    required this.isRegex,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['word'] = Variable<String>(word);
    map['usage'] = Variable<int>(usage);
    map['last_use_time'] = Variable<int>(lastUseTime);
    map['is_regex'] = Variable<bool>(isRegex);
    return map;
  }

  SearchKeywordsCompanion toCompanion(bool nullToAbsent) {
    return SearchKeywordsCompanion(
      id: Value(id),
      word: Value(word),
      usage: Value(usage),
      lastUseTime: Value(lastUseTime),
      isRegex: Value(isRegex),
    );
  }

  factory SearchKeyword.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SearchKeyword(
      id: serializer.fromJson<int>(json['id']),
      word: serializer.fromJson<String>(json['word']),
      usage: serializer.fromJson<int>(json['usage']),
      lastUseTime: serializer.fromJson<int>(json['lastUseTime']),
      isRegex: serializer.fromJson<bool>(json['isRegex']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'word': serializer.toJson<String>(word),
      'usage': serializer.toJson<int>(usage),
      'lastUseTime': serializer.toJson<int>(lastUseTime),
      'isRegex': serializer.toJson<bool>(isRegex),
    };
  }

  SearchKeyword copyWith({
    int? id,
    String? word,
    int? usage,
    int? lastUseTime,
    bool? isRegex,
  }) => SearchKeyword(
    id: id ?? this.id,
    word: word ?? this.word,
    usage: usage ?? this.usage,
    lastUseTime: lastUseTime ?? this.lastUseTime,
    isRegex: isRegex ?? this.isRegex,
  );
  SearchKeyword copyWithCompanion(SearchKeywordsCompanion data) {
    return SearchKeyword(
      id: data.id.present ? data.id.value : this.id,
      word: data.word.present ? data.word.value : this.word,
      usage: data.usage.present ? data.usage.value : this.usage,
      lastUseTime: data.lastUseTime.present
          ? data.lastUseTime.value
          : this.lastUseTime,
      isRegex: data.isRegex.present ? data.isRegex.value : this.isRegex,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SearchKeyword(')
          ..write('id: $id, ')
          ..write('word: $word, ')
          ..write('usage: $usage, ')
          ..write('lastUseTime: $lastUseTime, ')
          ..write('isRegex: $isRegex')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, word, usage, lastUseTime, isRegex);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SearchKeyword &&
          other.id == this.id &&
          other.word == this.word &&
          other.usage == this.usage &&
          other.lastUseTime == this.lastUseTime &&
          other.isRegex == this.isRegex);
}

class SearchKeywordsCompanion extends UpdateCompanion<SearchKeyword> {
  final Value<int> id;
  final Value<String> word;
  final Value<int> usage;
  final Value<int> lastUseTime;
  final Value<bool> isRegex;
  const SearchKeywordsCompanion({
    this.id = const Value.absent(),
    this.word = const Value.absent(),
    this.usage = const Value.absent(),
    this.lastUseTime = const Value.absent(),
    this.isRegex = const Value.absent(),
  });
  SearchKeywordsCompanion.insert({
    this.id = const Value.absent(),
    this.word = const Value.absent(),
    this.usage = const Value.absent(),
    this.lastUseTime = const Value.absent(),
    this.isRegex = const Value.absent(),
  });
  static Insertable<SearchKeyword> custom({
    Expression<int>? id,
    Expression<String>? word,
    Expression<int>? usage,
    Expression<int>? lastUseTime,
    Expression<bool>? isRegex,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (word != null) 'word': word,
      if (usage != null) 'usage': usage,
      if (lastUseTime != null) 'last_use_time': lastUseTime,
      if (isRegex != null) 'is_regex': isRegex,
    });
  }

  SearchKeywordsCompanion copyWith({
    Value<int>? id,
    Value<String>? word,
    Value<int>? usage,
    Value<int>? lastUseTime,
    Value<bool>? isRegex,
  }) {
    return SearchKeywordsCompanion(
      id: id ?? this.id,
      word: word ?? this.word,
      usage: usage ?? this.usage,
      lastUseTime: lastUseTime ?? this.lastUseTime,
      isRegex: isRegex ?? this.isRegex,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (word.present) {
      map['word'] = Variable<String>(word.value);
    }
    if (usage.present) {
      map['usage'] = Variable<int>(usage.value);
    }
    if (lastUseTime.present) {
      map['last_use_time'] = Variable<int>(lastUseTime.value);
    }
    if (isRegex.present) {
      map['is_regex'] = Variable<bool>(isRegex.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SearchKeywordsCompanion(')
          ..write('id: $id, ')
          ..write('word: $word, ')
          ..write('usage: $usage, ')
          ..write('lastUseTime: $lastUseTime, ')
          ..write('isRegex: $isRegex')
          ..write(')'))
        .toString();
  }
}

class $ReplaceRulesTable extends ReplaceRules
    with TableInfo<$ReplaceRulesTable, ReplaceRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReplaceRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
    'group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _patternMeta = const VerificationMeta(
    'pattern',
  );
  @override
  late final GeneratedColumn<String> pattern = GeneratedColumn<String>(
    'pattern',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _replacementMeta = const VerificationMeta(
    'replacement',
  );
  @override
  late final GeneratedColumn<String> replacement = GeneratedColumn<String>(
    'replacement',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isRegexMeta = const VerificationMeta(
    'isRegex',
  );
  @override
  late final GeneratedColumn<bool> isRegex = GeneratedColumn<bool>(
    'is_regex',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_regex" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ignoreCaseMeta = const VerificationMeta(
    'ignoreCase',
  );
  @override
  late final GeneratedColumn<bool> ignoreCase = GeneratedColumn<bool>(
    'ignore_case',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ignore_case" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _bookSourceUrlMeta = const VerificationMeta(
    'bookSourceUrl',
  );
  @override
  late final GeneratedColumn<String> bookSourceUrl = GeneratedColumn<String>(
    'book_source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scopeTitleMeta = const VerificationMeta(
    'scopeTitle',
  );
  @override
  late final GeneratedColumn<bool> scopeTitle = GeneratedColumn<bool>(
    'scope_title',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("scope_title" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _scopeContentMeta = const VerificationMeta(
    'scopeContent',
  );
  @override
  late final GeneratedColumn<bool> scopeContent = GeneratedColumn<bool>(
    'scope_content',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("scope_content" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _excludeScopeMeta = const VerificationMeta(
    'excludeScope',
  );
  @override
  late final GeneratedColumn<String> excludeScope = GeneratedColumn<String>(
    'exclude_scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeoutMillisecondMeta =
      const VerificationMeta('timeoutMillisecond');
  @override
  late final GeneratedColumn<int> timeoutMillisecond = GeneratedColumn<int>(
    'timeout_millisecond',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(3000),
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _scopeTypeMeta = const VerificationMeta(
    'scopeType',
  );
  @override
  late final GeneratedColumn<int> scopeType = GeneratedColumn<int>(
    'scope_type',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    isEnabled,
    name,
    group,
    pattern,
    replacement,
    isRegex,
    ignoreCase,
    bookSourceUrl,
    scope,
    scopeTitle,
    scopeContent,
    excludeScope,
    timeoutMillisecond,
    order,
    scopeType,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'replace_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReplaceRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    }
    if (data.containsKey('group')) {
      context.handle(
        _groupMeta,
        group.isAcceptableOrUnknown(data['group']!, _groupMeta),
      );
    }
    if (data.containsKey('pattern')) {
      context.handle(
        _patternMeta,
        pattern.isAcceptableOrUnknown(data['pattern']!, _patternMeta),
      );
    }
    if (data.containsKey('replacement')) {
      context.handle(
        _replacementMeta,
        replacement.isAcceptableOrUnknown(
          data['replacement']!,
          _replacementMeta,
        ),
      );
    }
    if (data.containsKey('is_regex')) {
      context.handle(
        _isRegexMeta,
        isRegex.isAcceptableOrUnknown(data['is_regex']!, _isRegexMeta),
      );
    }
    if (data.containsKey('ignore_case')) {
      context.handle(
        _ignoreCaseMeta,
        ignoreCase.isAcceptableOrUnknown(data['ignore_case']!, _ignoreCaseMeta),
      );
    }
    if (data.containsKey('book_source_url')) {
      context.handle(
        _bookSourceUrlMeta,
        bookSourceUrl.isAcceptableOrUnknown(
          data['book_source_url']!,
          _bookSourceUrlMeta,
        ),
      );
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('scope_title')) {
      context.handle(
        _scopeTitleMeta,
        scopeTitle.isAcceptableOrUnknown(data['scope_title']!, _scopeTitleMeta),
      );
    }
    if (data.containsKey('scope_content')) {
      context.handle(
        _scopeContentMeta,
        scopeContent.isAcceptableOrUnknown(
          data['scope_content']!,
          _scopeContentMeta,
        ),
      );
    }
    if (data.containsKey('exclude_scope')) {
      context.handle(
        _excludeScopeMeta,
        excludeScope.isAcceptableOrUnknown(
          data['exclude_scope']!,
          _excludeScopeMeta,
        ),
      );
    }
    if (data.containsKey('timeout_millisecond')) {
      context.handle(
        _timeoutMillisecondMeta,
        timeoutMillisecond.isAcceptableOrUnknown(
          data['timeout_millisecond']!,
          _timeoutMillisecondMeta,
        ),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    }
    if (data.containsKey('scope_type')) {
      context.handle(
        _scopeTypeMeta,
        scopeType.isAcceptableOrUnknown(data['scope_type']!, _scopeTypeMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReplaceRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReplaceRule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      group: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}group'],
      ),
      pattern: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pattern'],
      )!,
      replacement: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}replacement'],
      )!,
      isRegex: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_regex'],
      )!,
      ignoreCase: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ignore_case'],
      )!,
      bookSourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_source_url'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      ),
      scopeTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}scope_title'],
      )!,
      scopeContent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}scope_content'],
      )!,
      excludeScope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}exclude_scope'],
      ),
      timeoutMillisecond: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timeout_millisecond'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
      scopeType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scope_type'],
      ),
    );
  }

  @override
  $ReplaceRulesTable createAlias(String alias) {
    return $ReplaceRulesTable(attachedDatabase, alias);
  }
}

class ReplaceRule extends DataClass implements Insertable<ReplaceRule> {
  final int id;
  final bool isEnabled;
  final String name;
  final String? group;
  final String pattern;
  final String replacement;
  final bool isRegex;
  final bool ignoreCase;
  final String bookSourceUrl;
  final String? scope;
  final bool scopeTitle;
  final bool scopeContent;
  final String? excludeScope;
  final int timeoutMillisecond;
  final int order;
  final int? scopeType;
  const ReplaceRule({
    required this.id,
    required this.isEnabled,
    required this.name,
    this.group,
    required this.pattern,
    required this.replacement,
    required this.isRegex,
    required this.ignoreCase,
    required this.bookSourceUrl,
    this.scope,
    required this.scopeTitle,
    required this.scopeContent,
    this.excludeScope,
    required this.timeoutMillisecond,
    required this.order,
    this.scopeType,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['is_enabled'] = Variable<bool>(isEnabled);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || group != null) {
      map['group'] = Variable<String>(group);
    }
    map['pattern'] = Variable<String>(pattern);
    map['replacement'] = Variable<String>(replacement);
    map['is_regex'] = Variable<bool>(isRegex);
    map['ignore_case'] = Variable<bool>(ignoreCase);
    map['book_source_url'] = Variable<String>(bookSourceUrl);
    if (!nullToAbsent || scope != null) {
      map['scope'] = Variable<String>(scope);
    }
    map['scope_title'] = Variable<bool>(scopeTitle);
    map['scope_content'] = Variable<bool>(scopeContent);
    if (!nullToAbsent || excludeScope != null) {
      map['exclude_scope'] = Variable<String>(excludeScope);
    }
    map['timeout_millisecond'] = Variable<int>(timeoutMillisecond);
    map['order'] = Variable<int>(order);
    if (!nullToAbsent || scopeType != null) {
      map['scope_type'] = Variable<int>(scopeType);
    }
    return map;
  }

  ReplaceRulesCompanion toCompanion(bool nullToAbsent) {
    return ReplaceRulesCompanion(
      id: Value(id),
      isEnabled: Value(isEnabled),
      name: Value(name),
      group: group == null && nullToAbsent
          ? const Value.absent()
          : Value(group),
      pattern: Value(pattern),
      replacement: Value(replacement),
      isRegex: Value(isRegex),
      ignoreCase: Value(ignoreCase),
      bookSourceUrl: Value(bookSourceUrl),
      scope: scope == null && nullToAbsent
          ? const Value.absent()
          : Value(scope),
      scopeTitle: Value(scopeTitle),
      scopeContent: Value(scopeContent),
      excludeScope: excludeScope == null && nullToAbsent
          ? const Value.absent()
          : Value(excludeScope),
      timeoutMillisecond: Value(timeoutMillisecond),
      order: Value(order),
      scopeType: scopeType == null && nullToAbsent
          ? const Value.absent()
          : Value(scopeType),
    );
  }

  factory ReplaceRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReplaceRule(
      id: serializer.fromJson<int>(json['id']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      name: serializer.fromJson<String>(json['name']),
      group: serializer.fromJson<String?>(json['group']),
      pattern: serializer.fromJson<String>(json['pattern']),
      replacement: serializer.fromJson<String>(json['replacement']),
      isRegex: serializer.fromJson<bool>(json['isRegex']),
      ignoreCase: serializer.fromJson<bool>(json['ignoreCase']),
      bookSourceUrl: serializer.fromJson<String>(json['bookSourceUrl']),
      scope: serializer.fromJson<String?>(json['scope']),
      scopeTitle: serializer.fromJson<bool>(json['scopeTitle']),
      scopeContent: serializer.fromJson<bool>(json['scopeContent']),
      excludeScope: serializer.fromJson<String?>(json['excludeScope']),
      timeoutMillisecond: serializer.fromJson<int>(json['timeoutMillisecond']),
      order: serializer.fromJson<int>(json['order']),
      scopeType: serializer.fromJson<int?>(json['scopeType']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'name': serializer.toJson<String>(name),
      'group': serializer.toJson<String?>(group),
      'pattern': serializer.toJson<String>(pattern),
      'replacement': serializer.toJson<String>(replacement),
      'isRegex': serializer.toJson<bool>(isRegex),
      'ignoreCase': serializer.toJson<bool>(ignoreCase),
      'bookSourceUrl': serializer.toJson<String>(bookSourceUrl),
      'scope': serializer.toJson<String?>(scope),
      'scopeTitle': serializer.toJson<bool>(scopeTitle),
      'scopeContent': serializer.toJson<bool>(scopeContent),
      'excludeScope': serializer.toJson<String?>(excludeScope),
      'timeoutMillisecond': serializer.toJson<int>(timeoutMillisecond),
      'order': serializer.toJson<int>(order),
      'scopeType': serializer.toJson<int?>(scopeType),
    };
  }

  ReplaceRule copyWith({
    int? id,
    bool? isEnabled,
    String? name,
    Value<String?> group = const Value.absent(),
    String? pattern,
    String? replacement,
    bool? isRegex,
    bool? ignoreCase,
    String? bookSourceUrl,
    Value<String?> scope = const Value.absent(),
    bool? scopeTitle,
    bool? scopeContent,
    Value<String?> excludeScope = const Value.absent(),
    int? timeoutMillisecond,
    int? order,
    Value<int?> scopeType = const Value.absent(),
  }) => ReplaceRule(
    id: id ?? this.id,
    isEnabled: isEnabled ?? this.isEnabled,
    name: name ?? this.name,
    group: group.present ? group.value : this.group,
    pattern: pattern ?? this.pattern,
    replacement: replacement ?? this.replacement,
    isRegex: isRegex ?? this.isRegex,
    ignoreCase: ignoreCase ?? this.ignoreCase,
    bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
    scope: scope.present ? scope.value : this.scope,
    scopeTitle: scopeTitle ?? this.scopeTitle,
    scopeContent: scopeContent ?? this.scopeContent,
    excludeScope: excludeScope.present ? excludeScope.value : this.excludeScope,
    timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
    order: order ?? this.order,
    scopeType: scopeType.present ? scopeType.value : this.scopeType,
  );
  ReplaceRule copyWithCompanion(ReplaceRulesCompanion data) {
    return ReplaceRule(
      id: data.id.present ? data.id.value : this.id,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      name: data.name.present ? data.name.value : this.name,
      group: data.group.present ? data.group.value : this.group,
      pattern: data.pattern.present ? data.pattern.value : this.pattern,
      replacement: data.replacement.present
          ? data.replacement.value
          : this.replacement,
      isRegex: data.isRegex.present ? data.isRegex.value : this.isRegex,
      ignoreCase: data.ignoreCase.present
          ? data.ignoreCase.value
          : this.ignoreCase,
      bookSourceUrl: data.bookSourceUrl.present
          ? data.bookSourceUrl.value
          : this.bookSourceUrl,
      scope: data.scope.present ? data.scope.value : this.scope,
      scopeTitle: data.scopeTitle.present
          ? data.scopeTitle.value
          : this.scopeTitle,
      scopeContent: data.scopeContent.present
          ? data.scopeContent.value
          : this.scopeContent,
      excludeScope: data.excludeScope.present
          ? data.excludeScope.value
          : this.excludeScope,
      timeoutMillisecond: data.timeoutMillisecond.present
          ? data.timeoutMillisecond.value
          : this.timeoutMillisecond,
      order: data.order.present ? data.order.value : this.order,
      scopeType: data.scopeType.present ? data.scopeType.value : this.scopeType,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReplaceRule(')
          ..write('id: $id, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('name: $name, ')
          ..write('group: $group, ')
          ..write('pattern: $pattern, ')
          ..write('replacement: $replacement, ')
          ..write('isRegex: $isRegex, ')
          ..write('ignoreCase: $ignoreCase, ')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('scope: $scope, ')
          ..write('scopeTitle: $scopeTitle, ')
          ..write('scopeContent: $scopeContent, ')
          ..write('excludeScope: $excludeScope, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('order: $order, ')
          ..write('scopeType: $scopeType')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    isEnabled,
    name,
    group,
    pattern,
    replacement,
    isRegex,
    ignoreCase,
    bookSourceUrl,
    scope,
    scopeTitle,
    scopeContent,
    excludeScope,
    timeoutMillisecond,
    order,
    scopeType,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReplaceRule &&
          other.id == this.id &&
          other.isEnabled == this.isEnabled &&
          other.name == this.name &&
          other.group == this.group &&
          other.pattern == this.pattern &&
          other.replacement == this.replacement &&
          other.isRegex == this.isRegex &&
          other.ignoreCase == this.ignoreCase &&
          other.bookSourceUrl == this.bookSourceUrl &&
          other.scope == this.scope &&
          other.scopeTitle == this.scopeTitle &&
          other.scopeContent == this.scopeContent &&
          other.excludeScope == this.excludeScope &&
          other.timeoutMillisecond == this.timeoutMillisecond &&
          other.order == this.order &&
          other.scopeType == this.scopeType);
}

class ReplaceRulesCompanion extends UpdateCompanion<ReplaceRule> {
  final Value<int> id;
  final Value<bool> isEnabled;
  final Value<String> name;
  final Value<String?> group;
  final Value<String> pattern;
  final Value<String> replacement;
  final Value<bool> isRegex;
  final Value<bool> ignoreCase;
  final Value<String> bookSourceUrl;
  final Value<String?> scope;
  final Value<bool> scopeTitle;
  final Value<bool> scopeContent;
  final Value<String?> excludeScope;
  final Value<int> timeoutMillisecond;
  final Value<int> order;
  final Value<int?> scopeType;
  const ReplaceRulesCompanion({
    this.id = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.name = const Value.absent(),
    this.group = const Value.absent(),
    this.pattern = const Value.absent(),
    this.replacement = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.ignoreCase = const Value.absent(),
    this.bookSourceUrl = const Value.absent(),
    this.scope = const Value.absent(),
    this.scopeTitle = const Value.absent(),
    this.scopeContent = const Value.absent(),
    this.excludeScope = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.order = const Value.absent(),
    this.scopeType = const Value.absent(),
  });
  ReplaceRulesCompanion.insert({
    this.id = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.name = const Value.absent(),
    this.group = const Value.absent(),
    this.pattern = const Value.absent(),
    this.replacement = const Value.absent(),
    this.isRegex = const Value.absent(),
    this.ignoreCase = const Value.absent(),
    this.bookSourceUrl = const Value.absent(),
    this.scope = const Value.absent(),
    this.scopeTitle = const Value.absent(),
    this.scopeContent = const Value.absent(),
    this.excludeScope = const Value.absent(),
    this.timeoutMillisecond = const Value.absent(),
    this.order = const Value.absent(),
    this.scopeType = const Value.absent(),
  });
  static Insertable<ReplaceRule> custom({
    Expression<int>? id,
    Expression<bool>? isEnabled,
    Expression<String>? name,
    Expression<String>? group,
    Expression<String>? pattern,
    Expression<String>? replacement,
    Expression<bool>? isRegex,
    Expression<bool>? ignoreCase,
    Expression<String>? bookSourceUrl,
    Expression<String>? scope,
    Expression<bool>? scopeTitle,
    Expression<bool>? scopeContent,
    Expression<String>? excludeScope,
    Expression<int>? timeoutMillisecond,
    Expression<int>? order,
    Expression<int>? scopeType,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (name != null) 'name': name,
      if (group != null) 'group': group,
      if (pattern != null) 'pattern': pattern,
      if (replacement != null) 'replacement': replacement,
      if (isRegex != null) 'is_regex': isRegex,
      if (ignoreCase != null) 'ignore_case': ignoreCase,
      if (bookSourceUrl != null) 'book_source_url': bookSourceUrl,
      if (scope != null) 'scope': scope,
      if (scopeTitle != null) 'scope_title': scopeTitle,
      if (scopeContent != null) 'scope_content': scopeContent,
      if (excludeScope != null) 'exclude_scope': excludeScope,
      if (timeoutMillisecond != null) 'timeout_millisecond': timeoutMillisecond,
      if (order != null) 'order': order,
      if (scopeType != null) 'scope_type': scopeType,
    });
  }

  ReplaceRulesCompanion copyWith({
    Value<int>? id,
    Value<bool>? isEnabled,
    Value<String>? name,
    Value<String?>? group,
    Value<String>? pattern,
    Value<String>? replacement,
    Value<bool>? isRegex,
    Value<bool>? ignoreCase,
    Value<String>? bookSourceUrl,
    Value<String?>? scope,
    Value<bool>? scopeTitle,
    Value<bool>? scopeContent,
    Value<String?>? excludeScope,
    Value<int>? timeoutMillisecond,
    Value<int>? order,
    Value<int?>? scopeType,
  }) {
    return ReplaceRulesCompanion(
      id: id ?? this.id,
      isEnabled: isEnabled ?? this.isEnabled,
      name: name ?? this.name,
      group: group ?? this.group,
      pattern: pattern ?? this.pattern,
      replacement: replacement ?? this.replacement,
      isRegex: isRegex ?? this.isRegex,
      ignoreCase: ignoreCase ?? this.ignoreCase,
      bookSourceUrl: bookSourceUrl ?? this.bookSourceUrl,
      scope: scope ?? this.scope,
      scopeTitle: scopeTitle ?? this.scopeTitle,
      scopeContent: scopeContent ?? this.scopeContent,
      excludeScope: excludeScope ?? this.excludeScope,
      timeoutMillisecond: timeoutMillisecond ?? this.timeoutMillisecond,
      order: order ?? this.order,
      scopeType: scopeType ?? this.scopeType,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (pattern.present) {
      map['pattern'] = Variable<String>(pattern.value);
    }
    if (replacement.present) {
      map['replacement'] = Variable<String>(replacement.value);
    }
    if (isRegex.present) {
      map['is_regex'] = Variable<bool>(isRegex.value);
    }
    if (ignoreCase.present) {
      map['ignore_case'] = Variable<bool>(ignoreCase.value);
    }
    if (bookSourceUrl.present) {
      map['book_source_url'] = Variable<String>(bookSourceUrl.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (scopeTitle.present) {
      map['scope_title'] = Variable<bool>(scopeTitle.value);
    }
    if (scopeContent.present) {
      map['scope_content'] = Variable<bool>(scopeContent.value);
    }
    if (excludeScope.present) {
      map['exclude_scope'] = Variable<String>(excludeScope.value);
    }
    if (timeoutMillisecond.present) {
      map['timeout_millisecond'] = Variable<int>(timeoutMillisecond.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    if (scopeType.present) {
      map['scope_type'] = Variable<int>(scopeType.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReplaceRulesCompanion(')
          ..write('id: $id, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('name: $name, ')
          ..write('group: $group, ')
          ..write('pattern: $pattern, ')
          ..write('replacement: $replacement, ')
          ..write('isRegex: $isRegex, ')
          ..write('ignoreCase: $ignoreCase, ')
          ..write('bookSourceUrl: $bookSourceUrl, ')
          ..write('scope: $scope, ')
          ..write('scopeTitle: $scopeTitle, ')
          ..write('scopeContent: $scopeContent, ')
          ..write('excludeScope: $excludeScope, ')
          ..write('timeoutMillisecond: $timeoutMillisecond, ')
          ..write('order: $order, ')
          ..write('scopeType: $scopeType')
          ..write(')'))
        .toString();
  }
}

class $BookmarksTable extends Bookmarks
    with TableInfo<$BookmarksTable, Bookmark> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookmarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bookNameMeta = const VerificationMeta(
    'bookName',
  );
  @override
  late final GeneratedColumn<String> bookName = GeneratedColumn<String>(
    'book_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _chapterNameMeta = const VerificationMeta(
    'chapterName',
  );
  @override
  late final GeneratedColumn<String> chapterName = GeneratedColumn<String>(
    'chapter_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _chapterUrlMeta = const VerificationMeta(
    'chapterUrl',
  );
  @override
  late final GeneratedColumn<String> chapterUrl = GeneratedColumn<String>(
    'chapter_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _bookAuthorMeta = const VerificationMeta(
    'bookAuthor',
  );
  @override
  late final GeneratedColumn<String> bookAuthor = GeneratedColumn<String>(
    'book_author',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _pageIndexMeta = const VerificationMeta(
    'pageIndex',
  );
  @override
  late final GeneratedColumn<int> pageIndex = GeneratedColumn<int>(
    'page_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pagePosMeta = const VerificationMeta(
    'pagePos',
  );
  @override
  late final GeneratedColumn<String> pagePos = GeneratedColumn<String>(
    'page_pos',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<int> time = GeneratedColumn<int>(
    'time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bookUrl,
    bookName,
    chapterName,
    chapterUrl,
    bookAuthor,
    pageIndex,
    pagePos,
    content,
    time,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookmarks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Bookmark> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('book_name')) {
      context.handle(
        _bookNameMeta,
        bookName.isAcceptableOrUnknown(data['book_name']!, _bookNameMeta),
      );
    }
    if (data.containsKey('chapter_name')) {
      context.handle(
        _chapterNameMeta,
        chapterName.isAcceptableOrUnknown(
          data['chapter_name']!,
          _chapterNameMeta,
        ),
      );
    }
    if (data.containsKey('chapter_url')) {
      context.handle(
        _chapterUrlMeta,
        chapterUrl.isAcceptableOrUnknown(data['chapter_url']!, _chapterUrlMeta),
      );
    }
    if (data.containsKey('book_author')) {
      context.handle(
        _bookAuthorMeta,
        bookAuthor.isAcceptableOrUnknown(data['book_author']!, _bookAuthorMeta),
      );
    }
    if (data.containsKey('page_index')) {
      context.handle(
        _pageIndexMeta,
        pageIndex.isAcceptableOrUnknown(data['page_index']!, _pageIndexMeta),
      );
    }
    if (data.containsKey('page_pos')) {
      context.handle(
        _pagePosMeta,
        pagePos.isAcceptableOrUnknown(data['page_pos']!, _pagePosMeta),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {bookUrl, chapterUrl, pageIndex},
  ];
  @override
  Bookmark map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Bookmark(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      bookName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_name'],
      )!,
      chapterName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_name'],
      )!,
      chapterUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}chapter_url'],
      )!,
      bookAuthor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_author'],
      )!,
      pageIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_index'],
      )!,
      pagePos: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}page_pos'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $BookmarksTable createAlias(String alias) {
    return $BookmarksTable(attachedDatabase, alias);
  }
}

class Bookmark extends DataClass implements Insertable<Bookmark> {
  final int id;
  final String bookUrl;
  final String bookName;
  final String chapterName;
  final String chapterUrl;
  final String bookAuthor;
  final int pageIndex;
  final String? pagePos;
  final String? content;
  final int time;
  final String? variable;
  const Bookmark({
    required this.id,
    required this.bookUrl,
    required this.bookName,
    required this.chapterName,
    required this.chapterUrl,
    required this.bookAuthor,
    required this.pageIndex,
    this.pagePos,
    this.content,
    required this.time,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['book_url'] = Variable<String>(bookUrl);
    map['book_name'] = Variable<String>(bookName);
    map['chapter_name'] = Variable<String>(chapterName);
    map['chapter_url'] = Variable<String>(chapterUrl);
    map['book_author'] = Variable<String>(bookAuthor);
    map['page_index'] = Variable<int>(pageIndex);
    if (!nullToAbsent || pagePos != null) {
      map['page_pos'] = Variable<String>(pagePos);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    map['time'] = Variable<int>(time);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  BookmarksCompanion toCompanion(bool nullToAbsent) {
    return BookmarksCompanion(
      id: Value(id),
      bookUrl: Value(bookUrl),
      bookName: Value(bookName),
      chapterName: Value(chapterName),
      chapterUrl: Value(chapterUrl),
      bookAuthor: Value(bookAuthor),
      pageIndex: Value(pageIndex),
      pagePos: pagePos == null && nullToAbsent
          ? const Value.absent()
          : Value(pagePos),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      time: Value(time),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory Bookmark.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Bookmark(
      id: serializer.fromJson<int>(json['id']),
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      bookName: serializer.fromJson<String>(json['bookName']),
      chapterName: serializer.fromJson<String>(json['chapterName']),
      chapterUrl: serializer.fromJson<String>(json['chapterUrl']),
      bookAuthor: serializer.fromJson<String>(json['bookAuthor']),
      pageIndex: serializer.fromJson<int>(json['pageIndex']),
      pagePos: serializer.fromJson<String?>(json['pagePos']),
      content: serializer.fromJson<String?>(json['content']),
      time: serializer.fromJson<int>(json['time']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookUrl': serializer.toJson<String>(bookUrl),
      'bookName': serializer.toJson<String>(bookName),
      'chapterName': serializer.toJson<String>(chapterName),
      'chapterUrl': serializer.toJson<String>(chapterUrl),
      'bookAuthor': serializer.toJson<String>(bookAuthor),
      'pageIndex': serializer.toJson<int>(pageIndex),
      'pagePos': serializer.toJson<String?>(pagePos),
      'content': serializer.toJson<String?>(content),
      'time': serializer.toJson<int>(time),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  Bookmark copyWith({
    int? id,
    String? bookUrl,
    String? bookName,
    String? chapterName,
    String? chapterUrl,
    String? bookAuthor,
    int? pageIndex,
    Value<String?> pagePos = const Value.absent(),
    Value<String?> content = const Value.absent(),
    int? time,
    Value<String?> variable = const Value.absent(),
  }) => Bookmark(
    id: id ?? this.id,
    bookUrl: bookUrl ?? this.bookUrl,
    bookName: bookName ?? this.bookName,
    chapterName: chapterName ?? this.chapterName,
    chapterUrl: chapterUrl ?? this.chapterUrl,
    bookAuthor: bookAuthor ?? this.bookAuthor,
    pageIndex: pageIndex ?? this.pageIndex,
    pagePos: pagePos.present ? pagePos.value : this.pagePos,
    content: content.present ? content.value : this.content,
    time: time ?? this.time,
    variable: variable.present ? variable.value : this.variable,
  );
  Bookmark copyWithCompanion(BookmarksCompanion data) {
    return Bookmark(
      id: data.id.present ? data.id.value : this.id,
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      bookName: data.bookName.present ? data.bookName.value : this.bookName,
      chapterName: data.chapterName.present
          ? data.chapterName.value
          : this.chapterName,
      chapterUrl: data.chapterUrl.present
          ? data.chapterUrl.value
          : this.chapterUrl,
      bookAuthor: data.bookAuthor.present
          ? data.bookAuthor.value
          : this.bookAuthor,
      pageIndex: data.pageIndex.present ? data.pageIndex.value : this.pageIndex,
      pagePos: data.pagePos.present ? data.pagePos.value : this.pagePos,
      content: data.content.present ? data.content.value : this.content,
      time: data.time.present ? data.time.value : this.time,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Bookmark(')
          ..write('id: $id, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('bookName: $bookName, ')
          ..write('chapterName: $chapterName, ')
          ..write('chapterUrl: $chapterUrl, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('pagePos: $pagePos, ')
          ..write('content: $content, ')
          ..write('time: $time, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bookUrl,
    bookName,
    chapterName,
    chapterUrl,
    bookAuthor,
    pageIndex,
    pagePos,
    content,
    time,
    variable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Bookmark &&
          other.id == this.id &&
          other.bookUrl == this.bookUrl &&
          other.bookName == this.bookName &&
          other.chapterName == this.chapterName &&
          other.chapterUrl == this.chapterUrl &&
          other.bookAuthor == this.bookAuthor &&
          other.pageIndex == this.pageIndex &&
          other.pagePos == this.pagePos &&
          other.content == this.content &&
          other.time == this.time &&
          other.variable == this.variable);
}

class BookmarksCompanion extends UpdateCompanion<Bookmark> {
  final Value<int> id;
  final Value<String> bookUrl;
  final Value<String> bookName;
  final Value<String> chapterName;
  final Value<String> chapterUrl;
  final Value<String> bookAuthor;
  final Value<int> pageIndex;
  final Value<String?> pagePos;
  final Value<String?> content;
  final Value<int> time;
  final Value<String?> variable;
  const BookmarksCompanion({
    this.id = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.bookName = const Value.absent(),
    this.chapterName = const Value.absent(),
    this.chapterUrl = const Value.absent(),
    this.bookAuthor = const Value.absent(),
    this.pageIndex = const Value.absent(),
    this.pagePos = const Value.absent(),
    this.content = const Value.absent(),
    this.time = const Value.absent(),
    this.variable = const Value.absent(),
  });
  BookmarksCompanion.insert({
    this.id = const Value.absent(),
    required String bookUrl,
    this.bookName = const Value.absent(),
    this.chapterName = const Value.absent(),
    this.chapterUrl = const Value.absent(),
    this.bookAuthor = const Value.absent(),
    this.pageIndex = const Value.absent(),
    this.pagePos = const Value.absent(),
    this.content = const Value.absent(),
    this.time = const Value.absent(),
    this.variable = const Value.absent(),
  }) : bookUrl = Value(bookUrl);
  static Insertable<Bookmark> custom({
    Expression<int>? id,
    Expression<String>? bookUrl,
    Expression<String>? bookName,
    Expression<String>? chapterName,
    Expression<String>? chapterUrl,
    Expression<String>? bookAuthor,
    Expression<int>? pageIndex,
    Expression<String>? pagePos,
    Expression<String>? content,
    Expression<int>? time,
    Expression<String>? variable,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookUrl != null) 'book_url': bookUrl,
      if (bookName != null) 'book_name': bookName,
      if (chapterName != null) 'chapter_name': chapterName,
      if (chapterUrl != null) 'chapter_url': chapterUrl,
      if (bookAuthor != null) 'book_author': bookAuthor,
      if (pageIndex != null) 'page_index': pageIndex,
      if (pagePos != null) 'page_pos': pagePos,
      if (content != null) 'content': content,
      if (time != null) 'time': time,
      if (variable != null) 'variable': variable,
    });
  }

  BookmarksCompanion copyWith({
    Value<int>? id,
    Value<String>? bookUrl,
    Value<String>? bookName,
    Value<String>? chapterName,
    Value<String>? chapterUrl,
    Value<String>? bookAuthor,
    Value<int>? pageIndex,
    Value<String?>? pagePos,
    Value<String?>? content,
    Value<int>? time,
    Value<String?>? variable,
  }) {
    return BookmarksCompanion(
      id: id ?? this.id,
      bookUrl: bookUrl ?? this.bookUrl,
      bookName: bookName ?? this.bookName,
      chapterName: chapterName ?? this.chapterName,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      bookAuthor: bookAuthor ?? this.bookAuthor,
      pageIndex: pageIndex ?? this.pageIndex,
      pagePos: pagePos ?? this.pagePos,
      content: content ?? this.content,
      time: time ?? this.time,
      variable: variable ?? this.variable,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (bookName.present) {
      map['book_name'] = Variable<String>(bookName.value);
    }
    if (chapterName.present) {
      map['chapter_name'] = Variable<String>(chapterName.value);
    }
    if (chapterUrl.present) {
      map['chapter_url'] = Variable<String>(chapterUrl.value);
    }
    if (bookAuthor.present) {
      map['book_author'] = Variable<String>(bookAuthor.value);
    }
    if (pageIndex.present) {
      map['page_index'] = Variable<int>(pageIndex.value);
    }
    if (pagePos.present) {
      map['page_pos'] = Variable<String>(pagePos.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (time.present) {
      map['time'] = Variable<int>(time.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookmarksCompanion(')
          ..write('id: $id, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('bookName: $bookName, ')
          ..write('chapterName: $chapterName, ')
          ..write('chapterUrl: $chapterUrl, ')
          ..write('bookAuthor: $bookAuthor, ')
          ..write('pageIndex: $pageIndex, ')
          ..write('pagePos: $pagePos, ')
          ..write('content: $content, ')
          ..write('time: $time, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }
}

class $CookiesTable extends Cookies with TableInfo<$CookiesTable, Cooky> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CookiesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _hostMeta = const VerificationMeta('host');
  @override
  late final GeneratedColumn<String> host = GeneratedColumn<String>(
    'host',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cookieMeta = const VerificationMeta('cookie');
  @override
  late final GeneratedColumn<String> cookie = GeneratedColumn<String>(
    'cookie',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [host, cookie];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cookies';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cooky> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('host')) {
      context.handle(
        _hostMeta,
        host.isAcceptableOrUnknown(data['host']!, _hostMeta),
      );
    } else if (isInserting) {
      context.missing(_hostMeta);
    }
    if (data.containsKey('cookie')) {
      context.handle(
        _cookieMeta,
        cookie.isAcceptableOrUnknown(data['cookie']!, _cookieMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {host};
  @override
  Cooky map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cooky(
      host: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host'],
      )!,
      cookie: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cookie'],
      )!,
    );
  }

  @override
  $CookiesTable createAlias(String alias) {
    return $CookiesTable(attachedDatabase, alias);
  }
}

class Cooky extends DataClass implements Insertable<Cooky> {
  final String host;
  final String cookie;
  const Cooky({required this.host, required this.cookie});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['host'] = Variable<String>(host);
    map['cookie'] = Variable<String>(cookie);
    return map;
  }

  CookiesCompanion toCompanion(bool nullToAbsent) {
    return CookiesCompanion(host: Value(host), cookie: Value(cookie));
  }

  factory Cooky.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cooky(
      host: serializer.fromJson<String>(json['host']),
      cookie: serializer.fromJson<String>(json['cookie']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'host': serializer.toJson<String>(host),
      'cookie': serializer.toJson<String>(cookie),
    };
  }

  Cooky copyWith({String? host, String? cookie}) =>
      Cooky(host: host ?? this.host, cookie: cookie ?? this.cookie);
  Cooky copyWithCompanion(CookiesCompanion data) {
    return Cooky(
      host: data.host.present ? data.host.value : this.host,
      cookie: data.cookie.present ? data.cookie.value : this.cookie,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cooky(')
          ..write('host: $host, ')
          ..write('cookie: $cookie')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(host, cookie);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cooky &&
          other.host == this.host &&
          other.cookie == this.cookie);
}

class CookiesCompanion extends UpdateCompanion<Cooky> {
  final Value<String> host;
  final Value<String> cookie;
  final Value<int> rowid;
  const CookiesCompanion({
    this.host = const Value.absent(),
    this.cookie = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CookiesCompanion.insert({
    required String host,
    this.cookie = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : host = Value(host);
  static Insertable<Cooky> custom({
    Expression<String>? host,
    Expression<String>? cookie,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (host != null) 'host': host,
      if (cookie != null) 'cookie': cookie,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CookiesCompanion copyWith({
    Value<String>? host,
    Value<String>? cookie,
    Value<int>? rowid,
  }) {
    return CookiesCompanion(
      host: host ?? this.host,
      cookie: cookie ?? this.cookie,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (host.present) {
      map['host'] = Variable<String>(host.value);
    }
    if (cookie.present) {
      map['cookie'] = Variable<String>(cookie.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CookiesCompanion(')
          ..write('host: $host, ')
          ..write('cookie: $cookie, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssSourcesTable extends RssSources
    with TableInfo<$RssSourcesTable, RssSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceNameMeta = const VerificationMeta(
    'sourceName',
  );
  @override
  late final GeneratedColumn<String> sourceName = GeneratedColumn<String>(
    'source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sourceIconMeta = const VerificationMeta(
    'sourceIcon',
  );
  @override
  late final GeneratedColumn<String> sourceIcon = GeneratedColumn<String>(
    'source_icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<bool> enabledCookieJar = GeneratedColumn<bool>(
    'enabled_cookie_jar',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled_cookie_jar" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _sourceGroupMeta = const VerificationMeta(
    'sourceGroup',
  );
  @override
  late final GeneratedColumn<String> sourceGroup = GeneratedColumn<String>(
    'source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _singleUrlMeta = const VerificationMeta(
    'singleUrl',
  );
  @override
  late final GeneratedColumn<String> singleUrl = GeneratedColumn<String>(
    'single_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<int> sort = GeneratedColumn<int>(
    'sort',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceUrl,
    sourceName,
    sourceIcon,
    enabledCookieJar,
    sourceGroup,
    customOrder,
    enabled,
    singleUrl,
    lastUpdateTime,
    sort,
    concurrentRate,
    header,
    loginUrl,
    variable,
    jsLib,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rss_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('source_name')) {
      context.handle(
        _sourceNameMeta,
        sourceName.isAcceptableOrUnknown(data['source_name']!, _sourceNameMeta),
      );
    }
    if (data.containsKey('source_icon')) {
      context.handle(
        _sourceIconMeta,
        sourceIcon.isAcceptableOrUnknown(data['source_icon']!, _sourceIconMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('source_group')) {
      context.handle(
        _sourceGroupMeta,
        sourceGroup.isAcceptableOrUnknown(
          data['source_group']!,
          _sourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('single_url')) {
      context.handle(
        _singleUrlMeta,
        singleUrl.isAcceptableOrUnknown(data['single_url']!, _singleUrlMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceUrl};
  @override
  RssSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssSource(
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      sourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_name'],
      )!,
      sourceIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_icon'],
      ),
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled_cookie_jar'],
      )!,
      sourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_group'],
      ),
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      singleUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}single_url'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort'],
      )!,
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
    );
  }

  @override
  $RssSourcesTable createAlias(String alias) {
    return $RssSourcesTable(attachedDatabase, alias);
  }
}

class RssSource extends DataClass implements Insertable<RssSource> {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final bool enabledCookieJar;
  final String? sourceGroup;
  final int customOrder;
  final bool enabled;
  final String? singleUrl;
  final int lastUpdateTime;
  final int sort;
  final String? concurrentRate;
  final String? header;
  final String? loginUrl;
  final String? variable;
  final String? jsLib;
  const RssSource({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    required this.enabledCookieJar,
    this.sourceGroup,
    required this.customOrder,
    required this.enabled,
    this.singleUrl,
    required this.lastUpdateTime,
    required this.sort,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.variable,
    this.jsLib,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_url'] = Variable<String>(sourceUrl);
    map['source_name'] = Variable<String>(sourceName);
    if (!nullToAbsent || sourceIcon != null) {
      map['source_icon'] = Variable<String>(sourceIcon);
    }
    map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar);
    if (!nullToAbsent || sourceGroup != null) {
      map['source_group'] = Variable<String>(sourceGroup);
    }
    map['custom_order'] = Variable<int>(customOrder);
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || singleUrl != null) {
      map['single_url'] = Variable<String>(singleUrl);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['sort'] = Variable<int>(sort);
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    return map;
  }

  RssSourcesCompanion toCompanion(bool nullToAbsent) {
    return RssSourcesCompanion(
      sourceUrl: Value(sourceUrl),
      sourceName: Value(sourceName),
      sourceIcon: sourceIcon == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceIcon),
      enabledCookieJar: Value(enabledCookieJar),
      sourceGroup: sourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceGroup),
      customOrder: Value(customOrder),
      enabled: Value(enabled),
      singleUrl: singleUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(singleUrl),
      lastUpdateTime: Value(lastUpdateTime),
      sort: Value(sort),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
    );
  }

  factory RssSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssSource(
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      sourceName: serializer.fromJson<String>(json['sourceName']),
      sourceIcon: serializer.fromJson<String?>(json['sourceIcon']),
      enabledCookieJar: serializer.fromJson<bool>(json['enabledCookieJar']),
      sourceGroup: serializer.fromJson<String?>(json['sourceGroup']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      singleUrl: serializer.fromJson<String?>(json['singleUrl']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      sort: serializer.fromJson<int>(json['sort']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      header: serializer.fromJson<String?>(json['header']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      variable: serializer.fromJson<String?>(json['variable']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'sourceName': serializer.toJson<String>(sourceName),
      'sourceIcon': serializer.toJson<String?>(sourceIcon),
      'enabledCookieJar': serializer.toJson<bool>(enabledCookieJar),
      'sourceGroup': serializer.toJson<String?>(sourceGroup),
      'customOrder': serializer.toJson<int>(customOrder),
      'enabled': serializer.toJson<bool>(enabled),
      'singleUrl': serializer.toJson<String?>(singleUrl),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'sort': serializer.toJson<int>(sort),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'header': serializer.toJson<String?>(header),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'variable': serializer.toJson<String?>(variable),
      'jsLib': serializer.toJson<String?>(jsLib),
    };
  }

  RssSource copyWith({
    String? sourceUrl,
    String? sourceName,
    Value<String?> sourceIcon = const Value.absent(),
    bool? enabledCookieJar,
    Value<String?> sourceGroup = const Value.absent(),
    int? customOrder,
    bool? enabled,
    Value<String?> singleUrl = const Value.absent(),
    int? lastUpdateTime,
    int? sort,
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    Value<String?> jsLib = const Value.absent(),
  }) => RssSource(
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sourceName: sourceName ?? this.sourceName,
    sourceIcon: sourceIcon.present ? sourceIcon.value : this.sourceIcon,
    enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
    sourceGroup: sourceGroup.present ? sourceGroup.value : this.sourceGroup,
    customOrder: customOrder ?? this.customOrder,
    enabled: enabled ?? this.enabled,
    singleUrl: singleUrl.present ? singleUrl.value : this.singleUrl,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    sort: sort ?? this.sort,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    header: header.present ? header.value : this.header,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    variable: variable.present ? variable.value : this.variable,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
  );
  RssSource copyWithCompanion(RssSourcesCompanion data) {
    return RssSource(
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      sourceName: data.sourceName.present
          ? data.sourceName.value
          : this.sourceName,
      sourceIcon: data.sourceIcon.present
          ? data.sourceIcon.value
          : this.sourceIcon,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      sourceGroup: data.sourceGroup.present
          ? data.sourceGroup.value
          : this.sourceGroup,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      singleUrl: data.singleUrl.present ? data.singleUrl.value : this.singleUrl,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      sort: data.sort.present ? data.sort.value : this.sort,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      header: data.header.present ? data.header.value : this.header,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      variable: data.variable.present ? data.variable.value : this.variable,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssSource(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('sort: $sort, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('variable: $variable, ')
          ..write('jsLib: $jsLib')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceUrl,
    sourceName,
    sourceIcon,
    enabledCookieJar,
    sourceGroup,
    customOrder,
    enabled,
    singleUrl,
    lastUpdateTime,
    sort,
    concurrentRate,
    header,
    loginUrl,
    variable,
    jsLib,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssSource &&
          other.sourceUrl == this.sourceUrl &&
          other.sourceName == this.sourceName &&
          other.sourceIcon == this.sourceIcon &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.sourceGroup == this.sourceGroup &&
          other.customOrder == this.customOrder &&
          other.enabled == this.enabled &&
          other.singleUrl == this.singleUrl &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.sort == this.sort &&
          other.concurrentRate == this.concurrentRate &&
          other.header == this.header &&
          other.loginUrl == this.loginUrl &&
          other.variable == this.variable &&
          other.jsLib == this.jsLib);
}

class RssSourcesCompanion extends UpdateCompanion<RssSource> {
  final Value<String> sourceUrl;
  final Value<String> sourceName;
  final Value<String?> sourceIcon;
  final Value<bool> enabledCookieJar;
  final Value<String?> sourceGroup;
  final Value<int> customOrder;
  final Value<bool> enabled;
  final Value<String?> singleUrl;
  final Value<int> lastUpdateTime;
  final Value<int> sort;
  final Value<String?> concurrentRate;
  final Value<String?> header;
  final Value<String?> loginUrl;
  final Value<String?> variable;
  final Value<String?> jsLib;
  final Value<int> rowid;
  const RssSourcesCompanion({
    this.sourceUrl = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.singleUrl = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.sort = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.variable = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssSourcesCompanion.insert({
    required String sourceUrl,
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.singleUrl = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.sort = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.variable = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceUrl = Value(sourceUrl);
  static Insertable<RssSource> custom({
    Expression<String>? sourceUrl,
    Expression<String>? sourceName,
    Expression<String>? sourceIcon,
    Expression<bool>? enabledCookieJar,
    Expression<String>? sourceGroup,
    Expression<int>? customOrder,
    Expression<bool>? enabled,
    Expression<String>? singleUrl,
    Expression<int>? lastUpdateTime,
    Expression<int>? sort,
    Expression<String>? concurrentRate,
    Expression<String>? header,
    Expression<String>? loginUrl,
    Expression<String>? variable,
    Expression<String>? jsLib,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (sourceName != null) 'source_name': sourceName,
      if (sourceIcon != null) 'source_icon': sourceIcon,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (sourceGroup != null) 'source_group': sourceGroup,
      if (customOrder != null) 'custom_order': customOrder,
      if (enabled != null) 'enabled': enabled,
      if (singleUrl != null) 'single_url': singleUrl,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (sort != null) 'sort': sort,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (header != null) 'header': header,
      if (loginUrl != null) 'login_url': loginUrl,
      if (variable != null) 'variable': variable,
      if (jsLib != null) 'js_lib': jsLib,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssSourcesCompanion copyWith({
    Value<String>? sourceUrl,
    Value<String>? sourceName,
    Value<String?>? sourceIcon,
    Value<bool>? enabledCookieJar,
    Value<String?>? sourceGroup,
    Value<int>? customOrder,
    Value<bool>? enabled,
    Value<String?>? singleUrl,
    Value<int>? lastUpdateTime,
    Value<int>? sort,
    Value<String?>? concurrentRate,
    Value<String?>? header,
    Value<String?>? loginUrl,
    Value<String?>? variable,
    Value<String?>? jsLib,
    Value<int>? rowid,
  }) {
    return RssSourcesCompanion(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      singleUrl: singleUrl ?? this.singleUrl,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      sort: sort ?? this.sort,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      variable: variable ?? this.variable,
      jsLib: jsLib ?? this.jsLib,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (sourceName.present) {
      map['source_name'] = Variable<String>(sourceName.value);
    }
    if (sourceIcon.present) {
      map['source_icon'] = Variable<String>(sourceIcon.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar.value);
    }
    if (sourceGroup.present) {
      map['source_group'] = Variable<String>(sourceGroup.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (singleUrl.present) {
      map['single_url'] = Variable<String>(singleUrl.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (sort.present) {
      map['sort'] = Variable<int>(sort.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssSourcesCompanion(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('sort: $sort, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('variable: $variable, ')
          ..write('jsLib: $jsLib, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssArticlesTable extends RssArticles
    with TableInfo<$RssArticlesTable, RssArticle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssArticlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<String> sort = GeneratedColumn<String>(
    'sort',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<String> image = GeneratedColumn<String>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pubDateMeta = const VerificationMeta(
    'pubDate',
  );
  @override
  late final GeneratedColumn<int> pubDate = GeneratedColumn<int>(
    'pub_date',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    origin,
    sort,
    title,
    link,
    description,
    image,
    content,
    variable,
    pubDate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rss_articles';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssArticle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    } else if (isInserting) {
      context.missing(_linkMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('pub_date')) {
      context.handle(
        _pubDateMeta,
        pubDate.isAcceptableOrUnknown(data['pub_date']!, _pubDateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {origin, link};
  @override
  RssArticle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssArticle(
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      pubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pub_date'],
      )!,
    );
  }

  @override
  $RssArticlesTable createAlias(String alias) {
    return $RssArticlesTable(attachedDatabase, alias);
  }
}

class RssArticle extends DataClass implements Insertable<RssArticle> {
  final String origin;
  final String? sort;
  final String title;
  final String link;
  final String? description;
  final String? image;
  final String? content;
  final String? variable;
  final int pubDate;
  const RssArticle({
    required this.origin,
    this.sort,
    required this.title,
    required this.link,
    this.description,
    this.image,
    this.content,
    this.variable,
    required this.pubDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['origin'] = Variable<String>(origin);
    if (!nullToAbsent || sort != null) {
      map['sort'] = Variable<String>(sort);
    }
    map['title'] = Variable<String>(title);
    map['link'] = Variable<String>(link);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<String>(image);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['pub_date'] = Variable<int>(pubDate);
    return map;
  }

  RssArticlesCompanion toCompanion(bool nullToAbsent) {
    return RssArticlesCompanion(
      origin: Value(origin),
      sort: sort == null && nullToAbsent ? const Value.absent() : Value(sort),
      title: Value(title),
      link: Value(link),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      pubDate: Value(pubDate),
    );
  }

  factory RssArticle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssArticle(
      origin: serializer.fromJson<String>(json['origin']),
      sort: serializer.fromJson<String?>(json['sort']),
      title: serializer.fromJson<String>(json['title']),
      link: serializer.fromJson<String>(json['link']),
      description: serializer.fromJson<String?>(json['description']),
      image: serializer.fromJson<String?>(json['image']),
      content: serializer.fromJson<String?>(json['content']),
      variable: serializer.fromJson<String?>(json['variable']),
      pubDate: serializer.fromJson<int>(json['pubDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'origin': serializer.toJson<String>(origin),
      'sort': serializer.toJson<String?>(sort),
      'title': serializer.toJson<String>(title),
      'link': serializer.toJson<String>(link),
      'description': serializer.toJson<String?>(description),
      'image': serializer.toJson<String?>(image),
      'content': serializer.toJson<String?>(content),
      'variable': serializer.toJson<String?>(variable),
      'pubDate': serializer.toJson<int>(pubDate),
    };
  }

  RssArticle copyWith({
    String? origin,
    Value<String?> sort = const Value.absent(),
    String? title,
    String? link,
    Value<String?> description = const Value.absent(),
    Value<String?> image = const Value.absent(),
    Value<String?> content = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    int? pubDate,
  }) => RssArticle(
    origin: origin ?? this.origin,
    sort: sort.present ? sort.value : this.sort,
    title: title ?? this.title,
    link: link ?? this.link,
    description: description.present ? description.value : this.description,
    image: image.present ? image.value : this.image,
    content: content.present ? content.value : this.content,
    variable: variable.present ? variable.value : this.variable,
    pubDate: pubDate ?? this.pubDate,
  );
  RssArticle copyWithCompanion(RssArticlesCompanion data) {
    return RssArticle(
      origin: data.origin.present ? data.origin.value : this.origin,
      sort: data.sort.present ? data.sort.value : this.sort,
      title: data.title.present ? data.title.value : this.title,
      link: data.link.present ? data.link.value : this.link,
      description: data.description.present
          ? data.description.value
          : this.description,
      image: data.image.present ? data.image.value : this.image,
      content: data.content.present ? data.content.value : this.content,
      variable: data.variable.present ? data.variable.value : this.variable,
      pubDate: data.pubDate.present ? data.pubDate.value : this.pubDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssArticle(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('link: $link, ')
          ..write('description: $description, ')
          ..write('image: $image, ')
          ..write('content: $content, ')
          ..write('variable: $variable, ')
          ..write('pubDate: $pubDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    origin,
    sort,
    title,
    link,
    description,
    image,
    content,
    variable,
    pubDate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssArticle &&
          other.origin == this.origin &&
          other.sort == this.sort &&
          other.title == this.title &&
          other.link == this.link &&
          other.description == this.description &&
          other.image == this.image &&
          other.content == this.content &&
          other.variable == this.variable &&
          other.pubDate == this.pubDate);
}

class RssArticlesCompanion extends UpdateCompanion<RssArticle> {
  final Value<String> origin;
  final Value<String?> sort;
  final Value<String> title;
  final Value<String> link;
  final Value<String?> description;
  final Value<String?> image;
  final Value<String?> content;
  final Value<String?> variable;
  final Value<int> pubDate;
  final Value<int> rowid;
  const RssArticlesCompanion({
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.title = const Value.absent(),
    this.link = const Value.absent(),
    this.description = const Value.absent(),
    this.image = const Value.absent(),
    this.content = const Value.absent(),
    this.variable = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssArticlesCompanion.insert({
    required String origin,
    this.sort = const Value.absent(),
    required String title,
    required String link,
    this.description = const Value.absent(),
    this.image = const Value.absent(),
    this.content = const Value.absent(),
    this.variable = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : origin = Value(origin),
       title = Value(title),
       link = Value(link);
  static Insertable<RssArticle> custom({
    Expression<String>? origin,
    Expression<String>? sort,
    Expression<String>? title,
    Expression<String>? link,
    Expression<String>? description,
    Expression<String>? image,
    Expression<String>? content,
    Expression<String>? variable,
    Expression<int>? pubDate,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (origin != null) 'origin': origin,
      if (sort != null) 'sort': sort,
      if (title != null) 'title': title,
      if (link != null) 'link': link,
      if (description != null) 'description': description,
      if (image != null) 'image': image,
      if (content != null) 'content': content,
      if (variable != null) 'variable': variable,
      if (pubDate != null) 'pub_date': pubDate,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssArticlesCompanion copyWith({
    Value<String>? origin,
    Value<String?>? sort,
    Value<String>? title,
    Value<String>? link,
    Value<String?>? description,
    Value<String?>? image,
    Value<String?>? content,
    Value<String?>? variable,
    Value<int>? pubDate,
    Value<int>? rowid,
  }) {
    return RssArticlesCompanion(
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      link: link ?? this.link,
      description: description ?? this.description,
      image: image ?? this.image,
      content: content ?? this.content,
      variable: variable ?? this.variable,
      pubDate: pubDate ?? this.pubDate,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sort.present) {
      map['sort'] = Variable<String>(sort.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (image.present) {
      map['image'] = Variable<String>(image.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (pubDate.present) {
      map['pub_date'] = Variable<int>(pubDate.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssArticlesCompanion(')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('link: $link, ')
          ..write('description: $description, ')
          ..write('image: $image, ')
          ..write('content: $content, ')
          ..write('variable: $variable, ')
          ..write('pubDate: $pubDate, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RssStarsTable extends RssStars with TableInfo<$RssStarsTable, RssStar> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssStarsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortMeta = const VerificationMeta('sort');
  @override
  late final GeneratedColumn<String> sort = GeneratedColumn<String>(
    'sort',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageMeta = const VerificationMeta('image');
  @override
  late final GeneratedColumn<String> image = GeneratedColumn<String>(
    'image',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pubDateMeta = const VerificationMeta(
    'pubDate',
  );
  @override
  late final GeneratedColumn<int> pubDate = GeneratedColumn<int>(
    'pub_date',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _starDateMeta = const VerificationMeta(
    'starDate',
  );
  @override
  late final GeneratedColumn<int> starDate = GeneratedColumn<int>(
    'star_date',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    origin,
    sort,
    title,
    link,
    description,
    image,
    content,
    variable,
    pubDate,
    starDate,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rss_stars';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssStar> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('sort')) {
      context.handle(
        _sortMeta,
        sort.isAcceptableOrUnknown(data['sort']!, _sortMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    } else if (isInserting) {
      context.missing(_linkMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('image')) {
      context.handle(
        _imageMeta,
        image.isAcceptableOrUnknown(data['image']!, _imageMeta),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('pub_date')) {
      context.handle(
        _pubDateMeta,
        pubDate.isAcceptableOrUnknown(data['pub_date']!, _pubDateMeta),
      );
    }
    if (data.containsKey('star_date')) {
      context.handle(
        _starDateMeta,
        starDate.isAcceptableOrUnknown(data['star_date']!, _starDateMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RssStar map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssStar(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      sort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      image: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      pubDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pub_date'],
      )!,
      starDate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}star_date'],
      )!,
    );
  }

  @override
  $RssStarsTable createAlias(String alias) {
    return $RssStarsTable(attachedDatabase, alias);
  }
}

class RssStar extends DataClass implements Insertable<RssStar> {
  final int id;
  final String origin;
  final String? sort;
  final String title;
  final String link;
  final String? description;
  final String? image;
  final String? content;
  final String? variable;
  final int pubDate;
  final int starDate;
  const RssStar({
    required this.id,
    required this.origin,
    this.sort,
    required this.title,
    required this.link,
    this.description,
    this.image,
    this.content,
    this.variable,
    required this.pubDate,
    required this.starDate,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['origin'] = Variable<String>(origin);
    if (!nullToAbsent || sort != null) {
      map['sort'] = Variable<String>(sort);
    }
    map['title'] = Variable<String>(title);
    map['link'] = Variable<String>(link);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || image != null) {
      map['image'] = Variable<String>(image);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    map['pub_date'] = Variable<int>(pubDate);
    map['star_date'] = Variable<int>(starDate);
    return map;
  }

  RssStarsCompanion toCompanion(bool nullToAbsent) {
    return RssStarsCompanion(
      id: Value(id),
      origin: Value(origin),
      sort: sort == null && nullToAbsent ? const Value.absent() : Value(sort),
      title: Value(title),
      link: Value(link),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      image: image == null && nullToAbsent
          ? const Value.absent()
          : Value(image),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      pubDate: Value(pubDate),
      starDate: Value(starDate),
    );
  }

  factory RssStar.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssStar(
      id: serializer.fromJson<int>(json['id']),
      origin: serializer.fromJson<String>(json['origin']),
      sort: serializer.fromJson<String?>(json['sort']),
      title: serializer.fromJson<String>(json['title']),
      link: serializer.fromJson<String>(json['link']),
      description: serializer.fromJson<String?>(json['description']),
      image: serializer.fromJson<String?>(json['image']),
      content: serializer.fromJson<String?>(json['content']),
      variable: serializer.fromJson<String?>(json['variable']),
      pubDate: serializer.fromJson<int>(json['pubDate']),
      starDate: serializer.fromJson<int>(json['starDate']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'origin': serializer.toJson<String>(origin),
      'sort': serializer.toJson<String?>(sort),
      'title': serializer.toJson<String>(title),
      'link': serializer.toJson<String>(link),
      'description': serializer.toJson<String?>(description),
      'image': serializer.toJson<String?>(image),
      'content': serializer.toJson<String?>(content),
      'variable': serializer.toJson<String?>(variable),
      'pubDate': serializer.toJson<int>(pubDate),
      'starDate': serializer.toJson<int>(starDate),
    };
  }

  RssStar copyWith({
    int? id,
    String? origin,
    Value<String?> sort = const Value.absent(),
    String? title,
    String? link,
    Value<String?> description = const Value.absent(),
    Value<String?> image = const Value.absent(),
    Value<String?> content = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    int? pubDate,
    int? starDate,
  }) => RssStar(
    id: id ?? this.id,
    origin: origin ?? this.origin,
    sort: sort.present ? sort.value : this.sort,
    title: title ?? this.title,
    link: link ?? this.link,
    description: description.present ? description.value : this.description,
    image: image.present ? image.value : this.image,
    content: content.present ? content.value : this.content,
    variable: variable.present ? variable.value : this.variable,
    pubDate: pubDate ?? this.pubDate,
    starDate: starDate ?? this.starDate,
  );
  RssStar copyWithCompanion(RssStarsCompanion data) {
    return RssStar(
      id: data.id.present ? data.id.value : this.id,
      origin: data.origin.present ? data.origin.value : this.origin,
      sort: data.sort.present ? data.sort.value : this.sort,
      title: data.title.present ? data.title.value : this.title,
      link: data.link.present ? data.link.value : this.link,
      description: data.description.present
          ? data.description.value
          : this.description,
      image: data.image.present ? data.image.value : this.image,
      content: data.content.present ? data.content.value : this.content,
      variable: data.variable.present ? data.variable.value : this.variable,
      pubDate: data.pubDate.present ? data.pubDate.value : this.pubDate,
      starDate: data.starDate.present ? data.starDate.value : this.starDate,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssStar(')
          ..write('id: $id, ')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('link: $link, ')
          ..write('description: $description, ')
          ..write('image: $image, ')
          ..write('content: $content, ')
          ..write('variable: $variable, ')
          ..write('pubDate: $pubDate, ')
          ..write('starDate: $starDate')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    origin,
    sort,
    title,
    link,
    description,
    image,
    content,
    variable,
    pubDate,
    starDate,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssStar &&
          other.id == this.id &&
          other.origin == this.origin &&
          other.sort == this.sort &&
          other.title == this.title &&
          other.link == this.link &&
          other.description == this.description &&
          other.image == this.image &&
          other.content == this.content &&
          other.variable == this.variable &&
          other.pubDate == this.pubDate &&
          other.starDate == this.starDate);
}

class RssStarsCompanion extends UpdateCompanion<RssStar> {
  final Value<int> id;
  final Value<String> origin;
  final Value<String?> sort;
  final Value<String> title;
  final Value<String> link;
  final Value<String?> description;
  final Value<String?> image;
  final Value<String?> content;
  final Value<String?> variable;
  final Value<int> pubDate;
  final Value<int> starDate;
  const RssStarsCompanion({
    this.id = const Value.absent(),
    this.origin = const Value.absent(),
    this.sort = const Value.absent(),
    this.title = const Value.absent(),
    this.link = const Value.absent(),
    this.description = const Value.absent(),
    this.image = const Value.absent(),
    this.content = const Value.absent(),
    this.variable = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.starDate = const Value.absent(),
  });
  RssStarsCompanion.insert({
    this.id = const Value.absent(),
    required String origin,
    this.sort = const Value.absent(),
    required String title,
    required String link,
    this.description = const Value.absent(),
    this.image = const Value.absent(),
    this.content = const Value.absent(),
    this.variable = const Value.absent(),
    this.pubDate = const Value.absent(),
    this.starDate = const Value.absent(),
  }) : origin = Value(origin),
       title = Value(title),
       link = Value(link);
  static Insertable<RssStar> custom({
    Expression<int>? id,
    Expression<String>? origin,
    Expression<String>? sort,
    Expression<String>? title,
    Expression<String>? link,
    Expression<String>? description,
    Expression<String>? image,
    Expression<String>? content,
    Expression<String>? variable,
    Expression<int>? pubDate,
    Expression<int>? starDate,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (origin != null) 'origin': origin,
      if (sort != null) 'sort': sort,
      if (title != null) 'title': title,
      if (link != null) 'link': link,
      if (description != null) 'description': description,
      if (image != null) 'image': image,
      if (content != null) 'content': content,
      if (variable != null) 'variable': variable,
      if (pubDate != null) 'pub_date': pubDate,
      if (starDate != null) 'star_date': starDate,
    });
  }

  RssStarsCompanion copyWith({
    Value<int>? id,
    Value<String>? origin,
    Value<String?>? sort,
    Value<String>? title,
    Value<String>? link,
    Value<String?>? description,
    Value<String?>? image,
    Value<String?>? content,
    Value<String?>? variable,
    Value<int>? pubDate,
    Value<int>? starDate,
  }) {
    return RssStarsCompanion(
      id: id ?? this.id,
      origin: origin ?? this.origin,
      sort: sort ?? this.sort,
      title: title ?? this.title,
      link: link ?? this.link,
      description: description ?? this.description,
      image: image ?? this.image,
      content: content ?? this.content,
      variable: variable ?? this.variable,
      pubDate: pubDate ?? this.pubDate,
      starDate: starDate ?? this.starDate,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (sort.present) {
      map['sort'] = Variable<String>(sort.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (image.present) {
      map['image'] = Variable<String>(image.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (pubDate.present) {
      map['pub_date'] = Variable<int>(pubDate.value);
    }
    if (starDate.present) {
      map['star_date'] = Variable<int>(starDate.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssStarsCompanion(')
          ..write('id: $id, ')
          ..write('origin: $origin, ')
          ..write('sort: $sort, ')
          ..write('title: $title, ')
          ..write('link: $link, ')
          ..write('description: $description, ')
          ..write('image: $image, ')
          ..write('content: $content, ')
          ..write('variable: $variable, ')
          ..write('pubDate: $pubDate, ')
          ..write('starDate: $starDate')
          ..write(')'))
        .toString();
  }
}

class $RssReadRecordsTable extends RssReadRecords
    with TableInfo<$RssReadRecordsTable, RssReadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RssReadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _originMeta = const VerificationMeta('origin');
  @override
  late final GeneratedColumn<String> origin = GeneratedColumn<String>(
    'origin',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _linkMeta = const VerificationMeta('link');
  @override
  late final GeneratedColumn<String> link = GeneratedColumn<String>(
    'link',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [origin, link];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rss_read_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<RssReadRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('origin')) {
      context.handle(
        _originMeta,
        origin.isAcceptableOrUnknown(data['origin']!, _originMeta),
      );
    } else if (isInserting) {
      context.missing(_originMeta);
    }
    if (data.containsKey('link')) {
      context.handle(
        _linkMeta,
        link.isAcceptableOrUnknown(data['link']!, _linkMeta),
      );
    } else if (isInserting) {
      context.missing(_linkMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {origin, link};
  @override
  RssReadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RssReadRecord(
      origin: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin'],
      )!,
      link: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}link'],
      )!,
    );
  }

  @override
  $RssReadRecordsTable createAlias(String alias) {
    return $RssReadRecordsTable(attachedDatabase, alias);
  }
}

class RssReadRecord extends DataClass implements Insertable<RssReadRecord> {
  final String origin;
  final String link;
  const RssReadRecord({required this.origin, required this.link});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['origin'] = Variable<String>(origin);
    map['link'] = Variable<String>(link);
    return map;
  }

  RssReadRecordsCompanion toCompanion(bool nullToAbsent) {
    return RssReadRecordsCompanion(origin: Value(origin), link: Value(link));
  }

  factory RssReadRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RssReadRecord(
      origin: serializer.fromJson<String>(json['origin']),
      link: serializer.fromJson<String>(json['link']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'origin': serializer.toJson<String>(origin),
      'link': serializer.toJson<String>(link),
    };
  }

  RssReadRecord copyWith({String? origin, String? link}) =>
      RssReadRecord(origin: origin ?? this.origin, link: link ?? this.link);
  RssReadRecord copyWithCompanion(RssReadRecordsCompanion data) {
    return RssReadRecord(
      origin: data.origin.present ? data.origin.value : this.origin,
      link: data.link.present ? data.link.value : this.link,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RssReadRecord(')
          ..write('origin: $origin, ')
          ..write('link: $link')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(origin, link);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RssReadRecord &&
          other.origin == this.origin &&
          other.link == this.link);
}

class RssReadRecordsCompanion extends UpdateCompanion<RssReadRecord> {
  final Value<String> origin;
  final Value<String> link;
  final Value<int> rowid;
  const RssReadRecordsCompanion({
    this.origin = const Value.absent(),
    this.link = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RssReadRecordsCompanion.insert({
    required String origin,
    required String link,
    this.rowid = const Value.absent(),
  }) : origin = Value(origin),
       link = Value(link);
  static Insertable<RssReadRecord> custom({
    Expression<String>? origin,
    Expression<String>? link,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (origin != null) 'origin': origin,
      if (link != null) 'link': link,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RssReadRecordsCompanion copyWith({
    Value<String>? origin,
    Value<String>? link,
    Value<int>? rowid,
  }) {
    return RssReadRecordsCompanion(
      origin: origin ?? this.origin,
      link: link ?? this.link,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (origin.present) {
      map['origin'] = Variable<String>(origin.value);
    }
    if (link.present) {
      map['link'] = Variable<String>(link.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RssReadRecordsCompanion(')
          ..write('origin: $origin, ')
          ..write('link: $link, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TxtTocRulesTable extends TxtTocRules
    with TableInfo<$TxtTocRulesTable, TxtTocRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TxtTocRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ruleMeta = const VerificationMeta('rule');
  @override
  late final GeneratedColumn<String> rule = GeneratedColumn<String>(
    'rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isEnabledMeta = const VerificationMeta(
    'isEnabled',
  );
  @override
  late final GeneratedColumn<bool> isEnabled = GeneratedColumn<bool>(
    'is_enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _scopeMeta = const VerificationMeta('scope');
  @override
  late final GeneratedColumn<String> scope = GeneratedColumn<String>(
    'scope',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<int> sourceId = GeneratedColumn<int>(
    'source_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _exampleMeta = const VerificationMeta(
    'example',
  );
  @override
  late final GeneratedColumn<String> example = GeneratedColumn<String>(
    'example',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serialNumberMeta = const VerificationMeta(
    'serialNumber',
  );
  @override
  late final GeneratedColumn<int> serialNumber = GeneratedColumn<int>(
    'serial_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    name,
    rule,
    isEnabled,
    scope,
    sourceId,
    example,
    serialNumber,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'txt_toc_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<TxtTocRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('rule')) {
      context.handle(
        _ruleMeta,
        rule.isAcceptableOrUnknown(data['rule']!, _ruleMeta),
      );
    }
    if (data.containsKey('is_enabled')) {
      context.handle(
        _isEnabledMeta,
        isEnabled.isAcceptableOrUnknown(data['is_enabled']!, _isEnabledMeta),
      );
    }
    if (data.containsKey('scope')) {
      context.handle(
        _scopeMeta,
        scope.isAcceptableOrUnknown(data['scope']!, _scopeMeta),
      );
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    }
    if (data.containsKey('example')) {
      context.handle(
        _exampleMeta,
        example.isAcceptableOrUnknown(data['example']!, _exampleMeta),
      );
    }
    if (data.containsKey('serial_number')) {
      context.handle(
        _serialNumberMeta,
        serialNumber.isAcceptableOrUnknown(
          data['serial_number']!,
          _serialNumberMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  TxtTocRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TxtTocRule(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      rule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule'],
      ),
      isEnabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_enabled'],
      )!,
      scope: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope'],
      ),
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}source_id'],
      ),
      example: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}example'],
      ),
      serialNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}serial_number'],
      )!,
    );
  }

  @override
  $TxtTocRulesTable createAlias(String alias) {
    return $TxtTocRulesTable(attachedDatabase, alias);
  }
}

class TxtTocRule extends DataClass implements Insertable<TxtTocRule> {
  final String name;
  final String? rule;
  final bool isEnabled;
  final String? scope;
  final int? sourceId;
  final String? example;
  final int serialNumber;
  const TxtTocRule({
    required this.name,
    this.rule,
    required this.isEnabled,
    this.scope,
    this.sourceId,
    this.example,
    required this.serialNumber,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || rule != null) {
      map['rule'] = Variable<String>(rule);
    }
    map['is_enabled'] = Variable<bool>(isEnabled);
    if (!nullToAbsent || scope != null) {
      map['scope'] = Variable<String>(scope);
    }
    if (!nullToAbsent || sourceId != null) {
      map['source_id'] = Variable<int>(sourceId);
    }
    if (!nullToAbsent || example != null) {
      map['example'] = Variable<String>(example);
    }
    map['serial_number'] = Variable<int>(serialNumber);
    return map;
  }

  TxtTocRulesCompanion toCompanion(bool nullToAbsent) {
    return TxtTocRulesCompanion(
      name: Value(name),
      rule: rule == null && nullToAbsent ? const Value.absent() : Value(rule),
      isEnabled: Value(isEnabled),
      scope: scope == null && nullToAbsent
          ? const Value.absent()
          : Value(scope),
      sourceId: sourceId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceId),
      example: example == null && nullToAbsent
          ? const Value.absent()
          : Value(example),
      serialNumber: Value(serialNumber),
    );
  }

  factory TxtTocRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TxtTocRule(
      name: serializer.fromJson<String>(json['name']),
      rule: serializer.fromJson<String?>(json['rule']),
      isEnabled: serializer.fromJson<bool>(json['isEnabled']),
      scope: serializer.fromJson<String?>(json['scope']),
      sourceId: serializer.fromJson<int?>(json['sourceId']),
      example: serializer.fromJson<String?>(json['example']),
      serialNumber: serializer.fromJson<int>(json['serialNumber']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'rule': serializer.toJson<String?>(rule),
      'isEnabled': serializer.toJson<bool>(isEnabled),
      'scope': serializer.toJson<String?>(scope),
      'sourceId': serializer.toJson<int?>(sourceId),
      'example': serializer.toJson<String?>(example),
      'serialNumber': serializer.toJson<int>(serialNumber),
    };
  }

  TxtTocRule copyWith({
    String? name,
    Value<String?> rule = const Value.absent(),
    bool? isEnabled,
    Value<String?> scope = const Value.absent(),
    Value<int?> sourceId = const Value.absent(),
    Value<String?> example = const Value.absent(),
    int? serialNumber,
  }) => TxtTocRule(
    name: name ?? this.name,
    rule: rule.present ? rule.value : this.rule,
    isEnabled: isEnabled ?? this.isEnabled,
    scope: scope.present ? scope.value : this.scope,
    sourceId: sourceId.present ? sourceId.value : this.sourceId,
    example: example.present ? example.value : this.example,
    serialNumber: serialNumber ?? this.serialNumber,
  );
  TxtTocRule copyWithCompanion(TxtTocRulesCompanion data) {
    return TxtTocRule(
      name: data.name.present ? data.name.value : this.name,
      rule: data.rule.present ? data.rule.value : this.rule,
      isEnabled: data.isEnabled.present ? data.isEnabled.value : this.isEnabled,
      scope: data.scope.present ? data.scope.value : this.scope,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      example: data.example.present ? data.example.value : this.example,
      serialNumber: data.serialNumber.present
          ? data.serialNumber.value
          : this.serialNumber,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TxtTocRule(')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('scope: $scope, ')
          ..write('sourceId: $sourceId, ')
          ..write('example: $example, ')
          ..write('serialNumber: $serialNumber')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    name,
    rule,
    isEnabled,
    scope,
    sourceId,
    example,
    serialNumber,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TxtTocRule &&
          other.name == this.name &&
          other.rule == this.rule &&
          other.isEnabled == this.isEnabled &&
          other.scope == this.scope &&
          other.sourceId == this.sourceId &&
          other.example == this.example &&
          other.serialNumber == this.serialNumber);
}

class TxtTocRulesCompanion extends UpdateCompanion<TxtTocRule> {
  final Value<String> name;
  final Value<String?> rule;
  final Value<bool> isEnabled;
  final Value<String?> scope;
  final Value<int?> sourceId;
  final Value<String?> example;
  final Value<int> serialNumber;
  final Value<int> rowid;
  const TxtTocRulesCompanion({
    this.name = const Value.absent(),
    this.rule = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.scope = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.example = const Value.absent(),
    this.serialNumber = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TxtTocRulesCompanion.insert({
    required String name,
    this.rule = const Value.absent(),
    this.isEnabled = const Value.absent(),
    this.scope = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.example = const Value.absent(),
    this.serialNumber = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : name = Value(name);
  static Insertable<TxtTocRule> custom({
    Expression<String>? name,
    Expression<String>? rule,
    Expression<bool>? isEnabled,
    Expression<String>? scope,
    Expression<int>? sourceId,
    Expression<String>? example,
    Expression<int>? serialNumber,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (rule != null) 'rule': rule,
      if (isEnabled != null) 'is_enabled': isEnabled,
      if (scope != null) 'scope': scope,
      if (sourceId != null) 'source_id': sourceId,
      if (example != null) 'example': example,
      if (serialNumber != null) 'serial_number': serialNumber,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TxtTocRulesCompanion copyWith({
    Value<String>? name,
    Value<String?>? rule,
    Value<bool>? isEnabled,
    Value<String?>? scope,
    Value<int?>? sourceId,
    Value<String?>? example,
    Value<int>? serialNumber,
    Value<int>? rowid,
  }) {
    return TxtTocRulesCompanion(
      name: name ?? this.name,
      rule: rule ?? this.rule,
      isEnabled: isEnabled ?? this.isEnabled,
      scope: scope ?? this.scope,
      sourceId: sourceId ?? this.sourceId,
      example: example ?? this.example,
      serialNumber: serialNumber ?? this.serialNumber,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rule.present) {
      map['rule'] = Variable<String>(rule.value);
    }
    if (isEnabled.present) {
      map['is_enabled'] = Variable<bool>(isEnabled.value);
    }
    if (scope.present) {
      map['scope'] = Variable<String>(scope.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<int>(sourceId.value);
    }
    if (example.present) {
      map['example'] = Variable<String>(example.value);
    }
    if (serialNumber.present) {
      map['serial_number'] = Variable<int>(serialNumber.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TxtTocRulesCompanion(')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('isEnabled: $isEnabled, ')
          ..write('scope: $scope, ')
          ..write('sourceId: $sourceId, ')
          ..write('example: $example, ')
          ..write('serialNumber: $serialNumber, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReadRecordsTable extends ReadRecords
    with TableInfo<$ReadRecordsTable, ReadRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readTimeMeta = const VerificationMeta(
    'readTime',
  );
  @override
  late final GeneratedColumn<int> readTime = GeneratedColumn<int>(
    'read_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _readChapterMeta = const VerificationMeta(
    'readChapter',
  );
  @override
  late final GeneratedColumn<int> readChapter = GeneratedColumn<int>(
    'read_chapter',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _readPageMeta = const VerificationMeta(
    'readPage',
  );
  @override
  late final GeneratedColumn<int> readPage = GeneratedColumn<int>(
    'read_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookUrl,
    readTime,
    readChapter,
    readPage,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'read_records';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadRecord> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_bookUrlMeta);
    }
    if (data.containsKey('read_time')) {
      context.handle(
        _readTimeMeta,
        readTime.isAcceptableOrUnknown(data['read_time']!, _readTimeMeta),
      );
    }
    if (data.containsKey('read_chapter')) {
      context.handle(
        _readChapterMeta,
        readChapter.isAcceptableOrUnknown(
          data['read_chapter']!,
          _readChapterMeta,
        ),
      );
    }
    if (data.containsKey('read_page')) {
      context.handle(
        _readPageMeta,
        readPage.isAcceptableOrUnknown(data['read_page']!, _readPageMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookUrl};
  @override
  ReadRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadRecord(
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      )!,
      readTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_time'],
      )!,
      readChapter: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_chapter'],
      )!,
      readPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_page'],
      )!,
    );
  }

  @override
  $ReadRecordsTable createAlias(String alias) {
    return $ReadRecordsTable(attachedDatabase, alias);
  }
}

class ReadRecord extends DataClass implements Insertable<ReadRecord> {
  final String bookUrl;
  final int readTime;
  final int readChapter;
  final int readPage;
  const ReadRecord({
    required this.bookUrl,
    required this.readTime,
    required this.readChapter,
    required this.readPage,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_url'] = Variable<String>(bookUrl);
    map['read_time'] = Variable<int>(readTime);
    map['read_chapter'] = Variable<int>(readChapter);
    map['read_page'] = Variable<int>(readPage);
    return map;
  }

  ReadRecordsCompanion toCompanion(bool nullToAbsent) {
    return ReadRecordsCompanion(
      bookUrl: Value(bookUrl),
      readTime: Value(readTime),
      readChapter: Value(readChapter),
      readPage: Value(readPage),
    );
  }

  factory ReadRecord.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadRecord(
      bookUrl: serializer.fromJson<String>(json['bookUrl']),
      readTime: serializer.fromJson<int>(json['readTime']),
      readChapter: serializer.fromJson<int>(json['readChapter']),
      readPage: serializer.fromJson<int>(json['readPage']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookUrl': serializer.toJson<String>(bookUrl),
      'readTime': serializer.toJson<int>(readTime),
      'readChapter': serializer.toJson<int>(readChapter),
      'readPage': serializer.toJson<int>(readPage),
    };
  }

  ReadRecord copyWith({
    String? bookUrl,
    int? readTime,
    int? readChapter,
    int? readPage,
  }) => ReadRecord(
    bookUrl: bookUrl ?? this.bookUrl,
    readTime: readTime ?? this.readTime,
    readChapter: readChapter ?? this.readChapter,
    readPage: readPage ?? this.readPage,
  );
  ReadRecord copyWithCompanion(ReadRecordsCompanion data) {
    return ReadRecord(
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      readTime: data.readTime.present ? data.readTime.value : this.readTime,
      readChapter: data.readChapter.present
          ? data.readChapter.value
          : this.readChapter,
      readPage: data.readPage.present ? data.readPage.value : this.readPage,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadRecord(')
          ..write('bookUrl: $bookUrl, ')
          ..write('readTime: $readTime, ')
          ..write('readChapter: $readChapter, ')
          ..write('readPage: $readPage')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookUrl, readTime, readChapter, readPage);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadRecord &&
          other.bookUrl == this.bookUrl &&
          other.readTime == this.readTime &&
          other.readChapter == this.readChapter &&
          other.readPage == this.readPage);
}

class ReadRecordsCompanion extends UpdateCompanion<ReadRecord> {
  final Value<String> bookUrl;
  final Value<int> readTime;
  final Value<int> readChapter;
  final Value<int> readPage;
  final Value<int> rowid;
  const ReadRecordsCompanion({
    this.bookUrl = const Value.absent(),
    this.readTime = const Value.absent(),
    this.readChapter = const Value.absent(),
    this.readPage = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ReadRecordsCompanion.insert({
    required String bookUrl,
    this.readTime = const Value.absent(),
    this.readChapter = const Value.absent(),
    this.readPage = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookUrl = Value(bookUrl);
  static Insertable<ReadRecord> custom({
    Expression<String>? bookUrl,
    Expression<int>? readTime,
    Expression<int>? readChapter,
    Expression<int>? readPage,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookUrl != null) 'book_url': bookUrl,
      if (readTime != null) 'read_time': readTime,
      if (readChapter != null) 'read_chapter': readChapter,
      if (readPage != null) 'read_page': readPage,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ReadRecordsCompanion copyWith({
    Value<String>? bookUrl,
    Value<int>? readTime,
    Value<int>? readChapter,
    Value<int>? readPage,
    Value<int>? rowid,
  }) {
    return ReadRecordsCompanion(
      bookUrl: bookUrl ?? this.bookUrl,
      readTime: readTime ?? this.readTime,
      readChapter: readChapter ?? this.readChapter,
      readPage: readPage ?? this.readPage,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (readTime.present) {
      map['read_time'] = Variable<int>(readTime.value);
    }
    if (readChapter.present) {
      map['read_chapter'] = Variable<int>(readChapter.value);
    }
    if (readPage.present) {
      map['read_page'] = Variable<int>(readPage.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadRecordsCompanion(')
          ..write('bookUrl: $bookUrl, ')
          ..write('readTime: $readTime, ')
          ..write('readChapter: $readChapter, ')
          ..write('readPage: $readPage, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HttpTTSTable extends HttpTTS with TableInfo<$HttpTTSTable, HttpTtsData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HttpTTSTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _urlMeta = const VerificationMeta('url');
  @override
  late final GeneratedColumn<String> url = GeneratedColumn<String>(
    'url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    name,
    url,
    contentType,
    body,
    lastUpdateTime,
    enabled,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'http_t_t_s';
  @override
  VerificationContext validateIntegrity(
    Insertable<HttpTtsData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('url')) {
      context.handle(
        _urlMeta,
        url.isAcceptableOrUnknown(data['url']!, _urlMeta),
      );
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  HttpTtsData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HttpTtsData(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      url: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}url'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      ),
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      ),
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $HttpTTSTable createAlias(String alias) {
    return $HttpTTSTable(attachedDatabase, alias);
  }
}

class HttpTtsData extends DataClass implements Insertable<HttpTtsData> {
  final String name;
  final String url;
  final String? contentType;
  final String? body;
  final int lastUpdateTime;
  final bool enabled;
  final String? variable;
  const HttpTtsData({
    required this.name,
    required this.url,
    this.contentType,
    this.body,
    required this.lastUpdateTime,
    required this.enabled,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['url'] = Variable<String>(url);
    if (!nullToAbsent || contentType != null) {
      map['content_type'] = Variable<String>(contentType);
    }
    if (!nullToAbsent || body != null) {
      map['body'] = Variable<String>(body);
    }
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  HttpTTSCompanion toCompanion(bool nullToAbsent) {
    return HttpTTSCompanion(
      name: Value(name),
      url: Value(url),
      contentType: contentType == null && nullToAbsent
          ? const Value.absent()
          : Value(contentType),
      body: body == null && nullToAbsent ? const Value.absent() : Value(body),
      lastUpdateTime: Value(lastUpdateTime),
      enabled: Value(enabled),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory HttpTtsData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HttpTtsData(
      name: serializer.fromJson<String>(json['name']),
      url: serializer.fromJson<String>(json['url']),
      contentType: serializer.fromJson<String?>(json['contentType']),
      body: serializer.fromJson<String?>(json['body']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'url': serializer.toJson<String>(url),
      'contentType': serializer.toJson<String?>(contentType),
      'body': serializer.toJson<String?>(body),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'enabled': serializer.toJson<bool>(enabled),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  HttpTtsData copyWith({
    String? name,
    String? url,
    Value<String?> contentType = const Value.absent(),
    Value<String?> body = const Value.absent(),
    int? lastUpdateTime,
    bool? enabled,
    Value<String?> variable = const Value.absent(),
  }) => HttpTtsData(
    name: name ?? this.name,
    url: url ?? this.url,
    contentType: contentType.present ? contentType.value : this.contentType,
    body: body.present ? body.value : this.body,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    enabled: enabled ?? this.enabled,
    variable: variable.present ? variable.value : this.variable,
  );
  HttpTtsData copyWithCompanion(HttpTTSCompanion data) {
    return HttpTtsData(
      name: data.name.present ? data.name.value : this.name,
      url: data.url.present ? data.url.value : this.url,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      body: data.body.present ? data.body.value : this.body,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HttpTtsData(')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('contentType: $contentType, ')
          ..write('body: $body, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    name,
    url,
    contentType,
    body,
    lastUpdateTime,
    enabled,
    variable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HttpTtsData &&
          other.name == this.name &&
          other.url == this.url &&
          other.contentType == this.contentType &&
          other.body == this.body &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.enabled == this.enabled &&
          other.variable == this.variable);
}

class HttpTTSCompanion extends UpdateCompanion<HttpTtsData> {
  final Value<String> name;
  final Value<String> url;
  final Value<String?> contentType;
  final Value<String?> body;
  final Value<int> lastUpdateTime;
  final Value<bool> enabled;
  final Value<String?> variable;
  final Value<int> rowid;
  const HttpTTSCompanion({
    this.name = const Value.absent(),
    this.url = const Value.absent(),
    this.contentType = const Value.absent(),
    this.body = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HttpTTSCompanion.insert({
    required String name,
    this.url = const Value.absent(),
    this.contentType = const Value.absent(),
    this.body = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : name = Value(name);
  static Insertable<HttpTtsData> custom({
    Expression<String>? name,
    Expression<String>? url,
    Expression<String>? contentType,
    Expression<String>? body,
    Expression<int>? lastUpdateTime,
    Expression<bool>? enabled,
    Expression<String>? variable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (url != null) 'url': url,
      if (contentType != null) 'content_type': contentType,
      if (body != null) 'body': body,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (enabled != null) 'enabled': enabled,
      if (variable != null) 'variable': variable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HttpTTSCompanion copyWith({
    Value<String>? name,
    Value<String>? url,
    Value<String?>? contentType,
    Value<String?>? body,
    Value<int>? lastUpdateTime,
    Value<bool>? enabled,
    Value<String?>? variable,
    Value<int>? rowid,
  }) {
    return HttpTTSCompanion(
      name: name ?? this.name,
      url: url ?? this.url,
      contentType: contentType ?? this.contentType,
      body: body ?? this.body,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (url.present) {
      map['url'] = Variable<String>(url.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HttpTTSCompanion(')
          ..write('name: $name, ')
          ..write('url: $url, ')
          ..write('contentType: $contentType, ')
          ..write('body: $body, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachesTable extends Caches with TableInfo<$CachesTable, Cache> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _deadlineMeta = const VerificationMeta(
    'deadline',
  );
  @override
  late final GeneratedColumn<int> deadline = GeneratedColumn<int>(
    'deadline',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bookUrlMeta = const VerificationMeta(
    'bookUrl',
  );
  @override
  late final GeneratedColumn<String> bookUrl = GeneratedColumn<String>(
    'book_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastAccessAtMeta = const VerificationMeta(
    'lastAccessAt',
  );
  @override
  late final GeneratedColumn<int> lastAccessAt = GeneratedColumn<int>(
    'last_access_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    key,
    value,
    deadline,
    bookUrl,
    kind,
    lastAccessAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'caches';
  @override
  VerificationContext validateIntegrity(
    Insertable<Cache> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    }
    if (data.containsKey('deadline')) {
      context.handle(
        _deadlineMeta,
        deadline.isAcceptableOrUnknown(data['deadline']!, _deadlineMeta),
      );
    }
    if (data.containsKey('book_url')) {
      context.handle(
        _bookUrlMeta,
        bookUrl.isAcceptableOrUnknown(data['book_url']!, _bookUrlMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('last_access_at')) {
      context.handle(
        _lastAccessAtMeta,
        lastAccessAt.isAcceptableOrUnknown(
          data['last_access_at']!,
          _lastAccessAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  Cache map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Cache(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      ),
      deadline: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deadline'],
      )!,
      bookUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_url'],
      ),
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      lastAccessAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_access_at'],
      ),
    );
  }

  @override
  $CachesTable createAlias(String alias) {
    return $CachesTable(attachedDatabase, alias);
  }
}

class Cache extends DataClass implements Insertable<Cache> {
  final String key;
  final String? value;
  final int deadline;

  /// 所属书籍的 bookUrl（明文）。历史数据与无主键关联的缓存（如 Web 服务
  /// 全局键）为 NULL——NULL 行永不参与自动清理。
  final String? bookUrl;

  /// 缓存类别：content / toc / rawHtml / image / wordcount / webbind /
  /// snapshot / chapterSnapshot。决定是否纳入自动清理范围。
  final String? kind;

  /// 最后一次命中读取的时间（毫秒）。自动清理的保留期以此为基准，
  /// 而不是创建时间。
  final int? lastAccessAt;
  const Cache({
    required this.key,
    this.value,
    required this.deadline,
    this.bookUrl,
    this.kind,
    this.lastAccessAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    if (!nullToAbsent || value != null) {
      map['value'] = Variable<String>(value);
    }
    map['deadline'] = Variable<int>(deadline);
    if (!nullToAbsent || bookUrl != null) {
      map['book_url'] = Variable<String>(bookUrl);
    }
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    if (!nullToAbsent || lastAccessAt != null) {
      map['last_access_at'] = Variable<int>(lastAccessAt);
    }
    return map;
  }

  CachesCompanion toCompanion(bool nullToAbsent) {
    return CachesCompanion(
      key: Value(key),
      value: value == null && nullToAbsent
          ? const Value.absent()
          : Value(value),
      deadline: Value(deadline),
      bookUrl: bookUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(bookUrl),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      lastAccessAt: lastAccessAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAccessAt),
    );
  }

  factory Cache.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Cache(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String?>(json['value']),
      deadline: serializer.fromJson<int>(json['deadline']),
      bookUrl: serializer.fromJson<String?>(json['bookUrl']),
      kind: serializer.fromJson<String?>(json['kind']),
      lastAccessAt: serializer.fromJson<int?>(json['lastAccessAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String?>(value),
      'deadline': serializer.toJson<int>(deadline),
      'bookUrl': serializer.toJson<String?>(bookUrl),
      'kind': serializer.toJson<String?>(kind),
      'lastAccessAt': serializer.toJson<int?>(lastAccessAt),
    };
  }

  Cache copyWith({
    String? key,
    Value<String?> value = const Value.absent(),
    int? deadline,
    Value<String?> bookUrl = const Value.absent(),
    Value<String?> kind = const Value.absent(),
    Value<int?> lastAccessAt = const Value.absent(),
  }) => Cache(
    key: key ?? this.key,
    value: value.present ? value.value : this.value,
    deadline: deadline ?? this.deadline,
    bookUrl: bookUrl.present ? bookUrl.value : this.bookUrl,
    kind: kind.present ? kind.value : this.kind,
    lastAccessAt: lastAccessAt.present ? lastAccessAt.value : this.lastAccessAt,
  );
  Cache copyWithCompanion(CachesCompanion data) {
    return Cache(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      deadline: data.deadline.present ? data.deadline.value : this.deadline,
      bookUrl: data.bookUrl.present ? data.bookUrl.value : this.bookUrl,
      kind: data.kind.present ? data.kind.value : this.kind,
      lastAccessAt: data.lastAccessAt.present
          ? data.lastAccessAt.value
          : this.lastAccessAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Cache(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('deadline: $deadline, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('kind: $kind, ')
          ..write('lastAccessAt: $lastAccessAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(key, value, deadline, bookUrl, kind, lastAccessAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cache &&
          other.key == this.key &&
          other.value == this.value &&
          other.deadline == this.deadline &&
          other.bookUrl == this.bookUrl &&
          other.kind == this.kind &&
          other.lastAccessAt == this.lastAccessAt);
}

class CachesCompanion extends UpdateCompanion<Cache> {
  final Value<String> key;
  final Value<String?> value;
  final Value<int> deadline;
  final Value<String?> bookUrl;
  final Value<String?> kind;
  final Value<int?> lastAccessAt;
  final Value<int> rowid;
  const CachesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.deadline = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.kind = const Value.absent(),
    this.lastAccessAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachesCompanion.insert({
    required String key,
    this.value = const Value.absent(),
    this.deadline = const Value.absent(),
    this.bookUrl = const Value.absent(),
    this.kind = const Value.absent(),
    this.lastAccessAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : key = Value(key);
  static Insertable<Cache> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? deadline,
    Expression<String>? bookUrl,
    Expression<String>? kind,
    Expression<int>? lastAccessAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (deadline != null) 'deadline': deadline,
      if (bookUrl != null) 'book_url': bookUrl,
      if (kind != null) 'kind': kind,
      if (lastAccessAt != null) 'last_access_at': lastAccessAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachesCompanion copyWith({
    Value<String>? key,
    Value<String?>? value,
    Value<int>? deadline,
    Value<String?>? bookUrl,
    Value<String?>? kind,
    Value<int?>? lastAccessAt,
    Value<int>? rowid,
  }) {
    return CachesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      deadline: deadline ?? this.deadline,
      bookUrl: bookUrl ?? this.bookUrl,
      kind: kind ?? this.kind,
      lastAccessAt: lastAccessAt ?? this.lastAccessAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (deadline.present) {
      map['deadline'] = Variable<int>(deadline.value);
    }
    if (bookUrl.present) {
      map['book_url'] = Variable<String>(bookUrl.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (lastAccessAt.present) {
      map['last_access_at'] = Variable<int>(lastAccessAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('deadline: $deadline, ')
          ..write('bookUrl: $bookUrl, ')
          ..write('kind: $kind, ')
          ..write('lastAccessAt: $lastAccessAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RuleSubsTable extends RuleSubs with TableInfo<$RuleSubsTable, RuleSub> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RuleSubsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceNameMeta = const VerificationMeta(
    'sourceName',
  );
  @override
  late final GeneratedColumn<String> sourceName = GeneratedColumn<String>(
    'source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sourceIconMeta = const VerificationMeta(
    'sourceIcon',
  );
  @override
  late final GeneratedColumn<String> sourceIcon = GeneratedColumn<String>(
    'source_icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceGroupMeta = const VerificationMeta(
    'sourceGroup',
  );
  @override
  late final GeneratedColumn<String> sourceGroup = GeneratedColumn<String>(
    'source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    customOrder,
    enabled,
    lastUpdateTime,
    concurrentRate,
    header,
    loginUrl,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rule_subs';
  @override
  VerificationContext validateIntegrity(
    Insertable<RuleSub> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('source_name')) {
      context.handle(
        _sourceNameMeta,
        sourceName.isAcceptableOrUnknown(data['source_name']!, _sourceNameMeta),
      );
    }
    if (data.containsKey('source_icon')) {
      context.handle(
        _sourceIconMeta,
        sourceIcon.isAcceptableOrUnknown(data['source_icon']!, _sourceIconMeta),
      );
    }
    if (data.containsKey('source_group')) {
      context.handle(
        _sourceGroupMeta,
        sourceGroup.isAcceptableOrUnknown(
          data['source_group']!,
          _sourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceUrl};
  @override
  RuleSub map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RuleSub(
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      sourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_name'],
      )!,
      sourceIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_icon'],
      ),
      sourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_group'],
      ),
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $RuleSubsTable createAlias(String alias) {
    return $RuleSubsTable(attachedDatabase, alias);
  }
}

class RuleSub extends DataClass implements Insertable<RuleSub> {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final String? sourceGroup;
  final int customOrder;
  final bool enabled;
  final int lastUpdateTime;
  final String? concurrentRate;
  final String? header;
  final String? loginUrl;
  final String? variable;
  const RuleSub({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    this.sourceGroup,
    required this.customOrder,
    required this.enabled,
    required this.lastUpdateTime,
    this.concurrentRate,
    this.header,
    this.loginUrl,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_url'] = Variable<String>(sourceUrl);
    map['source_name'] = Variable<String>(sourceName);
    if (!nullToAbsent || sourceIcon != null) {
      map['source_icon'] = Variable<String>(sourceIcon);
    }
    if (!nullToAbsent || sourceGroup != null) {
      map['source_group'] = Variable<String>(sourceGroup);
    }
    map['custom_order'] = Variable<int>(customOrder);
    map['enabled'] = Variable<bool>(enabled);
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  RuleSubsCompanion toCompanion(bool nullToAbsent) {
    return RuleSubsCompanion(
      sourceUrl: Value(sourceUrl),
      sourceName: Value(sourceName),
      sourceIcon: sourceIcon == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceIcon),
      sourceGroup: sourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceGroup),
      customOrder: Value(customOrder),
      enabled: Value(enabled),
      lastUpdateTime: Value(lastUpdateTime),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory RuleSub.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RuleSub(
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      sourceName: serializer.fromJson<String>(json['sourceName']),
      sourceIcon: serializer.fromJson<String?>(json['sourceIcon']),
      sourceGroup: serializer.fromJson<String?>(json['sourceGroup']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      header: serializer.fromJson<String?>(json['header']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'sourceName': serializer.toJson<String>(sourceName),
      'sourceIcon': serializer.toJson<String?>(sourceIcon),
      'sourceGroup': serializer.toJson<String?>(sourceGroup),
      'customOrder': serializer.toJson<int>(customOrder),
      'enabled': serializer.toJson<bool>(enabled),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'header': serializer.toJson<String?>(header),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  RuleSub copyWith({
    String? sourceUrl,
    String? sourceName,
    Value<String?> sourceIcon = const Value.absent(),
    Value<String?> sourceGroup = const Value.absent(),
    int? customOrder,
    bool? enabled,
    int? lastUpdateTime,
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> header = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> variable = const Value.absent(),
  }) => RuleSub(
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sourceName: sourceName ?? this.sourceName,
    sourceIcon: sourceIcon.present ? sourceIcon.value : this.sourceIcon,
    sourceGroup: sourceGroup.present ? sourceGroup.value : this.sourceGroup,
    customOrder: customOrder ?? this.customOrder,
    enabled: enabled ?? this.enabled,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    header: header.present ? header.value : this.header,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    variable: variable.present ? variable.value : this.variable,
  );
  RuleSub copyWithCompanion(RuleSubsCompanion data) {
    return RuleSub(
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      sourceName: data.sourceName.present
          ? data.sourceName.value
          : this.sourceName,
      sourceIcon: data.sourceIcon.present
          ? data.sourceIcon.value
          : this.sourceIcon,
      sourceGroup: data.sourceGroup.present
          ? data.sourceGroup.value
          : this.sourceGroup,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      header: data.header.present ? data.header.value : this.header,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RuleSub(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    customOrder,
    enabled,
    lastUpdateTime,
    concurrentRate,
    header,
    loginUrl,
    variable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RuleSub &&
          other.sourceUrl == this.sourceUrl &&
          other.sourceName == this.sourceName &&
          other.sourceIcon == this.sourceIcon &&
          other.sourceGroup == this.sourceGroup &&
          other.customOrder == this.customOrder &&
          other.enabled == this.enabled &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.concurrentRate == this.concurrentRate &&
          other.header == this.header &&
          other.loginUrl == this.loginUrl &&
          other.variable == this.variable);
}

class RuleSubsCompanion extends UpdateCompanion<RuleSub> {
  final Value<String> sourceUrl;
  final Value<String> sourceName;
  final Value<String?> sourceIcon;
  final Value<String?> sourceGroup;
  final Value<int> customOrder;
  final Value<bool> enabled;
  final Value<int> lastUpdateTime;
  final Value<String?> concurrentRate;
  final Value<String?> header;
  final Value<String?> loginUrl;
  final Value<String?> variable;
  final Value<int> rowid;
  const RuleSubsCompanion({
    this.sourceUrl = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RuleSubsCompanion.insert({
    required String sourceUrl,
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.enabled = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.header = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceUrl = Value(sourceUrl);
  static Insertable<RuleSub> custom({
    Expression<String>? sourceUrl,
    Expression<String>? sourceName,
    Expression<String>? sourceIcon,
    Expression<String>? sourceGroup,
    Expression<int>? customOrder,
    Expression<bool>? enabled,
    Expression<int>? lastUpdateTime,
    Expression<String>? concurrentRate,
    Expression<String>? header,
    Expression<String>? loginUrl,
    Expression<String>? variable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (sourceName != null) 'source_name': sourceName,
      if (sourceIcon != null) 'source_icon': sourceIcon,
      if (sourceGroup != null) 'source_group': sourceGroup,
      if (customOrder != null) 'custom_order': customOrder,
      if (enabled != null) 'enabled': enabled,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (header != null) 'header': header,
      if (loginUrl != null) 'login_url': loginUrl,
      if (variable != null) 'variable': variable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RuleSubsCompanion copyWith({
    Value<String>? sourceUrl,
    Value<String>? sourceName,
    Value<String?>? sourceIcon,
    Value<String?>? sourceGroup,
    Value<int>? customOrder,
    Value<bool>? enabled,
    Value<int>? lastUpdateTime,
    Value<String?>? concurrentRate,
    Value<String?>? header,
    Value<String?>? loginUrl,
    Value<String?>? variable,
    Value<int>? rowid,
  }) {
    return RuleSubsCompanion(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      customOrder: customOrder ?? this.customOrder,
      enabled: enabled ?? this.enabled,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      header: header ?? this.header,
      loginUrl: loginUrl ?? this.loginUrl,
      variable: variable ?? this.variable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (sourceName.present) {
      map['source_name'] = Variable<String>(sourceName.value);
    }
    if (sourceIcon.present) {
      map['source_icon'] = Variable<String>(sourceIcon.value);
    }
    if (sourceGroup.present) {
      map['source_group'] = Variable<String>(sourceGroup.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RuleSubsCompanion(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('customOrder: $customOrder, ')
          ..write('enabled: $enabled, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('header: $header, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('variable: $variable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DictRulesTable extends DictRules
    with TableInfo<$DictRulesTable, DictRule> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DictRulesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ruleMeta = const VerificationMeta('rule');
  @override
  late final GeneratedColumn<String> rule = GeneratedColumn<String>(
    'rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, rule, enabled, variable];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'dict_rules';
  @override
  VerificationContext validateIntegrity(
    Insertable<DictRule> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('rule')) {
      context.handle(
        _ruleMeta,
        rule.isAcceptableOrUnknown(data['rule']!, _ruleMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DictRule map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DictRule(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      rule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rule'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $DictRulesTable createAlias(String alias) {
    return $DictRulesTable(attachedDatabase, alias);
  }
}

class DictRule extends DataClass implements Insertable<DictRule> {
  final int id;
  final String name;
  final String? rule;
  final bool enabled;
  final String? variable;
  const DictRule({
    required this.id,
    required this.name,
    this.rule,
    required this.enabled,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || rule != null) {
      map['rule'] = Variable<String>(rule);
    }
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  DictRulesCompanion toCompanion(bool nullToAbsent) {
    return DictRulesCompanion(
      id: Value(id),
      name: Value(name),
      rule: rule == null && nullToAbsent ? const Value.absent() : Value(rule),
      enabled: Value(enabled),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory DictRule.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DictRule(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      rule: serializer.fromJson<String?>(json['rule']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'rule': serializer.toJson<String?>(rule),
      'enabled': serializer.toJson<bool>(enabled),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  DictRule copyWith({
    int? id,
    String? name,
    Value<String?> rule = const Value.absent(),
    bool? enabled,
    Value<String?> variable = const Value.absent(),
  }) => DictRule(
    id: id ?? this.id,
    name: name ?? this.name,
    rule: rule.present ? rule.value : this.rule,
    enabled: enabled ?? this.enabled,
    variable: variable.present ? variable.value : this.variable,
  );
  DictRule copyWithCompanion(DictRulesCompanion data) {
    return DictRule(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      rule: data.rule.present ? data.rule.value : this.rule,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DictRule(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, rule, enabled, variable);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DictRule &&
          other.id == this.id &&
          other.name == this.name &&
          other.rule == this.rule &&
          other.enabled == this.enabled &&
          other.variable == this.variable);
}

class DictRulesCompanion extends UpdateCompanion<DictRule> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> rule;
  final Value<bool> enabled;
  final Value<String?> variable;
  const DictRulesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.rule = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
  });
  DictRulesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.rule = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
  }) : name = Value(name);
  static Insertable<DictRule> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? rule,
    Expression<bool>? enabled,
    Expression<String>? variable,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (rule != null) 'rule': rule,
      if (enabled != null) 'enabled': enabled,
      if (variable != null) 'variable': variable,
    });
  }

  DictRulesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? rule,
    Value<bool>? enabled,
    Value<String?>? variable,
  }) {
    return DictRulesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      rule: rule ?? this.rule,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (rule.present) {
      map['rule'] = Variable<String>(rule.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DictRulesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('rule: $rule, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }
}

class $KeyboardAssistsTable extends KeyboardAssists
    with TableInfo<$KeyboardAssistsTable, KeyboardAssist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyboardAssistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _keyEventMeta = const VerificationMeta(
    'keyEvent',
  );
  @override
  late final GeneratedColumn<String> keyEvent = GeneratedColumn<String>(
    'key_event',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
    'action',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _orderMeta = const VerificationMeta('order');
  @override
  late final GeneratedColumn<int> order = GeneratedColumn<int>(
    'order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, keyEvent, action, order];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'keyboard_assists';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyboardAssist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('key_event')) {
      context.handle(
        _keyEventMeta,
        keyEvent.isAcceptableOrUnknown(data['key_event']!, _keyEventMeta),
      );
    }
    if (data.containsKey('action')) {
      context.handle(
        _actionMeta,
        action.isAcceptableOrUnknown(data['action']!, _actionMeta),
      );
    }
    if (data.containsKey('order')) {
      context.handle(
        _orderMeta,
        order.isAcceptableOrUnknown(data['order']!, _orderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KeyboardAssist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyboardAssist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      keyEvent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key_event'],
      )!,
      action: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}action'],
      )!,
      order: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}order'],
      )!,
    );
  }

  @override
  $KeyboardAssistsTable createAlias(String alias) {
    return $KeyboardAssistsTable(attachedDatabase, alias);
  }
}

class KeyboardAssist extends DataClass implements Insertable<KeyboardAssist> {
  final int id;
  final String keyEvent;
  final String action;
  final int order;
  const KeyboardAssist({
    required this.id,
    required this.keyEvent,
    required this.action,
    required this.order,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['key_event'] = Variable<String>(keyEvent);
    map['action'] = Variable<String>(action);
    map['order'] = Variable<int>(order);
    return map;
  }

  KeyboardAssistsCompanion toCompanion(bool nullToAbsent) {
    return KeyboardAssistsCompanion(
      id: Value(id),
      keyEvent: Value(keyEvent),
      action: Value(action),
      order: Value(order),
    );
  }

  factory KeyboardAssist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyboardAssist(
      id: serializer.fromJson<int>(json['id']),
      keyEvent: serializer.fromJson<String>(json['keyEvent']),
      action: serializer.fromJson<String>(json['action']),
      order: serializer.fromJson<int>(json['order']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'keyEvent': serializer.toJson<String>(keyEvent),
      'action': serializer.toJson<String>(action),
      'order': serializer.toJson<int>(order),
    };
  }

  KeyboardAssist copyWith({
    int? id,
    String? keyEvent,
    String? action,
    int? order,
  }) => KeyboardAssist(
    id: id ?? this.id,
    keyEvent: keyEvent ?? this.keyEvent,
    action: action ?? this.action,
    order: order ?? this.order,
  );
  KeyboardAssist copyWithCompanion(KeyboardAssistsCompanion data) {
    return KeyboardAssist(
      id: data.id.present ? data.id.value : this.id,
      keyEvent: data.keyEvent.present ? data.keyEvent.value : this.keyEvent,
      action: data.action.present ? data.action.value : this.action,
      order: data.order.present ? data.order.value : this.order,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyboardAssist(')
          ..write('id: $id, ')
          ..write('keyEvent: $keyEvent, ')
          ..write('action: $action, ')
          ..write('order: $order')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, keyEvent, action, order);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyboardAssist &&
          other.id == this.id &&
          other.keyEvent == this.keyEvent &&
          other.action == this.action &&
          other.order == this.order);
}

class KeyboardAssistsCompanion extends UpdateCompanion<KeyboardAssist> {
  final Value<int> id;
  final Value<String> keyEvent;
  final Value<String> action;
  final Value<int> order;
  const KeyboardAssistsCompanion({
    this.id = const Value.absent(),
    this.keyEvent = const Value.absent(),
    this.action = const Value.absent(),
    this.order = const Value.absent(),
  });
  KeyboardAssistsCompanion.insert({
    this.id = const Value.absent(),
    this.keyEvent = const Value.absent(),
    this.action = const Value.absent(),
    this.order = const Value.absent(),
  });
  static Insertable<KeyboardAssist> custom({
    Expression<int>? id,
    Expression<String>? keyEvent,
    Expression<String>? action,
    Expression<int>? order,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (keyEvent != null) 'key_event': keyEvent,
      if (action != null) 'action': action,
      if (order != null) 'order': order,
    });
  }

  KeyboardAssistsCompanion copyWith({
    Value<int>? id,
    Value<String>? keyEvent,
    Value<String>? action,
    Value<int>? order,
  }) {
    return KeyboardAssistsCompanion(
      id: id ?? this.id,
      keyEvent: keyEvent ?? this.keyEvent,
      action: action ?? this.action,
      order: order ?? this.order,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (keyEvent.present) {
      map['key_event'] = Variable<String>(keyEvent.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (order.present) {
      map['order'] = Variable<int>(order.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyboardAssistsCompanion(')
          ..write('id: $id, ')
          ..write('keyEvent: $keyEvent, ')
          ..write('action: $action, ')
          ..write('order: $order')
          ..write(')'))
        .toString();
  }
}

class $ServersTable extends Servers with TableInfo<$ServersTable, Server> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hostMeta = const VerificationMeta('host');
  @override
  late final GeneratedColumn<String> host = GeneratedColumn<String>(
    'host',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _portMeta = const VerificationMeta('port');
  @override
  late final GeneratedColumn<int> port = GeneratedColumn<int>(
    'port',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1122),
  );
  static const VerificationMeta _secretKeyMeta = const VerificationMeta(
    'secretKey',
  );
  @override
  late final GeneratedColumn<String> secretKey = GeneratedColumn<String>(
    'secret_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    name,
    host,
    port,
    secretKey,
    enabled,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'servers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Server> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('host')) {
      context.handle(
        _hostMeta,
        host.isAcceptableOrUnknown(data['host']!, _hostMeta),
      );
    }
    if (data.containsKey('port')) {
      context.handle(
        _portMeta,
        port.isAcceptableOrUnknown(data['port']!, _portMeta),
      );
    }
    if (data.containsKey('secret_key')) {
      context.handle(
        _secretKeyMeta,
        secretKey.isAcceptableOrUnknown(data['secret_key']!, _secretKeyMeta),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {name};
  @override
  Server map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Server(
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      host: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}host'],
      )!,
      port: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}port'],
      )!,
      secretKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}secret_key'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $ServersTable createAlias(String alias) {
    return $ServersTable(attachedDatabase, alias);
  }
}

class Server extends DataClass implements Insertable<Server> {
  final String name;
  final String host;
  final int port;
  final String secretKey;
  final bool enabled;
  final String? variable;
  const Server({
    required this.name,
    required this.host,
    required this.port,
    required this.secretKey,
    required this.enabled,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['name'] = Variable<String>(name);
    map['host'] = Variable<String>(host);
    map['port'] = Variable<int>(port);
    map['secret_key'] = Variable<String>(secretKey);
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  ServersCompanion toCompanion(bool nullToAbsent) {
    return ServersCompanion(
      name: Value(name),
      host: Value(host),
      port: Value(port),
      secretKey: Value(secretKey),
      enabled: Value(enabled),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory Server.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Server(
      name: serializer.fromJson<String>(json['name']),
      host: serializer.fromJson<String>(json['host']),
      port: serializer.fromJson<int>(json['port']),
      secretKey: serializer.fromJson<String>(json['secretKey']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'name': serializer.toJson<String>(name),
      'host': serializer.toJson<String>(host),
      'port': serializer.toJson<int>(port),
      'secretKey': serializer.toJson<String>(secretKey),
      'enabled': serializer.toJson<bool>(enabled),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  Server copyWith({
    String? name,
    String? host,
    int? port,
    String? secretKey,
    bool? enabled,
    Value<String?> variable = const Value.absent(),
  }) => Server(
    name: name ?? this.name,
    host: host ?? this.host,
    port: port ?? this.port,
    secretKey: secretKey ?? this.secretKey,
    enabled: enabled ?? this.enabled,
    variable: variable.present ? variable.value : this.variable,
  );
  Server copyWithCompanion(ServersCompanion data) {
    return Server(
      name: data.name.present ? data.name.value : this.name,
      host: data.host.present ? data.host.value : this.host,
      port: data.port.present ? data.port.value : this.port,
      secretKey: data.secretKey.present ? data.secretKey.value : this.secretKey,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Server(')
          ..write('name: $name, ')
          ..write('host: $host, ')
          ..write('port: $port, ')
          ..write('secretKey: $secretKey, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(name, host, port, secretKey, enabled, variable);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Server &&
          other.name == this.name &&
          other.host == this.host &&
          other.port == this.port &&
          other.secretKey == this.secretKey &&
          other.enabled == this.enabled &&
          other.variable == this.variable);
}

class ServersCompanion extends UpdateCompanion<Server> {
  final Value<String> name;
  final Value<String> host;
  final Value<int> port;
  final Value<String> secretKey;
  final Value<bool> enabled;
  final Value<String?> variable;
  final Value<int> rowid;
  const ServersCompanion({
    this.name = const Value.absent(),
    this.host = const Value.absent(),
    this.port = const Value.absent(),
    this.secretKey = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ServersCompanion.insert({
    required String name,
    this.host = const Value.absent(),
    this.port = const Value.absent(),
    this.secretKey = const Value.absent(),
    this.enabled = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : name = Value(name);
  static Insertable<Server> custom({
    Expression<String>? name,
    Expression<String>? host,
    Expression<int>? port,
    Expression<String>? secretKey,
    Expression<bool>? enabled,
    Expression<String>? variable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (name != null) 'name': name,
      if (host != null) 'host': host,
      if (port != null) 'port': port,
      if (secretKey != null) 'secret_key': secretKey,
      if (enabled != null) 'enabled': enabled,
      if (variable != null) 'variable': variable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ServersCompanion copyWith({
    Value<String>? name,
    Value<String>? host,
    Value<int>? port,
    Value<String>? secretKey,
    Value<bool>? enabled,
    Value<String?>? variable,
    Value<int>? rowid,
  }) {
    return ServersCompanion(
      name: name ?? this.name,
      host: host ?? this.host,
      port: port ?? this.port,
      secretKey: secretKey ?? this.secretKey,
      enabled: enabled ?? this.enabled,
      variable: variable ?? this.variable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (host.present) {
      map['host'] = Variable<String>(host.value);
    }
    if (port.present) {
      map['port'] = Variable<int>(port.value);
    }
    if (secretKey.present) {
      map['secret_key'] = Variable<String>(secretKey.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServersCompanion(')
          ..write('name: $name, ')
          ..write('host: $host, ')
          ..write('port: $port, ')
          ..write('secretKey: $secretKey, ')
          ..write('enabled: $enabled, ')
          ..write('variable: $variable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubscriptionSourcesTable extends SubscriptionSources
    with TableInfo<$SubscriptionSourcesTable, SubscriptionSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubscriptionSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceNameMeta = const VerificationMeta(
    'sourceName',
  );
  @override
  late final GeneratedColumn<String> sourceName = GeneratedColumn<String>(
    'source_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sourceIconMeta = const VerificationMeta(
    'sourceIcon',
  );
  @override
  late final GeneratedColumn<String> sourceIcon = GeneratedColumn<String>(
    'source_icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceGroupMeta = const VerificationMeta(
    'sourceGroup',
  );
  @override
  late final GeneratedColumn<String> sourceGroup = GeneratedColumn<String>(
    'source_group',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceCommentMeta = const VerificationMeta(
    'sourceComment',
  );
  @override
  late final GeneratedColumn<String> sourceComment = GeneratedColumn<String>(
    'source_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _lastUpdateTimeMeta = const VerificationMeta(
    'lastUpdateTime',
  );
  @override
  late final GeneratedColumn<int> lastUpdateTime = GeneratedColumn<int>(
    'last_update_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _customOrderMeta = const VerificationMeta(
    'customOrder',
  );
  @override
  late final GeneratedColumn<int> customOrder = GeneratedColumn<int>(
    'custom_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _headerMeta = const VerificationMeta('header');
  @override
  late final GeneratedColumn<String> header = GeneratedColumn<String>(
    'header',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _variableCommentMeta = const VerificationMeta(
    'variableComment',
  );
  @override
  late final GeneratedColumn<String> variableComment = GeneratedColumn<String>(
    'variable_comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortUrlMeta = const VerificationMeta(
    'sortUrl',
  );
  @override
  late final GeneratedColumn<String> sortUrl = GeneratedColumn<String>(
    'sort_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsLibMeta = const VerificationMeta('jsLib');
  @override
  late final GeneratedColumn<String> jsLib = GeneratedColumn<String>(
    'js_lib',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _concurrentRateMeta = const VerificationMeta(
    'concurrentRate',
  );
  @override
  late final GeneratedColumn<String> concurrentRate = GeneratedColumn<String>(
    'concurrent_rate',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUrlMeta = const VerificationMeta(
    'loginUrl',
  );
  @override
  late final GeneratedColumn<String> loginUrl = GeneratedColumn<String>(
    'login_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginUiMeta = const VerificationMeta(
    'loginUi',
  );
  @override
  late final GeneratedColumn<String> loginUi = GeneratedColumn<String>(
    'login_ui',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _loginCheckJsMeta = const VerificationMeta(
    'loginCheckJs',
  );
  @override
  late final GeneratedColumn<String> loginCheckJs = GeneratedColumn<String>(
    'login_check_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _singleUrlMeta = const VerificationMeta(
    'singleUrl',
  );
  @override
  late final GeneratedColumn<bool> singleUrl = GeneratedColumn<bool>(
    'single_url',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("single_url" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _enableJsMeta = const VerificationMeta(
    'enableJs',
  );
  @override
  late final GeneratedColumn<bool> enableJs = GeneratedColumn<bool>(
    'enable_js',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enable_js" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _enabledCookieJarMeta = const VerificationMeta(
    'enabledCookieJar',
  );
  @override
  late final GeneratedColumn<bool> enabledCookieJar = GeneratedColumn<bool>(
    'enabled_cookie_jar',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled_cookie_jar" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _loadWithBaseUrlMeta = const VerificationMeta(
    'loadWithBaseUrl',
  );
  @override
  late final GeneratedColumn<bool> loadWithBaseUrl = GeneratedColumn<bool>(
    'load_with_base_url',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("load_with_base_url" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _cacheFirstMeta = const VerificationMeta(
    'cacheFirst',
  );
  @override
  late final GeneratedColumn<bool> cacheFirst = GeneratedColumn<bool>(
    'cache_first',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("cache_first" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _preloadMeta = const VerificationMeta(
    'preload',
  );
  @override
  late final GeneratedColumn<bool> preload = GeneratedColumn<bool>(
    'preload',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("preload" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _showWebLogMeta = const VerificationMeta(
    'showWebLog',
  );
  @override
  late final GeneratedColumn<bool> showWebLog = GeneratedColumn<bool>(
    'show_web_log',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("show_web_log" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _injectJsMeta = const VerificationMeta(
    'injectJs',
  );
  @override
  late final GeneratedColumn<String> injectJs = GeneratedColumn<String>(
    'inject_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _jsUrlInterceptorMeta = const VerificationMeta(
    'jsUrlInterceptor',
  );
  @override
  late final GeneratedColumn<String> jsUrlInterceptor = GeneratedColumn<String>(
    'js_url_interceptor',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _styleMeta = const VerificationMeta('style');
  @override
  late final GeneratedColumn<String> style = GeneratedColumn<String>(
    'style',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleStyleMeta = const VerificationMeta(
    'articleStyle',
  );
  @override
  late final GeneratedColumn<int> articleStyle = GeneratedColumn<int>(
    'article_style',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _articleListRuleMeta = const VerificationMeta(
    'articleListRule',
  );
  @override
  late final GeneratedColumn<String> articleListRule = GeneratedColumn<String>(
    'article_list_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleTitleRuleMeta = const VerificationMeta(
    'articleTitleRule',
  );
  @override
  late final GeneratedColumn<String> articleTitleRule = GeneratedColumn<String>(
    'article_title_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleDescriptionRuleMeta =
      const VerificationMeta('articleDescriptionRule');
  @override
  late final GeneratedColumn<String> articleDescriptionRule =
      GeneratedColumn<String>(
        'article_description_rule',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _articleContentRuleMeta =
      const VerificationMeta('articleContentRule');
  @override
  late final GeneratedColumn<String> articleContentRule =
      GeneratedColumn<String>(
        'article_content_rule',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _articleUrlRuleMeta = const VerificationMeta(
    'articleUrlRule',
  );
  @override
  late final GeneratedColumn<String> articleUrlRule = GeneratedColumn<String>(
    'article_url_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleImageRuleMeta = const VerificationMeta(
    'articleImageRule',
  );
  @override
  late final GeneratedColumn<String> articleImageRule = GeneratedColumn<String>(
    'article_image_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleTimeRuleMeta = const VerificationMeta(
    'articleTimeRule',
  );
  @override
  late final GeneratedColumn<String> articleTimeRule = GeneratedColumn<String>(
    'article_time_rule',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _articleNextPageRuleMeta =
      const VerificationMeta('articleNextPageRule');
  @override
  late final GeneratedColumn<String> articleNextPageRule =
      GeneratedColumn<String>(
        'article_next_page_rule',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _coverDecodeJsMeta = const VerificationMeta(
    'coverDecodeJs',
  );
  @override
  late final GeneratedColumn<String> coverDecodeJs = GeneratedColumn<String>(
    'cover_decode_js',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentWhitelistMeta = const VerificationMeta(
    'contentWhitelist',
  );
  @override
  late final GeneratedColumn<String> contentWhitelist = GeneratedColumn<String>(
    'content_whitelist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentBlacklistMeta = const VerificationMeta(
    'contentBlacklist',
  );
  @override
  late final GeneratedColumn<String> contentBlacklist = GeneratedColumn<String>(
    'content_blacklist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    sourceComment,
    enabled,
    lastUpdateTime,
    customOrder,
    header,
    variable,
    variableComment,
    sortUrl,
    jsLib,
    concurrentRate,
    loginUrl,
    loginUi,
    loginCheckJs,
    singleUrl,
    enableJs,
    enabledCookieJar,
    loadWithBaseUrl,
    cacheFirst,
    preload,
    showWebLog,
    injectJs,
    jsUrlInterceptor,
    style,
    articleStyle,
    articleListRule,
    articleTitleRule,
    articleDescriptionRule,
    articleContentRule,
    articleUrlRule,
    articleImageRule,
    articleTimeRule,
    articleNextPageRule,
    coverDecodeJs,
    contentWhitelist,
    contentBlacklist,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subscription_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubscriptionSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('source_name')) {
      context.handle(
        _sourceNameMeta,
        sourceName.isAcceptableOrUnknown(data['source_name']!, _sourceNameMeta),
      );
    }
    if (data.containsKey('source_icon')) {
      context.handle(
        _sourceIconMeta,
        sourceIcon.isAcceptableOrUnknown(data['source_icon']!, _sourceIconMeta),
      );
    }
    if (data.containsKey('source_group')) {
      context.handle(
        _sourceGroupMeta,
        sourceGroup.isAcceptableOrUnknown(
          data['source_group']!,
          _sourceGroupMeta,
        ),
      );
    }
    if (data.containsKey('source_comment')) {
      context.handle(
        _sourceCommentMeta,
        sourceComment.isAcceptableOrUnknown(
          data['source_comment']!,
          _sourceCommentMeta,
        ),
      );
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('last_update_time')) {
      context.handle(
        _lastUpdateTimeMeta,
        lastUpdateTime.isAcceptableOrUnknown(
          data['last_update_time']!,
          _lastUpdateTimeMeta,
        ),
      );
    }
    if (data.containsKey('custom_order')) {
      context.handle(
        _customOrderMeta,
        customOrder.isAcceptableOrUnknown(
          data['custom_order']!,
          _customOrderMeta,
        ),
      );
    }
    if (data.containsKey('header')) {
      context.handle(
        _headerMeta,
        header.isAcceptableOrUnknown(data['header']!, _headerMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    if (data.containsKey('variable_comment')) {
      context.handle(
        _variableCommentMeta,
        variableComment.isAcceptableOrUnknown(
          data['variable_comment']!,
          _variableCommentMeta,
        ),
      );
    }
    if (data.containsKey('sort_url')) {
      context.handle(
        _sortUrlMeta,
        sortUrl.isAcceptableOrUnknown(data['sort_url']!, _sortUrlMeta),
      );
    }
    if (data.containsKey('js_lib')) {
      context.handle(
        _jsLibMeta,
        jsLib.isAcceptableOrUnknown(data['js_lib']!, _jsLibMeta),
      );
    }
    if (data.containsKey('concurrent_rate')) {
      context.handle(
        _concurrentRateMeta,
        concurrentRate.isAcceptableOrUnknown(
          data['concurrent_rate']!,
          _concurrentRateMeta,
        ),
      );
    }
    if (data.containsKey('login_url')) {
      context.handle(
        _loginUrlMeta,
        loginUrl.isAcceptableOrUnknown(data['login_url']!, _loginUrlMeta),
      );
    }
    if (data.containsKey('login_ui')) {
      context.handle(
        _loginUiMeta,
        loginUi.isAcceptableOrUnknown(data['login_ui']!, _loginUiMeta),
      );
    }
    if (data.containsKey('login_check_js')) {
      context.handle(
        _loginCheckJsMeta,
        loginCheckJs.isAcceptableOrUnknown(
          data['login_check_js']!,
          _loginCheckJsMeta,
        ),
      );
    }
    if (data.containsKey('single_url')) {
      context.handle(
        _singleUrlMeta,
        singleUrl.isAcceptableOrUnknown(data['single_url']!, _singleUrlMeta),
      );
    }
    if (data.containsKey('enable_js')) {
      context.handle(
        _enableJsMeta,
        enableJs.isAcceptableOrUnknown(data['enable_js']!, _enableJsMeta),
      );
    }
    if (data.containsKey('enabled_cookie_jar')) {
      context.handle(
        _enabledCookieJarMeta,
        enabledCookieJar.isAcceptableOrUnknown(
          data['enabled_cookie_jar']!,
          _enabledCookieJarMeta,
        ),
      );
    }
    if (data.containsKey('load_with_base_url')) {
      context.handle(
        _loadWithBaseUrlMeta,
        loadWithBaseUrl.isAcceptableOrUnknown(
          data['load_with_base_url']!,
          _loadWithBaseUrlMeta,
        ),
      );
    }
    if (data.containsKey('cache_first')) {
      context.handle(
        _cacheFirstMeta,
        cacheFirst.isAcceptableOrUnknown(data['cache_first']!, _cacheFirstMeta),
      );
    }
    if (data.containsKey('preload')) {
      context.handle(
        _preloadMeta,
        preload.isAcceptableOrUnknown(data['preload']!, _preloadMeta),
      );
    }
    if (data.containsKey('show_web_log')) {
      context.handle(
        _showWebLogMeta,
        showWebLog.isAcceptableOrUnknown(
          data['show_web_log']!,
          _showWebLogMeta,
        ),
      );
    }
    if (data.containsKey('inject_js')) {
      context.handle(
        _injectJsMeta,
        injectJs.isAcceptableOrUnknown(data['inject_js']!, _injectJsMeta),
      );
    }
    if (data.containsKey('js_url_interceptor')) {
      context.handle(
        _jsUrlInterceptorMeta,
        jsUrlInterceptor.isAcceptableOrUnknown(
          data['js_url_interceptor']!,
          _jsUrlInterceptorMeta,
        ),
      );
    }
    if (data.containsKey('style')) {
      context.handle(
        _styleMeta,
        style.isAcceptableOrUnknown(data['style']!, _styleMeta),
      );
    }
    if (data.containsKey('article_style')) {
      context.handle(
        _articleStyleMeta,
        articleStyle.isAcceptableOrUnknown(
          data['article_style']!,
          _articleStyleMeta,
        ),
      );
    }
    if (data.containsKey('article_list_rule')) {
      context.handle(
        _articleListRuleMeta,
        articleListRule.isAcceptableOrUnknown(
          data['article_list_rule']!,
          _articleListRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_title_rule')) {
      context.handle(
        _articleTitleRuleMeta,
        articleTitleRule.isAcceptableOrUnknown(
          data['article_title_rule']!,
          _articleTitleRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_description_rule')) {
      context.handle(
        _articleDescriptionRuleMeta,
        articleDescriptionRule.isAcceptableOrUnknown(
          data['article_description_rule']!,
          _articleDescriptionRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_content_rule')) {
      context.handle(
        _articleContentRuleMeta,
        articleContentRule.isAcceptableOrUnknown(
          data['article_content_rule']!,
          _articleContentRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_url_rule')) {
      context.handle(
        _articleUrlRuleMeta,
        articleUrlRule.isAcceptableOrUnknown(
          data['article_url_rule']!,
          _articleUrlRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_image_rule')) {
      context.handle(
        _articleImageRuleMeta,
        articleImageRule.isAcceptableOrUnknown(
          data['article_image_rule']!,
          _articleImageRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_time_rule')) {
      context.handle(
        _articleTimeRuleMeta,
        articleTimeRule.isAcceptableOrUnknown(
          data['article_time_rule']!,
          _articleTimeRuleMeta,
        ),
      );
    }
    if (data.containsKey('article_next_page_rule')) {
      context.handle(
        _articleNextPageRuleMeta,
        articleNextPageRule.isAcceptableOrUnknown(
          data['article_next_page_rule']!,
          _articleNextPageRuleMeta,
        ),
      );
    }
    if (data.containsKey('cover_decode_js')) {
      context.handle(
        _coverDecodeJsMeta,
        coverDecodeJs.isAcceptableOrUnknown(
          data['cover_decode_js']!,
          _coverDecodeJsMeta,
        ),
      );
    }
    if (data.containsKey('content_whitelist')) {
      context.handle(
        _contentWhitelistMeta,
        contentWhitelist.isAcceptableOrUnknown(
          data['content_whitelist']!,
          _contentWhitelistMeta,
        ),
      );
    }
    if (data.containsKey('content_blacklist')) {
      context.handle(
        _contentBlacklistMeta,
        contentBlacklist.isAcceptableOrUnknown(
          data['content_blacklist']!,
          _contentBlacklistMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceUrl};
  @override
  SubscriptionSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubscriptionSource(
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      sourceName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_name'],
      )!,
      sourceIcon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_icon'],
      ),
      sourceGroup: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_group'],
      ),
      sourceComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_comment'],
      ),
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      lastUpdateTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_update_time'],
      )!,
      customOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}custom_order'],
      )!,
      header: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}header'],
      ),
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
      variableComment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable_comment'],
      ),
      sortUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sort_url'],
      ),
      jsLib: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_lib'],
      ),
      concurrentRate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}concurrent_rate'],
      ),
      loginUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_url'],
      ),
      loginUi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_ui'],
      ),
      loginCheckJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}login_check_js'],
      ),
      singleUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}single_url'],
      )!,
      enableJs: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enable_js'],
      )!,
      enabledCookieJar: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled_cookie_jar'],
      )!,
      loadWithBaseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}load_with_base_url'],
      )!,
      cacheFirst: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}cache_first'],
      )!,
      preload: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}preload'],
      )!,
      showWebLog: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}show_web_log'],
      )!,
      injectJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}inject_js'],
      ),
      jsUrlInterceptor: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}js_url_interceptor'],
      ),
      style: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}style'],
      ),
      articleStyle: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}article_style'],
      )!,
      articleListRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_list_rule'],
      ),
      articleTitleRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_title_rule'],
      ),
      articleDescriptionRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_description_rule'],
      ),
      articleContentRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_content_rule'],
      ),
      articleUrlRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_url_rule'],
      ),
      articleImageRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_image_rule'],
      ),
      articleTimeRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_time_rule'],
      ),
      articleNextPageRule: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_next_page_rule'],
      ),
      coverDecodeJs: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_decode_js'],
      ),
      contentWhitelist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_whitelist'],
      ),
      contentBlacklist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_blacklist'],
      ),
    );
  }

  @override
  $SubscriptionSourcesTable createAlias(String alias) {
    return $SubscriptionSourcesTable(attachedDatabase, alias);
  }
}

class SubscriptionSource extends DataClass
    implements Insertable<SubscriptionSource> {
  final String sourceUrl;
  final String sourceName;
  final String? sourceIcon;
  final String? sourceGroup;
  final String? sourceComment;
  final bool enabled;
  final int lastUpdateTime;
  final int customOrder;
  final String? header;
  final String? variable;
  final String? variableComment;
  final String? sortUrl;
  final String? jsLib;
  final String? concurrentRate;
  final String? loginUrl;
  final String? loginUi;
  final String? loginCheckJs;
  final bool singleUrl;
  final bool enableJs;
  final bool enabledCookieJar;
  final bool loadWithBaseUrl;
  final bool cacheFirst;
  final bool preload;
  final bool showWebLog;
  final String? injectJs;
  final String? jsUrlInterceptor;
  final String? style;
  final int articleStyle;
  final String? articleListRule;
  final String? articleTitleRule;
  final String? articleDescriptionRule;
  final String? articleContentRule;
  final String? articleUrlRule;
  final String? articleImageRule;
  final String? articleTimeRule;
  final String? articleNextPageRule;
  final String? coverDecodeJs;
  final String? contentWhitelist;
  final String? contentBlacklist;
  const SubscriptionSource({
    required this.sourceUrl,
    required this.sourceName,
    this.sourceIcon,
    this.sourceGroup,
    this.sourceComment,
    required this.enabled,
    required this.lastUpdateTime,
    required this.customOrder,
    this.header,
    this.variable,
    this.variableComment,
    this.sortUrl,
    this.jsLib,
    this.concurrentRate,
    this.loginUrl,
    this.loginUi,
    this.loginCheckJs,
    required this.singleUrl,
    required this.enableJs,
    required this.enabledCookieJar,
    required this.loadWithBaseUrl,
    required this.cacheFirst,
    required this.preload,
    required this.showWebLog,
    this.injectJs,
    this.jsUrlInterceptor,
    this.style,
    required this.articleStyle,
    this.articleListRule,
    this.articleTitleRule,
    this.articleDescriptionRule,
    this.articleContentRule,
    this.articleUrlRule,
    this.articleImageRule,
    this.articleTimeRule,
    this.articleNextPageRule,
    this.coverDecodeJs,
    this.contentWhitelist,
    this.contentBlacklist,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_url'] = Variable<String>(sourceUrl);
    map['source_name'] = Variable<String>(sourceName);
    if (!nullToAbsent || sourceIcon != null) {
      map['source_icon'] = Variable<String>(sourceIcon);
    }
    if (!nullToAbsent || sourceGroup != null) {
      map['source_group'] = Variable<String>(sourceGroup);
    }
    if (!nullToAbsent || sourceComment != null) {
      map['source_comment'] = Variable<String>(sourceComment);
    }
    map['enabled'] = Variable<bool>(enabled);
    map['last_update_time'] = Variable<int>(lastUpdateTime);
    map['custom_order'] = Variable<int>(customOrder);
    if (!nullToAbsent || header != null) {
      map['header'] = Variable<String>(header);
    }
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    if (!nullToAbsent || variableComment != null) {
      map['variable_comment'] = Variable<String>(variableComment);
    }
    if (!nullToAbsent || sortUrl != null) {
      map['sort_url'] = Variable<String>(sortUrl);
    }
    if (!nullToAbsent || jsLib != null) {
      map['js_lib'] = Variable<String>(jsLib);
    }
    if (!nullToAbsent || concurrentRate != null) {
      map['concurrent_rate'] = Variable<String>(concurrentRate);
    }
    if (!nullToAbsent || loginUrl != null) {
      map['login_url'] = Variable<String>(loginUrl);
    }
    if (!nullToAbsent || loginUi != null) {
      map['login_ui'] = Variable<String>(loginUi);
    }
    if (!nullToAbsent || loginCheckJs != null) {
      map['login_check_js'] = Variable<String>(loginCheckJs);
    }
    map['single_url'] = Variable<bool>(singleUrl);
    map['enable_js'] = Variable<bool>(enableJs);
    map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar);
    map['load_with_base_url'] = Variable<bool>(loadWithBaseUrl);
    map['cache_first'] = Variable<bool>(cacheFirst);
    map['preload'] = Variable<bool>(preload);
    map['show_web_log'] = Variable<bool>(showWebLog);
    if (!nullToAbsent || injectJs != null) {
      map['inject_js'] = Variable<String>(injectJs);
    }
    if (!nullToAbsent || jsUrlInterceptor != null) {
      map['js_url_interceptor'] = Variable<String>(jsUrlInterceptor);
    }
    if (!nullToAbsent || style != null) {
      map['style'] = Variable<String>(style);
    }
    map['article_style'] = Variable<int>(articleStyle);
    if (!nullToAbsent || articleListRule != null) {
      map['article_list_rule'] = Variable<String>(articleListRule);
    }
    if (!nullToAbsent || articleTitleRule != null) {
      map['article_title_rule'] = Variable<String>(articleTitleRule);
    }
    if (!nullToAbsent || articleDescriptionRule != null) {
      map['article_description_rule'] = Variable<String>(
        articleDescriptionRule,
      );
    }
    if (!nullToAbsent || articleContentRule != null) {
      map['article_content_rule'] = Variable<String>(articleContentRule);
    }
    if (!nullToAbsent || articleUrlRule != null) {
      map['article_url_rule'] = Variable<String>(articleUrlRule);
    }
    if (!nullToAbsent || articleImageRule != null) {
      map['article_image_rule'] = Variable<String>(articleImageRule);
    }
    if (!nullToAbsent || articleTimeRule != null) {
      map['article_time_rule'] = Variable<String>(articleTimeRule);
    }
    if (!nullToAbsent || articleNextPageRule != null) {
      map['article_next_page_rule'] = Variable<String>(articleNextPageRule);
    }
    if (!nullToAbsent || coverDecodeJs != null) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs);
    }
    if (!nullToAbsent || contentWhitelist != null) {
      map['content_whitelist'] = Variable<String>(contentWhitelist);
    }
    if (!nullToAbsent || contentBlacklist != null) {
      map['content_blacklist'] = Variable<String>(contentBlacklist);
    }
    return map;
  }

  SubscriptionSourcesCompanion toCompanion(bool nullToAbsent) {
    return SubscriptionSourcesCompanion(
      sourceUrl: Value(sourceUrl),
      sourceName: Value(sourceName),
      sourceIcon: sourceIcon == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceIcon),
      sourceGroup: sourceGroup == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceGroup),
      sourceComment: sourceComment == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceComment),
      enabled: Value(enabled),
      lastUpdateTime: Value(lastUpdateTime),
      customOrder: Value(customOrder),
      header: header == null && nullToAbsent
          ? const Value.absent()
          : Value(header),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
      variableComment: variableComment == null && nullToAbsent
          ? const Value.absent()
          : Value(variableComment),
      sortUrl: sortUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sortUrl),
      jsLib: jsLib == null && nullToAbsent
          ? const Value.absent()
          : Value(jsLib),
      concurrentRate: concurrentRate == null && nullToAbsent
          ? const Value.absent()
          : Value(concurrentRate),
      loginUrl: loginUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUrl),
      loginUi: loginUi == null && nullToAbsent
          ? const Value.absent()
          : Value(loginUi),
      loginCheckJs: loginCheckJs == null && nullToAbsent
          ? const Value.absent()
          : Value(loginCheckJs),
      singleUrl: Value(singleUrl),
      enableJs: Value(enableJs),
      enabledCookieJar: Value(enabledCookieJar),
      loadWithBaseUrl: Value(loadWithBaseUrl),
      cacheFirst: Value(cacheFirst),
      preload: Value(preload),
      showWebLog: Value(showWebLog),
      injectJs: injectJs == null && nullToAbsent
          ? const Value.absent()
          : Value(injectJs),
      jsUrlInterceptor: jsUrlInterceptor == null && nullToAbsent
          ? const Value.absent()
          : Value(jsUrlInterceptor),
      style: style == null && nullToAbsent
          ? const Value.absent()
          : Value(style),
      articleStyle: Value(articleStyle),
      articleListRule: articleListRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleListRule),
      articleTitleRule: articleTitleRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleTitleRule),
      articleDescriptionRule: articleDescriptionRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleDescriptionRule),
      articleContentRule: articleContentRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleContentRule),
      articleUrlRule: articleUrlRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleUrlRule),
      articleImageRule: articleImageRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleImageRule),
      articleTimeRule: articleTimeRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleTimeRule),
      articleNextPageRule: articleNextPageRule == null && nullToAbsent
          ? const Value.absent()
          : Value(articleNextPageRule),
      coverDecodeJs: coverDecodeJs == null && nullToAbsent
          ? const Value.absent()
          : Value(coverDecodeJs),
      contentWhitelist: contentWhitelist == null && nullToAbsent
          ? const Value.absent()
          : Value(contentWhitelist),
      contentBlacklist: contentBlacklist == null && nullToAbsent
          ? const Value.absent()
          : Value(contentBlacklist),
    );
  }

  factory SubscriptionSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubscriptionSource(
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      sourceName: serializer.fromJson<String>(json['sourceName']),
      sourceIcon: serializer.fromJson<String?>(json['sourceIcon']),
      sourceGroup: serializer.fromJson<String?>(json['sourceGroup']),
      sourceComment: serializer.fromJson<String?>(json['sourceComment']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      lastUpdateTime: serializer.fromJson<int>(json['lastUpdateTime']),
      customOrder: serializer.fromJson<int>(json['customOrder']),
      header: serializer.fromJson<String?>(json['header']),
      variable: serializer.fromJson<String?>(json['variable']),
      variableComment: serializer.fromJson<String?>(json['variableComment']),
      sortUrl: serializer.fromJson<String?>(json['sortUrl']),
      jsLib: serializer.fromJson<String?>(json['jsLib']),
      concurrentRate: serializer.fromJson<String?>(json['concurrentRate']),
      loginUrl: serializer.fromJson<String?>(json['loginUrl']),
      loginUi: serializer.fromJson<String?>(json['loginUi']),
      loginCheckJs: serializer.fromJson<String?>(json['loginCheckJs']),
      singleUrl: serializer.fromJson<bool>(json['singleUrl']),
      enableJs: serializer.fromJson<bool>(json['enableJs']),
      enabledCookieJar: serializer.fromJson<bool>(json['enabledCookieJar']),
      loadWithBaseUrl: serializer.fromJson<bool>(json['loadWithBaseUrl']),
      cacheFirst: serializer.fromJson<bool>(json['cacheFirst']),
      preload: serializer.fromJson<bool>(json['preload']),
      showWebLog: serializer.fromJson<bool>(json['showWebLog']),
      injectJs: serializer.fromJson<String?>(json['injectJs']),
      jsUrlInterceptor: serializer.fromJson<String?>(json['jsUrlInterceptor']),
      style: serializer.fromJson<String?>(json['style']),
      articleStyle: serializer.fromJson<int>(json['articleStyle']),
      articleListRule: serializer.fromJson<String?>(json['articleListRule']),
      articleTitleRule: serializer.fromJson<String?>(json['articleTitleRule']),
      articleDescriptionRule: serializer.fromJson<String?>(
        json['articleDescriptionRule'],
      ),
      articleContentRule: serializer.fromJson<String?>(
        json['articleContentRule'],
      ),
      articleUrlRule: serializer.fromJson<String?>(json['articleUrlRule']),
      articleImageRule: serializer.fromJson<String?>(json['articleImageRule']),
      articleTimeRule: serializer.fromJson<String?>(json['articleTimeRule']),
      articleNextPageRule: serializer.fromJson<String?>(
        json['articleNextPageRule'],
      ),
      coverDecodeJs: serializer.fromJson<String?>(json['coverDecodeJs']),
      contentWhitelist: serializer.fromJson<String?>(json['contentWhitelist']),
      contentBlacklist: serializer.fromJson<String?>(json['contentBlacklist']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'sourceName': serializer.toJson<String>(sourceName),
      'sourceIcon': serializer.toJson<String?>(sourceIcon),
      'sourceGroup': serializer.toJson<String?>(sourceGroup),
      'sourceComment': serializer.toJson<String?>(sourceComment),
      'enabled': serializer.toJson<bool>(enabled),
      'lastUpdateTime': serializer.toJson<int>(lastUpdateTime),
      'customOrder': serializer.toJson<int>(customOrder),
      'header': serializer.toJson<String?>(header),
      'variable': serializer.toJson<String?>(variable),
      'variableComment': serializer.toJson<String?>(variableComment),
      'sortUrl': serializer.toJson<String?>(sortUrl),
      'jsLib': serializer.toJson<String?>(jsLib),
      'concurrentRate': serializer.toJson<String?>(concurrentRate),
      'loginUrl': serializer.toJson<String?>(loginUrl),
      'loginUi': serializer.toJson<String?>(loginUi),
      'loginCheckJs': serializer.toJson<String?>(loginCheckJs),
      'singleUrl': serializer.toJson<bool>(singleUrl),
      'enableJs': serializer.toJson<bool>(enableJs),
      'enabledCookieJar': serializer.toJson<bool>(enabledCookieJar),
      'loadWithBaseUrl': serializer.toJson<bool>(loadWithBaseUrl),
      'cacheFirst': serializer.toJson<bool>(cacheFirst),
      'preload': serializer.toJson<bool>(preload),
      'showWebLog': serializer.toJson<bool>(showWebLog),
      'injectJs': serializer.toJson<String?>(injectJs),
      'jsUrlInterceptor': serializer.toJson<String?>(jsUrlInterceptor),
      'style': serializer.toJson<String?>(style),
      'articleStyle': serializer.toJson<int>(articleStyle),
      'articleListRule': serializer.toJson<String?>(articleListRule),
      'articleTitleRule': serializer.toJson<String?>(articleTitleRule),
      'articleDescriptionRule': serializer.toJson<String?>(
        articleDescriptionRule,
      ),
      'articleContentRule': serializer.toJson<String?>(articleContentRule),
      'articleUrlRule': serializer.toJson<String?>(articleUrlRule),
      'articleImageRule': serializer.toJson<String?>(articleImageRule),
      'articleTimeRule': serializer.toJson<String?>(articleTimeRule),
      'articleNextPageRule': serializer.toJson<String?>(articleNextPageRule),
      'coverDecodeJs': serializer.toJson<String?>(coverDecodeJs),
      'contentWhitelist': serializer.toJson<String?>(contentWhitelist),
      'contentBlacklist': serializer.toJson<String?>(contentBlacklist),
    };
  }

  SubscriptionSource copyWith({
    String? sourceUrl,
    String? sourceName,
    Value<String?> sourceIcon = const Value.absent(),
    Value<String?> sourceGroup = const Value.absent(),
    Value<String?> sourceComment = const Value.absent(),
    bool? enabled,
    int? lastUpdateTime,
    int? customOrder,
    Value<String?> header = const Value.absent(),
    Value<String?> variable = const Value.absent(),
    Value<String?> variableComment = const Value.absent(),
    Value<String?> sortUrl = const Value.absent(),
    Value<String?> jsLib = const Value.absent(),
    Value<String?> concurrentRate = const Value.absent(),
    Value<String?> loginUrl = const Value.absent(),
    Value<String?> loginUi = const Value.absent(),
    Value<String?> loginCheckJs = const Value.absent(),
    bool? singleUrl,
    bool? enableJs,
    bool? enabledCookieJar,
    bool? loadWithBaseUrl,
    bool? cacheFirst,
    bool? preload,
    bool? showWebLog,
    Value<String?> injectJs = const Value.absent(),
    Value<String?> jsUrlInterceptor = const Value.absent(),
    Value<String?> style = const Value.absent(),
    int? articleStyle,
    Value<String?> articleListRule = const Value.absent(),
    Value<String?> articleTitleRule = const Value.absent(),
    Value<String?> articleDescriptionRule = const Value.absent(),
    Value<String?> articleContentRule = const Value.absent(),
    Value<String?> articleUrlRule = const Value.absent(),
    Value<String?> articleImageRule = const Value.absent(),
    Value<String?> articleTimeRule = const Value.absent(),
    Value<String?> articleNextPageRule = const Value.absent(),
    Value<String?> coverDecodeJs = const Value.absent(),
    Value<String?> contentWhitelist = const Value.absent(),
    Value<String?> contentBlacklist = const Value.absent(),
  }) => SubscriptionSource(
    sourceUrl: sourceUrl ?? this.sourceUrl,
    sourceName: sourceName ?? this.sourceName,
    sourceIcon: sourceIcon.present ? sourceIcon.value : this.sourceIcon,
    sourceGroup: sourceGroup.present ? sourceGroup.value : this.sourceGroup,
    sourceComment: sourceComment.present
        ? sourceComment.value
        : this.sourceComment,
    enabled: enabled ?? this.enabled,
    lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
    customOrder: customOrder ?? this.customOrder,
    header: header.present ? header.value : this.header,
    variable: variable.present ? variable.value : this.variable,
    variableComment: variableComment.present
        ? variableComment.value
        : this.variableComment,
    sortUrl: sortUrl.present ? sortUrl.value : this.sortUrl,
    jsLib: jsLib.present ? jsLib.value : this.jsLib,
    concurrentRate: concurrentRate.present
        ? concurrentRate.value
        : this.concurrentRate,
    loginUrl: loginUrl.present ? loginUrl.value : this.loginUrl,
    loginUi: loginUi.present ? loginUi.value : this.loginUi,
    loginCheckJs: loginCheckJs.present ? loginCheckJs.value : this.loginCheckJs,
    singleUrl: singleUrl ?? this.singleUrl,
    enableJs: enableJs ?? this.enableJs,
    enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
    loadWithBaseUrl: loadWithBaseUrl ?? this.loadWithBaseUrl,
    cacheFirst: cacheFirst ?? this.cacheFirst,
    preload: preload ?? this.preload,
    showWebLog: showWebLog ?? this.showWebLog,
    injectJs: injectJs.present ? injectJs.value : this.injectJs,
    jsUrlInterceptor: jsUrlInterceptor.present
        ? jsUrlInterceptor.value
        : this.jsUrlInterceptor,
    style: style.present ? style.value : this.style,
    articleStyle: articleStyle ?? this.articleStyle,
    articleListRule: articleListRule.present
        ? articleListRule.value
        : this.articleListRule,
    articleTitleRule: articleTitleRule.present
        ? articleTitleRule.value
        : this.articleTitleRule,
    articleDescriptionRule: articleDescriptionRule.present
        ? articleDescriptionRule.value
        : this.articleDescriptionRule,
    articleContentRule: articleContentRule.present
        ? articleContentRule.value
        : this.articleContentRule,
    articleUrlRule: articleUrlRule.present
        ? articleUrlRule.value
        : this.articleUrlRule,
    articleImageRule: articleImageRule.present
        ? articleImageRule.value
        : this.articleImageRule,
    articleTimeRule: articleTimeRule.present
        ? articleTimeRule.value
        : this.articleTimeRule,
    articleNextPageRule: articleNextPageRule.present
        ? articleNextPageRule.value
        : this.articleNextPageRule,
    coverDecodeJs: coverDecodeJs.present
        ? coverDecodeJs.value
        : this.coverDecodeJs,
    contentWhitelist: contentWhitelist.present
        ? contentWhitelist.value
        : this.contentWhitelist,
    contentBlacklist: contentBlacklist.present
        ? contentBlacklist.value
        : this.contentBlacklist,
  );
  SubscriptionSource copyWithCompanion(SubscriptionSourcesCompanion data) {
    return SubscriptionSource(
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      sourceName: data.sourceName.present
          ? data.sourceName.value
          : this.sourceName,
      sourceIcon: data.sourceIcon.present
          ? data.sourceIcon.value
          : this.sourceIcon,
      sourceGroup: data.sourceGroup.present
          ? data.sourceGroup.value
          : this.sourceGroup,
      sourceComment: data.sourceComment.present
          ? data.sourceComment.value
          : this.sourceComment,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      lastUpdateTime: data.lastUpdateTime.present
          ? data.lastUpdateTime.value
          : this.lastUpdateTime,
      customOrder: data.customOrder.present
          ? data.customOrder.value
          : this.customOrder,
      header: data.header.present ? data.header.value : this.header,
      variable: data.variable.present ? data.variable.value : this.variable,
      variableComment: data.variableComment.present
          ? data.variableComment.value
          : this.variableComment,
      sortUrl: data.sortUrl.present ? data.sortUrl.value : this.sortUrl,
      jsLib: data.jsLib.present ? data.jsLib.value : this.jsLib,
      concurrentRate: data.concurrentRate.present
          ? data.concurrentRate.value
          : this.concurrentRate,
      loginUrl: data.loginUrl.present ? data.loginUrl.value : this.loginUrl,
      loginUi: data.loginUi.present ? data.loginUi.value : this.loginUi,
      loginCheckJs: data.loginCheckJs.present
          ? data.loginCheckJs.value
          : this.loginCheckJs,
      singleUrl: data.singleUrl.present ? data.singleUrl.value : this.singleUrl,
      enableJs: data.enableJs.present ? data.enableJs.value : this.enableJs,
      enabledCookieJar: data.enabledCookieJar.present
          ? data.enabledCookieJar.value
          : this.enabledCookieJar,
      loadWithBaseUrl: data.loadWithBaseUrl.present
          ? data.loadWithBaseUrl.value
          : this.loadWithBaseUrl,
      cacheFirst: data.cacheFirst.present
          ? data.cacheFirst.value
          : this.cacheFirst,
      preload: data.preload.present ? data.preload.value : this.preload,
      showWebLog: data.showWebLog.present
          ? data.showWebLog.value
          : this.showWebLog,
      injectJs: data.injectJs.present ? data.injectJs.value : this.injectJs,
      jsUrlInterceptor: data.jsUrlInterceptor.present
          ? data.jsUrlInterceptor.value
          : this.jsUrlInterceptor,
      style: data.style.present ? data.style.value : this.style,
      articleStyle: data.articleStyle.present
          ? data.articleStyle.value
          : this.articleStyle,
      articleListRule: data.articleListRule.present
          ? data.articleListRule.value
          : this.articleListRule,
      articleTitleRule: data.articleTitleRule.present
          ? data.articleTitleRule.value
          : this.articleTitleRule,
      articleDescriptionRule: data.articleDescriptionRule.present
          ? data.articleDescriptionRule.value
          : this.articleDescriptionRule,
      articleContentRule: data.articleContentRule.present
          ? data.articleContentRule.value
          : this.articleContentRule,
      articleUrlRule: data.articleUrlRule.present
          ? data.articleUrlRule.value
          : this.articleUrlRule,
      articleImageRule: data.articleImageRule.present
          ? data.articleImageRule.value
          : this.articleImageRule,
      articleTimeRule: data.articleTimeRule.present
          ? data.articleTimeRule.value
          : this.articleTimeRule,
      articleNextPageRule: data.articleNextPageRule.present
          ? data.articleNextPageRule.value
          : this.articleNextPageRule,
      coverDecodeJs: data.coverDecodeJs.present
          ? data.coverDecodeJs.value
          : this.coverDecodeJs,
      contentWhitelist: data.contentWhitelist.present
          ? data.contentWhitelist.value
          : this.contentWhitelist,
      contentBlacklist: data.contentBlacklist.present
          ? data.contentBlacklist.value
          : this.contentBlacklist,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionSource(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('sourceComment: $sourceComment, ')
          ..write('enabled: $enabled, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('customOrder: $customOrder, ')
          ..write('header: $header, ')
          ..write('variable: $variable, ')
          ..write('variableComment: $variableComment, ')
          ..write('sortUrl: $sortUrl, ')
          ..write('jsLib: $jsLib, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('enableJs: $enableJs, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('loadWithBaseUrl: $loadWithBaseUrl, ')
          ..write('cacheFirst: $cacheFirst, ')
          ..write('preload: $preload, ')
          ..write('showWebLog: $showWebLog, ')
          ..write('injectJs: $injectJs, ')
          ..write('jsUrlInterceptor: $jsUrlInterceptor, ')
          ..write('style: $style, ')
          ..write('articleStyle: $articleStyle, ')
          ..write('articleListRule: $articleListRule, ')
          ..write('articleTitleRule: $articleTitleRule, ')
          ..write('articleDescriptionRule: $articleDescriptionRule, ')
          ..write('articleContentRule: $articleContentRule, ')
          ..write('articleUrlRule: $articleUrlRule, ')
          ..write('articleImageRule: $articleImageRule, ')
          ..write('articleTimeRule: $articleTimeRule, ')
          ..write('articleNextPageRule: $articleNextPageRule, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('contentWhitelist: $contentWhitelist, ')
          ..write('contentBlacklist: $contentBlacklist')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    sourceUrl,
    sourceName,
    sourceIcon,
    sourceGroup,
    sourceComment,
    enabled,
    lastUpdateTime,
    customOrder,
    header,
    variable,
    variableComment,
    sortUrl,
    jsLib,
    concurrentRate,
    loginUrl,
    loginUi,
    loginCheckJs,
    singleUrl,
    enableJs,
    enabledCookieJar,
    loadWithBaseUrl,
    cacheFirst,
    preload,
    showWebLog,
    injectJs,
    jsUrlInterceptor,
    style,
    articleStyle,
    articleListRule,
    articleTitleRule,
    articleDescriptionRule,
    articleContentRule,
    articleUrlRule,
    articleImageRule,
    articleTimeRule,
    articleNextPageRule,
    coverDecodeJs,
    contentWhitelist,
    contentBlacklist,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubscriptionSource &&
          other.sourceUrl == this.sourceUrl &&
          other.sourceName == this.sourceName &&
          other.sourceIcon == this.sourceIcon &&
          other.sourceGroup == this.sourceGroup &&
          other.sourceComment == this.sourceComment &&
          other.enabled == this.enabled &&
          other.lastUpdateTime == this.lastUpdateTime &&
          other.customOrder == this.customOrder &&
          other.header == this.header &&
          other.variable == this.variable &&
          other.variableComment == this.variableComment &&
          other.sortUrl == this.sortUrl &&
          other.jsLib == this.jsLib &&
          other.concurrentRate == this.concurrentRate &&
          other.loginUrl == this.loginUrl &&
          other.loginUi == this.loginUi &&
          other.loginCheckJs == this.loginCheckJs &&
          other.singleUrl == this.singleUrl &&
          other.enableJs == this.enableJs &&
          other.enabledCookieJar == this.enabledCookieJar &&
          other.loadWithBaseUrl == this.loadWithBaseUrl &&
          other.cacheFirst == this.cacheFirst &&
          other.preload == this.preload &&
          other.showWebLog == this.showWebLog &&
          other.injectJs == this.injectJs &&
          other.jsUrlInterceptor == this.jsUrlInterceptor &&
          other.style == this.style &&
          other.articleStyle == this.articleStyle &&
          other.articleListRule == this.articleListRule &&
          other.articleTitleRule == this.articleTitleRule &&
          other.articleDescriptionRule == this.articleDescriptionRule &&
          other.articleContentRule == this.articleContentRule &&
          other.articleUrlRule == this.articleUrlRule &&
          other.articleImageRule == this.articleImageRule &&
          other.articleTimeRule == this.articleTimeRule &&
          other.articleNextPageRule == this.articleNextPageRule &&
          other.coverDecodeJs == this.coverDecodeJs &&
          other.contentWhitelist == this.contentWhitelist &&
          other.contentBlacklist == this.contentBlacklist);
}

class SubscriptionSourcesCompanion extends UpdateCompanion<SubscriptionSource> {
  final Value<String> sourceUrl;
  final Value<String> sourceName;
  final Value<String?> sourceIcon;
  final Value<String?> sourceGroup;
  final Value<String?> sourceComment;
  final Value<bool> enabled;
  final Value<int> lastUpdateTime;
  final Value<int> customOrder;
  final Value<String?> header;
  final Value<String?> variable;
  final Value<String?> variableComment;
  final Value<String?> sortUrl;
  final Value<String?> jsLib;
  final Value<String?> concurrentRate;
  final Value<String?> loginUrl;
  final Value<String?> loginUi;
  final Value<String?> loginCheckJs;
  final Value<bool> singleUrl;
  final Value<bool> enableJs;
  final Value<bool> enabledCookieJar;
  final Value<bool> loadWithBaseUrl;
  final Value<bool> cacheFirst;
  final Value<bool> preload;
  final Value<bool> showWebLog;
  final Value<String?> injectJs;
  final Value<String?> jsUrlInterceptor;
  final Value<String?> style;
  final Value<int> articleStyle;
  final Value<String?> articleListRule;
  final Value<String?> articleTitleRule;
  final Value<String?> articleDescriptionRule;
  final Value<String?> articleContentRule;
  final Value<String?> articleUrlRule;
  final Value<String?> articleImageRule;
  final Value<String?> articleTimeRule;
  final Value<String?> articleNextPageRule;
  final Value<String?> coverDecodeJs;
  final Value<String?> contentWhitelist;
  final Value<String?> contentBlacklist;
  final Value<int> rowid;
  const SubscriptionSourcesCompanion({
    this.sourceUrl = const Value.absent(),
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.sourceComment = const Value.absent(),
    this.enabled = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.header = const Value.absent(),
    this.variable = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.sortUrl = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.singleUrl = const Value.absent(),
    this.enableJs = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.loadWithBaseUrl = const Value.absent(),
    this.cacheFirst = const Value.absent(),
    this.preload = const Value.absent(),
    this.showWebLog = const Value.absent(),
    this.injectJs = const Value.absent(),
    this.jsUrlInterceptor = const Value.absent(),
    this.style = const Value.absent(),
    this.articleStyle = const Value.absent(),
    this.articleListRule = const Value.absent(),
    this.articleTitleRule = const Value.absent(),
    this.articleDescriptionRule = const Value.absent(),
    this.articleContentRule = const Value.absent(),
    this.articleUrlRule = const Value.absent(),
    this.articleImageRule = const Value.absent(),
    this.articleTimeRule = const Value.absent(),
    this.articleNextPageRule = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.contentWhitelist = const Value.absent(),
    this.contentBlacklist = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubscriptionSourcesCompanion.insert({
    required String sourceUrl,
    this.sourceName = const Value.absent(),
    this.sourceIcon = const Value.absent(),
    this.sourceGroup = const Value.absent(),
    this.sourceComment = const Value.absent(),
    this.enabled = const Value.absent(),
    this.lastUpdateTime = const Value.absent(),
    this.customOrder = const Value.absent(),
    this.header = const Value.absent(),
    this.variable = const Value.absent(),
    this.variableComment = const Value.absent(),
    this.sortUrl = const Value.absent(),
    this.jsLib = const Value.absent(),
    this.concurrentRate = const Value.absent(),
    this.loginUrl = const Value.absent(),
    this.loginUi = const Value.absent(),
    this.loginCheckJs = const Value.absent(),
    this.singleUrl = const Value.absent(),
    this.enableJs = const Value.absent(),
    this.enabledCookieJar = const Value.absent(),
    this.loadWithBaseUrl = const Value.absent(),
    this.cacheFirst = const Value.absent(),
    this.preload = const Value.absent(),
    this.showWebLog = const Value.absent(),
    this.injectJs = const Value.absent(),
    this.jsUrlInterceptor = const Value.absent(),
    this.style = const Value.absent(),
    this.articleStyle = const Value.absent(),
    this.articleListRule = const Value.absent(),
    this.articleTitleRule = const Value.absent(),
    this.articleDescriptionRule = const Value.absent(),
    this.articleContentRule = const Value.absent(),
    this.articleUrlRule = const Value.absent(),
    this.articleImageRule = const Value.absent(),
    this.articleTimeRule = const Value.absent(),
    this.articleNextPageRule = const Value.absent(),
    this.coverDecodeJs = const Value.absent(),
    this.contentWhitelist = const Value.absent(),
    this.contentBlacklist = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceUrl = Value(sourceUrl);
  static Insertable<SubscriptionSource> custom({
    Expression<String>? sourceUrl,
    Expression<String>? sourceName,
    Expression<String>? sourceIcon,
    Expression<String>? sourceGroup,
    Expression<String>? sourceComment,
    Expression<bool>? enabled,
    Expression<int>? lastUpdateTime,
    Expression<int>? customOrder,
    Expression<String>? header,
    Expression<String>? variable,
    Expression<String>? variableComment,
    Expression<String>? sortUrl,
    Expression<String>? jsLib,
    Expression<String>? concurrentRate,
    Expression<String>? loginUrl,
    Expression<String>? loginUi,
    Expression<String>? loginCheckJs,
    Expression<bool>? singleUrl,
    Expression<bool>? enableJs,
    Expression<bool>? enabledCookieJar,
    Expression<bool>? loadWithBaseUrl,
    Expression<bool>? cacheFirst,
    Expression<bool>? preload,
    Expression<bool>? showWebLog,
    Expression<String>? injectJs,
    Expression<String>? jsUrlInterceptor,
    Expression<String>? style,
    Expression<int>? articleStyle,
    Expression<String>? articleListRule,
    Expression<String>? articleTitleRule,
    Expression<String>? articleDescriptionRule,
    Expression<String>? articleContentRule,
    Expression<String>? articleUrlRule,
    Expression<String>? articleImageRule,
    Expression<String>? articleTimeRule,
    Expression<String>? articleNextPageRule,
    Expression<String>? coverDecodeJs,
    Expression<String>? contentWhitelist,
    Expression<String>? contentBlacklist,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (sourceName != null) 'source_name': sourceName,
      if (sourceIcon != null) 'source_icon': sourceIcon,
      if (sourceGroup != null) 'source_group': sourceGroup,
      if (sourceComment != null) 'source_comment': sourceComment,
      if (enabled != null) 'enabled': enabled,
      if (lastUpdateTime != null) 'last_update_time': lastUpdateTime,
      if (customOrder != null) 'custom_order': customOrder,
      if (header != null) 'header': header,
      if (variable != null) 'variable': variable,
      if (variableComment != null) 'variable_comment': variableComment,
      if (sortUrl != null) 'sort_url': sortUrl,
      if (jsLib != null) 'js_lib': jsLib,
      if (concurrentRate != null) 'concurrent_rate': concurrentRate,
      if (loginUrl != null) 'login_url': loginUrl,
      if (loginUi != null) 'login_ui': loginUi,
      if (loginCheckJs != null) 'login_check_js': loginCheckJs,
      if (singleUrl != null) 'single_url': singleUrl,
      if (enableJs != null) 'enable_js': enableJs,
      if (enabledCookieJar != null) 'enabled_cookie_jar': enabledCookieJar,
      if (loadWithBaseUrl != null) 'load_with_base_url': loadWithBaseUrl,
      if (cacheFirst != null) 'cache_first': cacheFirst,
      if (preload != null) 'preload': preload,
      if (showWebLog != null) 'show_web_log': showWebLog,
      if (injectJs != null) 'inject_js': injectJs,
      if (jsUrlInterceptor != null) 'js_url_interceptor': jsUrlInterceptor,
      if (style != null) 'style': style,
      if (articleStyle != null) 'article_style': articleStyle,
      if (articleListRule != null) 'article_list_rule': articleListRule,
      if (articleTitleRule != null) 'article_title_rule': articleTitleRule,
      if (articleDescriptionRule != null)
        'article_description_rule': articleDescriptionRule,
      if (articleContentRule != null)
        'article_content_rule': articleContentRule,
      if (articleUrlRule != null) 'article_url_rule': articleUrlRule,
      if (articleImageRule != null) 'article_image_rule': articleImageRule,
      if (articleTimeRule != null) 'article_time_rule': articleTimeRule,
      if (articleNextPageRule != null)
        'article_next_page_rule': articleNextPageRule,
      if (coverDecodeJs != null) 'cover_decode_js': coverDecodeJs,
      if (contentWhitelist != null) 'content_whitelist': contentWhitelist,
      if (contentBlacklist != null) 'content_blacklist': contentBlacklist,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubscriptionSourcesCompanion copyWith({
    Value<String>? sourceUrl,
    Value<String>? sourceName,
    Value<String?>? sourceIcon,
    Value<String?>? sourceGroup,
    Value<String?>? sourceComment,
    Value<bool>? enabled,
    Value<int>? lastUpdateTime,
    Value<int>? customOrder,
    Value<String?>? header,
    Value<String?>? variable,
    Value<String?>? variableComment,
    Value<String?>? sortUrl,
    Value<String?>? jsLib,
    Value<String?>? concurrentRate,
    Value<String?>? loginUrl,
    Value<String?>? loginUi,
    Value<String?>? loginCheckJs,
    Value<bool>? singleUrl,
    Value<bool>? enableJs,
    Value<bool>? enabledCookieJar,
    Value<bool>? loadWithBaseUrl,
    Value<bool>? cacheFirst,
    Value<bool>? preload,
    Value<bool>? showWebLog,
    Value<String?>? injectJs,
    Value<String?>? jsUrlInterceptor,
    Value<String?>? style,
    Value<int>? articleStyle,
    Value<String?>? articleListRule,
    Value<String?>? articleTitleRule,
    Value<String?>? articleDescriptionRule,
    Value<String?>? articleContentRule,
    Value<String?>? articleUrlRule,
    Value<String?>? articleImageRule,
    Value<String?>? articleTimeRule,
    Value<String?>? articleNextPageRule,
    Value<String?>? coverDecodeJs,
    Value<String?>? contentWhitelist,
    Value<String?>? contentBlacklist,
    Value<int>? rowid,
  }) {
    return SubscriptionSourcesCompanion(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      sourceName: sourceName ?? this.sourceName,
      sourceIcon: sourceIcon ?? this.sourceIcon,
      sourceGroup: sourceGroup ?? this.sourceGroup,
      sourceComment: sourceComment ?? this.sourceComment,
      enabled: enabled ?? this.enabled,
      lastUpdateTime: lastUpdateTime ?? this.lastUpdateTime,
      customOrder: customOrder ?? this.customOrder,
      header: header ?? this.header,
      variable: variable ?? this.variable,
      variableComment: variableComment ?? this.variableComment,
      sortUrl: sortUrl ?? this.sortUrl,
      jsLib: jsLib ?? this.jsLib,
      concurrentRate: concurrentRate ?? this.concurrentRate,
      loginUrl: loginUrl ?? this.loginUrl,
      loginUi: loginUi ?? this.loginUi,
      loginCheckJs: loginCheckJs ?? this.loginCheckJs,
      singleUrl: singleUrl ?? this.singleUrl,
      enableJs: enableJs ?? this.enableJs,
      enabledCookieJar: enabledCookieJar ?? this.enabledCookieJar,
      loadWithBaseUrl: loadWithBaseUrl ?? this.loadWithBaseUrl,
      cacheFirst: cacheFirst ?? this.cacheFirst,
      preload: preload ?? this.preload,
      showWebLog: showWebLog ?? this.showWebLog,
      injectJs: injectJs ?? this.injectJs,
      jsUrlInterceptor: jsUrlInterceptor ?? this.jsUrlInterceptor,
      style: style ?? this.style,
      articleStyle: articleStyle ?? this.articleStyle,
      articleListRule: articleListRule ?? this.articleListRule,
      articleTitleRule: articleTitleRule ?? this.articleTitleRule,
      articleDescriptionRule:
          articleDescriptionRule ?? this.articleDescriptionRule,
      articleContentRule: articleContentRule ?? this.articleContentRule,
      articleUrlRule: articleUrlRule ?? this.articleUrlRule,
      articleImageRule: articleImageRule ?? this.articleImageRule,
      articleTimeRule: articleTimeRule ?? this.articleTimeRule,
      articleNextPageRule: articleNextPageRule ?? this.articleNextPageRule,
      coverDecodeJs: coverDecodeJs ?? this.coverDecodeJs,
      contentWhitelist: contentWhitelist ?? this.contentWhitelist,
      contentBlacklist: contentBlacklist ?? this.contentBlacklist,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (sourceName.present) {
      map['source_name'] = Variable<String>(sourceName.value);
    }
    if (sourceIcon.present) {
      map['source_icon'] = Variable<String>(sourceIcon.value);
    }
    if (sourceGroup.present) {
      map['source_group'] = Variable<String>(sourceGroup.value);
    }
    if (sourceComment.present) {
      map['source_comment'] = Variable<String>(sourceComment.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (lastUpdateTime.present) {
      map['last_update_time'] = Variable<int>(lastUpdateTime.value);
    }
    if (customOrder.present) {
      map['custom_order'] = Variable<int>(customOrder.value);
    }
    if (header.present) {
      map['header'] = Variable<String>(header.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (variableComment.present) {
      map['variable_comment'] = Variable<String>(variableComment.value);
    }
    if (sortUrl.present) {
      map['sort_url'] = Variable<String>(sortUrl.value);
    }
    if (jsLib.present) {
      map['js_lib'] = Variable<String>(jsLib.value);
    }
    if (concurrentRate.present) {
      map['concurrent_rate'] = Variable<String>(concurrentRate.value);
    }
    if (loginUrl.present) {
      map['login_url'] = Variable<String>(loginUrl.value);
    }
    if (loginUi.present) {
      map['login_ui'] = Variable<String>(loginUi.value);
    }
    if (loginCheckJs.present) {
      map['login_check_js'] = Variable<String>(loginCheckJs.value);
    }
    if (singleUrl.present) {
      map['single_url'] = Variable<bool>(singleUrl.value);
    }
    if (enableJs.present) {
      map['enable_js'] = Variable<bool>(enableJs.value);
    }
    if (enabledCookieJar.present) {
      map['enabled_cookie_jar'] = Variable<bool>(enabledCookieJar.value);
    }
    if (loadWithBaseUrl.present) {
      map['load_with_base_url'] = Variable<bool>(loadWithBaseUrl.value);
    }
    if (cacheFirst.present) {
      map['cache_first'] = Variable<bool>(cacheFirst.value);
    }
    if (preload.present) {
      map['preload'] = Variable<bool>(preload.value);
    }
    if (showWebLog.present) {
      map['show_web_log'] = Variable<bool>(showWebLog.value);
    }
    if (injectJs.present) {
      map['inject_js'] = Variable<String>(injectJs.value);
    }
    if (jsUrlInterceptor.present) {
      map['js_url_interceptor'] = Variable<String>(jsUrlInterceptor.value);
    }
    if (style.present) {
      map['style'] = Variable<String>(style.value);
    }
    if (articleStyle.present) {
      map['article_style'] = Variable<int>(articleStyle.value);
    }
    if (articleListRule.present) {
      map['article_list_rule'] = Variable<String>(articleListRule.value);
    }
    if (articleTitleRule.present) {
      map['article_title_rule'] = Variable<String>(articleTitleRule.value);
    }
    if (articleDescriptionRule.present) {
      map['article_description_rule'] = Variable<String>(
        articleDescriptionRule.value,
      );
    }
    if (articleContentRule.present) {
      map['article_content_rule'] = Variable<String>(articleContentRule.value);
    }
    if (articleUrlRule.present) {
      map['article_url_rule'] = Variable<String>(articleUrlRule.value);
    }
    if (articleImageRule.present) {
      map['article_image_rule'] = Variable<String>(articleImageRule.value);
    }
    if (articleTimeRule.present) {
      map['article_time_rule'] = Variable<String>(articleTimeRule.value);
    }
    if (articleNextPageRule.present) {
      map['article_next_page_rule'] = Variable<String>(
        articleNextPageRule.value,
      );
    }
    if (coverDecodeJs.present) {
      map['cover_decode_js'] = Variable<String>(coverDecodeJs.value);
    }
    if (contentWhitelist.present) {
      map['content_whitelist'] = Variable<String>(contentWhitelist.value);
    }
    if (contentBlacklist.present) {
      map['content_blacklist'] = Variable<String>(contentBlacklist.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionSourcesCompanion(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('sourceName: $sourceName, ')
          ..write('sourceIcon: $sourceIcon, ')
          ..write('sourceGroup: $sourceGroup, ')
          ..write('sourceComment: $sourceComment, ')
          ..write('enabled: $enabled, ')
          ..write('lastUpdateTime: $lastUpdateTime, ')
          ..write('customOrder: $customOrder, ')
          ..write('header: $header, ')
          ..write('variable: $variable, ')
          ..write('variableComment: $variableComment, ')
          ..write('sortUrl: $sortUrl, ')
          ..write('jsLib: $jsLib, ')
          ..write('concurrentRate: $concurrentRate, ')
          ..write('loginUrl: $loginUrl, ')
          ..write('loginUi: $loginUi, ')
          ..write('loginCheckJs: $loginCheckJs, ')
          ..write('singleUrl: $singleUrl, ')
          ..write('enableJs: $enableJs, ')
          ..write('enabledCookieJar: $enabledCookieJar, ')
          ..write('loadWithBaseUrl: $loadWithBaseUrl, ')
          ..write('cacheFirst: $cacheFirst, ')
          ..write('preload: $preload, ')
          ..write('showWebLog: $showWebLog, ')
          ..write('injectJs: $injectJs, ')
          ..write('jsUrlInterceptor: $jsUrlInterceptor, ')
          ..write('style: $style, ')
          ..write('articleStyle: $articleStyle, ')
          ..write('articleListRule: $articleListRule, ')
          ..write('articleTitleRule: $articleTitleRule, ')
          ..write('articleDescriptionRule: $articleDescriptionRule, ')
          ..write('articleContentRule: $articleContentRule, ')
          ..write('articleUrlRule: $articleUrlRule, ')
          ..write('articleImageRule: $articleImageRule, ')
          ..write('articleTimeRule: $articleTimeRule, ')
          ..write('articleNextPageRule: $articleNextPageRule, ')
          ..write('coverDecodeJs: $coverDecodeJs, ')
          ..write('contentWhitelist: $contentWhitelist, ')
          ..write('contentBlacklist: $contentBlacklist, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SubscriptionArticlesTable extends SubscriptionArticles
    with TableInfo<$SubscriptionArticlesTable, SubscriptionArticle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SubscriptionArticlesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _articleUrlMeta = const VerificationMeta(
    'articleUrl',
  );
  @override
  late final GeneratedColumn<String> articleUrl = GeneratedColumn<String>(
    'article_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageUrlMeta = const VerificationMeta(
    'imageUrl',
  );
  @override
  late final GeneratedColumn<String> imageUrl = GeneratedColumn<String>(
    'image_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishTimeMeta = const VerificationMeta(
    'publishTime',
  );
  @override
  late final GeneratedColumn<int> publishTime = GeneratedColumn<int>(
    'publish_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isReadMeta = const VerificationMeta('isRead');
  @override
  late final GeneratedColumn<bool> isRead = GeneratedColumn<bool>(
    'is_read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_read" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isStarredMeta = const VerificationMeta(
    'isStarred',
  );
  @override
  late final GeneratedColumn<bool> isStarred = GeneratedColumn<bool>(
    'is_starred',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_starred" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _variableMeta = const VerificationMeta(
    'variable',
  );
  @override
  late final GeneratedColumn<String> variable = GeneratedColumn<String>(
    'variable',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    sourceUrl,
    title,
    articleUrl,
    description,
    content,
    imageUrl,
    publishTime,
    isRead,
    isStarred,
    variable,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'subscription_articles';
  @override
  VerificationContext validateIntegrity(
    Insertable<SubscriptionArticle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceUrlMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('article_url')) {
      context.handle(
        _articleUrlMeta,
        articleUrl.isAcceptableOrUnknown(data['article_url']!, _articleUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_articleUrlMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    }
    if (data.containsKey('image_url')) {
      context.handle(
        _imageUrlMeta,
        imageUrl.isAcceptableOrUnknown(data['image_url']!, _imageUrlMeta),
      );
    }
    if (data.containsKey('publish_time')) {
      context.handle(
        _publishTimeMeta,
        publishTime.isAcceptableOrUnknown(
          data['publish_time']!,
          _publishTimeMeta,
        ),
      );
    }
    if (data.containsKey('is_read')) {
      context.handle(
        _isReadMeta,
        isRead.isAcceptableOrUnknown(data['is_read']!, _isReadMeta),
      );
    }
    if (data.containsKey('is_starred')) {
      context.handle(
        _isStarredMeta,
        isStarred.isAcceptableOrUnknown(data['is_starred']!, _isStarredMeta),
      );
    }
    if (data.containsKey('variable')) {
      context.handle(
        _variableMeta,
        variable.isAcceptableOrUnknown(data['variable']!, _variableMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceUrl, articleUrl};
  @override
  SubscriptionArticle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SubscriptionArticle(
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      articleUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}article_url'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      ),
      imageUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_url'],
      ),
      publishTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}publish_time'],
      )!,
      isRead: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_read'],
      )!,
      isStarred: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_starred'],
      )!,
      variable: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}variable'],
      ),
    );
  }

  @override
  $SubscriptionArticlesTable createAlias(String alias) {
    return $SubscriptionArticlesTable(attachedDatabase, alias);
  }
}

class SubscriptionArticle extends DataClass
    implements Insertable<SubscriptionArticle> {
  final String sourceUrl;
  final String title;
  final String articleUrl;
  final String? description;
  final String? content;
  final String? imageUrl;
  final int publishTime;
  final bool isRead;
  final bool isStarred;
  final String? variable;
  const SubscriptionArticle({
    required this.sourceUrl,
    required this.title,
    required this.articleUrl,
    this.description,
    this.content,
    this.imageUrl,
    required this.publishTime,
    required this.isRead,
    required this.isStarred,
    this.variable,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_url'] = Variable<String>(sourceUrl);
    map['title'] = Variable<String>(title);
    map['article_url'] = Variable<String>(articleUrl);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || content != null) {
      map['content'] = Variable<String>(content);
    }
    if (!nullToAbsent || imageUrl != null) {
      map['image_url'] = Variable<String>(imageUrl);
    }
    map['publish_time'] = Variable<int>(publishTime);
    map['is_read'] = Variable<bool>(isRead);
    map['is_starred'] = Variable<bool>(isStarred);
    if (!nullToAbsent || variable != null) {
      map['variable'] = Variable<String>(variable);
    }
    return map;
  }

  SubscriptionArticlesCompanion toCompanion(bool nullToAbsent) {
    return SubscriptionArticlesCompanion(
      sourceUrl: Value(sourceUrl),
      title: Value(title),
      articleUrl: Value(articleUrl),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      content: content == null && nullToAbsent
          ? const Value.absent()
          : Value(content),
      imageUrl: imageUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(imageUrl),
      publishTime: Value(publishTime),
      isRead: Value(isRead),
      isStarred: Value(isStarred),
      variable: variable == null && nullToAbsent
          ? const Value.absent()
          : Value(variable),
    );
  }

  factory SubscriptionArticle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SubscriptionArticle(
      sourceUrl: serializer.fromJson<String>(json['sourceUrl']),
      title: serializer.fromJson<String>(json['title']),
      articleUrl: serializer.fromJson<String>(json['articleUrl']),
      description: serializer.fromJson<String?>(json['description']),
      content: serializer.fromJson<String?>(json['content']),
      imageUrl: serializer.fromJson<String?>(json['imageUrl']),
      publishTime: serializer.fromJson<int>(json['publishTime']),
      isRead: serializer.fromJson<bool>(json['isRead']),
      isStarred: serializer.fromJson<bool>(json['isStarred']),
      variable: serializer.fromJson<String?>(json['variable']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceUrl': serializer.toJson<String>(sourceUrl),
      'title': serializer.toJson<String>(title),
      'articleUrl': serializer.toJson<String>(articleUrl),
      'description': serializer.toJson<String?>(description),
      'content': serializer.toJson<String?>(content),
      'imageUrl': serializer.toJson<String?>(imageUrl),
      'publishTime': serializer.toJson<int>(publishTime),
      'isRead': serializer.toJson<bool>(isRead),
      'isStarred': serializer.toJson<bool>(isStarred),
      'variable': serializer.toJson<String?>(variable),
    };
  }

  SubscriptionArticle copyWith({
    String? sourceUrl,
    String? title,
    String? articleUrl,
    Value<String?> description = const Value.absent(),
    Value<String?> content = const Value.absent(),
    Value<String?> imageUrl = const Value.absent(),
    int? publishTime,
    bool? isRead,
    bool? isStarred,
    Value<String?> variable = const Value.absent(),
  }) => SubscriptionArticle(
    sourceUrl: sourceUrl ?? this.sourceUrl,
    title: title ?? this.title,
    articleUrl: articleUrl ?? this.articleUrl,
    description: description.present ? description.value : this.description,
    content: content.present ? content.value : this.content,
    imageUrl: imageUrl.present ? imageUrl.value : this.imageUrl,
    publishTime: publishTime ?? this.publishTime,
    isRead: isRead ?? this.isRead,
    isStarred: isStarred ?? this.isStarred,
    variable: variable.present ? variable.value : this.variable,
  );
  SubscriptionArticle copyWithCompanion(SubscriptionArticlesCompanion data) {
    return SubscriptionArticle(
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      title: data.title.present ? data.title.value : this.title,
      articleUrl: data.articleUrl.present
          ? data.articleUrl.value
          : this.articleUrl,
      description: data.description.present
          ? data.description.value
          : this.description,
      content: data.content.present ? data.content.value : this.content,
      imageUrl: data.imageUrl.present ? data.imageUrl.value : this.imageUrl,
      publishTime: data.publishTime.present
          ? data.publishTime.value
          : this.publishTime,
      isRead: data.isRead.present ? data.isRead.value : this.isRead,
      isStarred: data.isStarred.present ? data.isStarred.value : this.isStarred,
      variable: data.variable.present ? data.variable.value : this.variable,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionArticle(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('title: $title, ')
          ..write('articleUrl: $articleUrl, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('publishTime: $publishTime, ')
          ..write('isRead: $isRead, ')
          ..write('isStarred: $isStarred, ')
          ..write('variable: $variable')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    sourceUrl,
    title,
    articleUrl,
    description,
    content,
    imageUrl,
    publishTime,
    isRead,
    isStarred,
    variable,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SubscriptionArticle &&
          other.sourceUrl == this.sourceUrl &&
          other.title == this.title &&
          other.articleUrl == this.articleUrl &&
          other.description == this.description &&
          other.content == this.content &&
          other.imageUrl == this.imageUrl &&
          other.publishTime == this.publishTime &&
          other.isRead == this.isRead &&
          other.isStarred == this.isStarred &&
          other.variable == this.variable);
}

class SubscriptionArticlesCompanion
    extends UpdateCompanion<SubscriptionArticle> {
  final Value<String> sourceUrl;
  final Value<String> title;
  final Value<String> articleUrl;
  final Value<String?> description;
  final Value<String?> content;
  final Value<String?> imageUrl;
  final Value<int> publishTime;
  final Value<bool> isRead;
  final Value<bool> isStarred;
  final Value<String?> variable;
  final Value<int> rowid;
  const SubscriptionArticlesCompanion({
    this.sourceUrl = const Value.absent(),
    this.title = const Value.absent(),
    this.articleUrl = const Value.absent(),
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.publishTime = const Value.absent(),
    this.isRead = const Value.absent(),
    this.isStarred = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SubscriptionArticlesCompanion.insert({
    required String sourceUrl,
    required String title,
    required String articleUrl,
    this.description = const Value.absent(),
    this.content = const Value.absent(),
    this.imageUrl = const Value.absent(),
    this.publishTime = const Value.absent(),
    this.isRead = const Value.absent(),
    this.isStarred = const Value.absent(),
    this.variable = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : sourceUrl = Value(sourceUrl),
       title = Value(title),
       articleUrl = Value(articleUrl);
  static Insertable<SubscriptionArticle> custom({
    Expression<String>? sourceUrl,
    Expression<String>? title,
    Expression<String>? articleUrl,
    Expression<String>? description,
    Expression<String>? content,
    Expression<String>? imageUrl,
    Expression<int>? publishTime,
    Expression<bool>? isRead,
    Expression<bool>? isStarred,
    Expression<String>? variable,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (title != null) 'title': title,
      if (articleUrl != null) 'article_url': articleUrl,
      if (description != null) 'description': description,
      if (content != null) 'content': content,
      if (imageUrl != null) 'image_url': imageUrl,
      if (publishTime != null) 'publish_time': publishTime,
      if (isRead != null) 'is_read': isRead,
      if (isStarred != null) 'is_starred': isStarred,
      if (variable != null) 'variable': variable,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SubscriptionArticlesCompanion copyWith({
    Value<String>? sourceUrl,
    Value<String>? title,
    Value<String>? articleUrl,
    Value<String?>? description,
    Value<String?>? content,
    Value<String?>? imageUrl,
    Value<int>? publishTime,
    Value<bool>? isRead,
    Value<bool>? isStarred,
    Value<String?>? variable,
    Value<int>? rowid,
  }) {
    return SubscriptionArticlesCompanion(
      sourceUrl: sourceUrl ?? this.sourceUrl,
      title: title ?? this.title,
      articleUrl: articleUrl ?? this.articleUrl,
      description: description ?? this.description,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      publishTime: publishTime ?? this.publishTime,
      isRead: isRead ?? this.isRead,
      isStarred: isStarred ?? this.isStarred,
      variable: variable ?? this.variable,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (articleUrl.present) {
      map['article_url'] = Variable<String>(articleUrl.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (imageUrl.present) {
      map['image_url'] = Variable<String>(imageUrl.value);
    }
    if (publishTime.present) {
      map['publish_time'] = Variable<int>(publishTime.value);
    }
    if (isRead.present) {
      map['is_read'] = Variable<bool>(isRead.value);
    }
    if (isStarred.present) {
      map['is_starred'] = Variable<bool>(isStarred.value);
    }
    if (variable.present) {
      map['variable'] = Variable<String>(variable.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SubscriptionArticlesCompanion(')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('title: $title, ')
          ..write('articleUrl: $articleUrl, ')
          ..write('description: $description, ')
          ..write('content: $content, ')
          ..write('imageUrl: $imageUrl, ')
          ..write('publishTime: $publishTime, ')
          ..write('isRead: $isRead, ')
          ..write('isStarred: $isStarred, ')
          ..write('variable: $variable, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BooksTable books = $BooksTable(this);
  late final $BookGroupsTable bookGroups = $BookGroupsTable(this);
  late final $BookSourcesTable bookSources = $BookSourcesTable(this);
  late final $ChaptersTable chapters = $ChaptersTable(this);
  late final $SearchBooksTable searchBooks = $SearchBooksTable(this);
  late final $SearchKeywordsTable searchKeywords = $SearchKeywordsTable(this);
  late final $ReplaceRulesTable replaceRules = $ReplaceRulesTable(this);
  late final $BookmarksTable bookmarks = $BookmarksTable(this);
  late final $CookiesTable cookies = $CookiesTable(this);
  late final $RssSourcesTable rssSources = $RssSourcesTable(this);
  late final $RssArticlesTable rssArticles = $RssArticlesTable(this);
  late final $RssStarsTable rssStars = $RssStarsTable(this);
  late final $RssReadRecordsTable rssReadRecords = $RssReadRecordsTable(this);
  late final $TxtTocRulesTable txtTocRules = $TxtTocRulesTable(this);
  late final $ReadRecordsTable readRecords = $ReadRecordsTable(this);
  late final $HttpTTSTable httpTTS = $HttpTTSTable(this);
  late final $CachesTable caches = $CachesTable(this);
  late final $RuleSubsTable ruleSubs = $RuleSubsTable(this);
  late final $DictRulesTable dictRules = $DictRulesTable(this);
  late final $KeyboardAssistsTable keyboardAssists = $KeyboardAssistsTable(
    this,
  );
  late final $ServersTable servers = $ServersTable(this);
  late final $SubscriptionSourcesTable subscriptionSources =
      $SubscriptionSourcesTable(this);
  late final $SubscriptionArticlesTable subscriptionArticles =
      $SubscriptionArticlesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    books,
    bookGroups,
    bookSources,
    chapters,
    searchBooks,
    searchKeywords,
    replaceRules,
    bookmarks,
    cookies,
    rssSources,
    rssArticles,
    rssStars,
    rssReadRecords,
    txtTocRules,
    readRecords,
    httpTTS,
    caches,
    ruleSubs,
    dictRules,
    keyboardAssists,
    servers,
    subscriptionSources,
    subscriptionArticles,
  ];
}

typedef $$BooksTableCreateCompanionBuilder =
    BooksCompanion Function({
      Value<String> bookUrl,
      Value<String> tocUrl,
      Value<String> origin,
      Value<String> originName,
      Value<String> name,
      Value<String> author,
      Value<String?> kind,
      Value<String?> customTag,
      Value<String?> coverUrl,
      Value<String?> customCoverUrl,
      Value<String?> intro,
      Value<String?> customIntro,
      Value<String?> charset,
      Value<int> type,
      Value<int> group,
      Value<String?> latestChapterTitle,
      Value<int> latestChapterTime,
      Value<int> lastCheckTime,
      Value<int> lastCheckCount,
      Value<int> totalChapterNum,
      Value<String?> durChapterTitle,
      Value<int> durChapterIndex,
      Value<int> durChapterPos,
      Value<int> durChapterTime,
      Value<String?> wordCount,
      Value<bool> canUpdate,
      Value<int> order,
      Value<int> originOrder,
      Value<String?> variable,
      Value<String?> readConfig,
      Value<int> syncTime,
      Value<int> rowid,
    });
typedef $$BooksTableUpdateCompanionBuilder =
    BooksCompanion Function({
      Value<String> bookUrl,
      Value<String> tocUrl,
      Value<String> origin,
      Value<String> originName,
      Value<String> name,
      Value<String> author,
      Value<String?> kind,
      Value<String?> customTag,
      Value<String?> coverUrl,
      Value<String?> customCoverUrl,
      Value<String?> intro,
      Value<String?> customIntro,
      Value<String?> charset,
      Value<int> type,
      Value<int> group,
      Value<String?> latestChapterTitle,
      Value<int> latestChapterTime,
      Value<int> lastCheckTime,
      Value<int> lastCheckCount,
      Value<int> totalChapterNum,
      Value<String?> durChapterTitle,
      Value<int> durChapterIndex,
      Value<int> durChapterPos,
      Value<int> durChapterTime,
      Value<String?> wordCount,
      Value<bool> canUpdate,
      Value<int> order,
      Value<int> originOrder,
      Value<String?> variable,
      Value<String?> readConfig,
      Value<int> syncTime,
      Value<int> rowid,
    });

class $$BooksTableFilterComposer extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customTag => $composableBuilder(
    column: $table.customTag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get canUpdate => $composableBuilder(
    column: $table.canUpdate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncTime => $composableBuilder(
    column: $table.syncTime,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customTag => $composableBuilder(
    column: $table.customTag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get canUpdate => $composableBuilder(
    column: $table.canUpdate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncTime => $composableBuilder(
    column: $table.syncTime,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get tocUrl =>
      $composableBuilder(column: $table.tocUrl, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get customTag =>
      $composableBuilder(column: $table.customTag, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get customCoverUrl => $composableBuilder(
    column: $table.customCoverUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get intro =>
      $composableBuilder(column: $table.intro, builder: (column) => column);

  GeneratedColumn<String> get customIntro => $composableBuilder(
    column: $table.customIntro,
    builder: (column) => column,
  );

  GeneratedColumn<String> get charset =>
      $composableBuilder(column: $table.charset, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<int> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get latestChapterTime => $composableBuilder(
    column: $table.latestChapterTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastCheckTime => $composableBuilder(
    column: $table.lastCheckTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastCheckCount => $composableBuilder(
    column: $table.lastCheckCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalChapterNum => $composableBuilder(
    column: $table.totalChapterNum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get durChapterTitle => $composableBuilder(
    column: $table.durChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterIndex => $composableBuilder(
    column: $table.durChapterIndex,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterPos => $composableBuilder(
    column: $table.durChapterPos,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durChapterTime => $composableBuilder(
    column: $table.durChapterTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<bool> get canUpdate =>
      $composableBuilder(column: $table.canUpdate, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get readConfig => $composableBuilder(
    column: $table.readConfig,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncTime =>
      $composableBuilder(column: $table.syncTime, builder: (column) => column);
}

class $$BooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BooksTable,
          Book,
          $$BooksTableFilterComposer,
          $$BooksTableOrderingComposer,
          $$BooksTableAnnotationComposer,
          $$BooksTableCreateCompanionBuilder,
          $$BooksTableUpdateCompanionBuilder,
          (Book, BaseReferences<_$AppDatabase, $BooksTable, Book>),
          Book,
          PrefetchHooks Function()
        > {
  $$BooksTableTableManager(_$AppDatabase db, $BooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> tocUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> customTag = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> customCoverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> customIntro = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> group = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> latestChapterTime = const Value.absent(),
                Value<int> lastCheckTime = const Value.absent(),
                Value<int> lastCheckCount = const Value.absent(),
                Value<int> totalChapterNum = const Value.absent(),
                Value<String?> durChapterTitle = const Value.absent(),
                Value<int> durChapterIndex = const Value.absent(),
                Value<int> durChapterPos = const Value.absent(),
                Value<int> durChapterTime = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<bool> canUpdate = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> readConfig = const Value.absent(),
                Value<int> syncTime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion(
                bookUrl: bookUrl,
                tocUrl: tocUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                customTag: customTag,
                coverUrl: coverUrl,
                customCoverUrl: customCoverUrl,
                intro: intro,
                customIntro: customIntro,
                charset: charset,
                type: type,
                group: group,
                latestChapterTitle: latestChapterTitle,
                latestChapterTime: latestChapterTime,
                lastCheckTime: lastCheckTime,
                lastCheckCount: lastCheckCount,
                totalChapterNum: totalChapterNum,
                durChapterTitle: durChapterTitle,
                durChapterIndex: durChapterIndex,
                durChapterPos: durChapterPos,
                durChapterTime: durChapterTime,
                wordCount: wordCount,
                canUpdate: canUpdate,
                order: order,
                originOrder: originOrder,
                variable: variable,
                readConfig: readConfig,
                syncTime: syncTime,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> tocUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> customTag = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> customCoverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<String?> customIntro = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<int> group = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> latestChapterTime = const Value.absent(),
                Value<int> lastCheckTime = const Value.absent(),
                Value<int> lastCheckCount = const Value.absent(),
                Value<int> totalChapterNum = const Value.absent(),
                Value<String?> durChapterTitle = const Value.absent(),
                Value<int> durChapterIndex = const Value.absent(),
                Value<int> durChapterPos = const Value.absent(),
                Value<int> durChapterTime = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<bool> canUpdate = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> readConfig = const Value.absent(),
                Value<int> syncTime = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion.insert(
                bookUrl: bookUrl,
                tocUrl: tocUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                customTag: customTag,
                coverUrl: coverUrl,
                customCoverUrl: customCoverUrl,
                intro: intro,
                customIntro: customIntro,
                charset: charset,
                type: type,
                group: group,
                latestChapterTitle: latestChapterTitle,
                latestChapterTime: latestChapterTime,
                lastCheckTime: lastCheckTime,
                lastCheckCount: lastCheckCount,
                totalChapterNum: totalChapterNum,
                durChapterTitle: durChapterTitle,
                durChapterIndex: durChapterIndex,
                durChapterPos: durChapterPos,
                durChapterTime: durChapterTime,
                wordCount: wordCount,
                canUpdate: canUpdate,
                order: order,
                originOrder: originOrder,
                variable: variable,
                readConfig: readConfig,
                syncTime: syncTime,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BooksTable,
      Book,
      $$BooksTableFilterComposer,
      $$BooksTableOrderingComposer,
      $$BooksTableAnnotationComposer,
      $$BooksTableCreateCompanionBuilder,
      $$BooksTableUpdateCompanionBuilder,
      (Book, BaseReferences<_$AppDatabase, $BooksTable, Book>),
      Book,
      PrefetchHooks Function()
    >;
typedef $$BookGroupsTableCreateCompanionBuilder =
    BookGroupsCompanion Function({
      Value<int> groupId,
      Value<String> groupName,
      Value<bool> show,
      Value<int> order,
      Value<String?> cover,
      Value<String?> variable,
      Value<int?> bookSort,
      Value<int?> bookOrder,
    });
typedef $$BookGroupsTableUpdateCompanionBuilder =
    BookGroupsCompanion Function({
      Value<int> groupId,
      Value<String> groupName,
      Value<bool> show,
      Value<int> order,
      Value<String?> cover,
      Value<String?> variable,
      Value<int?> bookSort,
      Value<int?> bookOrder,
    });

class $$BookGroupsTableFilterComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get show => $composableBuilder(
    column: $table.show,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookSort => $composableBuilder(
    column: $table.bookSort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookOrder => $composableBuilder(
    column: $table.bookOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookGroupsTableOrderingComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get groupId => $composableBuilder(
    column: $table.groupId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get groupName => $composableBuilder(
    column: $table.groupName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get show => $composableBuilder(
    column: $table.show,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cover => $composableBuilder(
    column: $table.cover,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookSort => $composableBuilder(
    column: $table.bookSort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookOrder => $composableBuilder(
    column: $table.bookOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookGroupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookGroupsTable> {
  $$BookGroupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<String> get groupName =>
      $composableBuilder(column: $table.groupName, builder: (column) => column);

  GeneratedColumn<bool> get show =>
      $composableBuilder(column: $table.show, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<String> get cover =>
      $composableBuilder(column: $table.cover, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get bookSort =>
      $composableBuilder(column: $table.bookSort, builder: (column) => column);

  GeneratedColumn<int> get bookOrder =>
      $composableBuilder(column: $table.bookOrder, builder: (column) => column);
}

class $$BookGroupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookGroupsTable,
          BookGroup,
          $$BookGroupsTableFilterComposer,
          $$BookGroupsTableOrderingComposer,
          $$BookGroupsTableAnnotationComposer,
          $$BookGroupsTableCreateCompanionBuilder,
          $$BookGroupsTableUpdateCompanionBuilder,
          (
            BookGroup,
            BaseReferences<_$AppDatabase, $BookGroupsTable, BookGroup>,
          ),
          BookGroup,
          PrefetchHooks Function()
        > {
  $$BookGroupsTableTableManager(_$AppDatabase db, $BookGroupsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookGroupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookGroupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookGroupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> groupId = const Value.absent(),
                Value<String> groupName = const Value.absent(),
                Value<bool> show = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<String?> cover = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int?> bookSort = const Value.absent(),
                Value<int?> bookOrder = const Value.absent(),
              }) => BookGroupsCompanion(
                groupId: groupId,
                groupName: groupName,
                show: show,
                order: order,
                cover: cover,
                variable: variable,
                bookSort: bookSort,
                bookOrder: bookOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> groupId = const Value.absent(),
                Value<String> groupName = const Value.absent(),
                Value<bool> show = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<String?> cover = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int?> bookSort = const Value.absent(),
                Value<int?> bookOrder = const Value.absent(),
              }) => BookGroupsCompanion.insert(
                groupId: groupId,
                groupName: groupName,
                show: show,
                order: order,
                cover: cover,
                variable: variable,
                bookSort: bookSort,
                bookOrder: bookOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookGroupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookGroupsTable,
      BookGroup,
      $$BookGroupsTableFilterComposer,
      $$BookGroupsTableOrderingComposer,
      $$BookGroupsTableAnnotationComposer,
      $$BookGroupsTableCreateCompanionBuilder,
      $$BookGroupsTableUpdateCompanionBuilder,
      (BookGroup, BaseReferences<_$AppDatabase, $BookGroupsTable, BookGroup>),
      BookGroup,
      PrefetchHooks Function()
    >;
typedef $$BookSourcesTableCreateCompanionBuilder =
    BookSourcesCompanion Function({
      required String bookSourceUrl,
      required String bookSourceName,
      Value<String?> bookSourceGroup,
      Value<int> bookSourceType,
      Value<String?> bookUrlPattern,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<bool> enabledExplore,
      Value<String?> jsLib,
      Value<bool?> enabledCookieJar,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> coverDecodeJs,
      Value<String?> bookSourceComment,
      Value<String?> variableComment,
      Value<String?> variable,
      Value<int> lastUpdateTime,
      Value<int> respondTime,
      Value<int> weight,
      Value<String?> exploreUrl,
      Value<String?> exploreScreen,
      Value<String?> searchUrl,
      Value<String?> ruleExplore,
      Value<String?> ruleSearch,
      Value<String?> ruleBookInfo,
      Value<String?> ruleToc,
      Value<String?> ruleContent,
      Value<String?> ruleReview,
      Value<String?> charset,
      Value<int> rowid,
    });
typedef $$BookSourcesTableUpdateCompanionBuilder =
    BookSourcesCompanion Function({
      Value<String> bookSourceUrl,
      Value<String> bookSourceName,
      Value<String?> bookSourceGroup,
      Value<int> bookSourceType,
      Value<String?> bookUrlPattern,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<bool> enabledExplore,
      Value<String?> jsLib,
      Value<bool?> enabledCookieJar,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<String?> coverDecodeJs,
      Value<String?> bookSourceComment,
      Value<String?> variableComment,
      Value<String?> variable,
      Value<int> lastUpdateTime,
      Value<int> respondTime,
      Value<int> weight,
      Value<String?> exploreUrl,
      Value<String?> exploreScreen,
      Value<String?> searchUrl,
      Value<String?> ruleExplore,
      Value<String?> ruleSearch,
      Value<String?> ruleBookInfo,
      Value<String?> ruleToc,
      Value<String?> ruleContent,
      Value<String?> ruleReview,
      Value<String?> charset,
      Value<int> rowid,
    });

class $$BookSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleToc => $composableBuilder(
    column: $table.ruleToc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weight => $composableBuilder(
    column: $table.weight,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchUrl => $composableBuilder(
    column: $table.searchUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleToc => $composableBuilder(
    column: $table.ruleToc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get charset => $composableBuilder(
    column: $table.charset,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookSourcesTable> {
  $$BookSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceName => $composableBuilder(
    column: $table.bookSourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceGroup => $composableBuilder(
    column: $table.bookSourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bookSourceType => $composableBuilder(
    column: $table.bookSourceType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookUrlPattern => $composableBuilder(
    column: $table.bookUrlPattern,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<bool> get enabledExplore => $composableBuilder(
    column: $table.enabledExplore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceComment => $composableBuilder(
    column: $table.bookSourceComment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get respondTime => $composableBuilder(
    column: $table.respondTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weight =>
      $composableBuilder(column: $table.weight, builder: (column) => column);

  GeneratedColumn<String> get exploreUrl => $composableBuilder(
    column: $table.exploreUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get exploreScreen => $composableBuilder(
    column: $table.exploreScreen,
    builder: (column) => column,
  );

  GeneratedColumn<String> get searchUrl =>
      $composableBuilder(column: $table.searchUrl, builder: (column) => column);

  GeneratedColumn<String> get ruleExplore => $composableBuilder(
    column: $table.ruleExplore,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleSearch => $composableBuilder(
    column: $table.ruleSearch,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleBookInfo => $composableBuilder(
    column: $table.ruleBookInfo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleToc =>
      $composableBuilder(column: $table.ruleToc, builder: (column) => column);

  GeneratedColumn<String> get ruleContent => $composableBuilder(
    column: $table.ruleContent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ruleReview => $composableBuilder(
    column: $table.ruleReview,
    builder: (column) => column,
  );

  GeneratedColumn<String> get charset =>
      $composableBuilder(column: $table.charset, builder: (column) => column);
}

class $$BookSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookSourcesTable,
          BookSource,
          $$BookSourcesTableFilterComposer,
          $$BookSourcesTableOrderingComposer,
          $$BookSourcesTableAnnotationComposer,
          $$BookSourcesTableCreateCompanionBuilder,
          $$BookSourcesTableUpdateCompanionBuilder,
          (
            BookSource,
            BaseReferences<_$AppDatabase, $BookSourcesTable, BookSource>,
          ),
          BookSource,
          PrefetchHooks Function()
        > {
  $$BookSourcesTableTableManager(_$AppDatabase db, $BookSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookSourceUrl = const Value.absent(),
                Value<String> bookSourceName = const Value.absent(),
                Value<String?> bookSourceGroup = const Value.absent(),
                Value<int> bookSourceType = const Value.absent(),
                Value<String?> bookUrlPattern = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> enabledExplore = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<bool?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> bookSourceComment = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> respondTime = const Value.absent(),
                Value<int> weight = const Value.absent(),
                Value<String?> exploreUrl = const Value.absent(),
                Value<String?> exploreScreen = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> ruleExplore = const Value.absent(),
                Value<String?> ruleSearch = const Value.absent(),
                Value<String?> ruleBookInfo = const Value.absent(),
                Value<String?> ruleToc = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> ruleReview = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourcesCompanion(
                bookSourceUrl: bookSourceUrl,
                bookSourceName: bookSourceName,
                bookSourceGroup: bookSourceGroup,
                bookSourceType: bookSourceType,
                bookUrlPattern: bookUrlPattern,
                customOrder: customOrder,
                enabled: enabled,
                enabledExplore: enabledExplore,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                bookSourceComment: bookSourceComment,
                variableComment: variableComment,
                variable: variable,
                lastUpdateTime: lastUpdateTime,
                respondTime: respondTime,
                weight: weight,
                exploreUrl: exploreUrl,
                exploreScreen: exploreScreen,
                searchUrl: searchUrl,
                ruleExplore: ruleExplore,
                ruleSearch: ruleSearch,
                ruleBookInfo: ruleBookInfo,
                ruleToc: ruleToc,
                ruleContent: ruleContent,
                ruleReview: ruleReview,
                charset: charset,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookSourceUrl,
                required String bookSourceName,
                Value<String?> bookSourceGroup = const Value.absent(),
                Value<int> bookSourceType = const Value.absent(),
                Value<String?> bookUrlPattern = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<bool> enabledExplore = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<bool?> enabledCookieJar = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> bookSourceComment = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> respondTime = const Value.absent(),
                Value<int> weight = const Value.absent(),
                Value<String?> exploreUrl = const Value.absent(),
                Value<String?> exploreScreen = const Value.absent(),
                Value<String?> searchUrl = const Value.absent(),
                Value<String?> ruleExplore = const Value.absent(),
                Value<String?> ruleSearch = const Value.absent(),
                Value<String?> ruleBookInfo = const Value.absent(),
                Value<String?> ruleToc = const Value.absent(),
                Value<String?> ruleContent = const Value.absent(),
                Value<String?> ruleReview = const Value.absent(),
                Value<String?> charset = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookSourcesCompanion.insert(
                bookSourceUrl: bookSourceUrl,
                bookSourceName: bookSourceName,
                bookSourceGroup: bookSourceGroup,
                bookSourceType: bookSourceType,
                bookUrlPattern: bookUrlPattern,
                customOrder: customOrder,
                enabled: enabled,
                enabledExplore: enabledExplore,
                jsLib: jsLib,
                enabledCookieJar: enabledCookieJar,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                coverDecodeJs: coverDecodeJs,
                bookSourceComment: bookSourceComment,
                variableComment: variableComment,
                variable: variable,
                lastUpdateTime: lastUpdateTime,
                respondTime: respondTime,
                weight: weight,
                exploreUrl: exploreUrl,
                exploreScreen: exploreScreen,
                searchUrl: searchUrl,
                ruleExplore: ruleExplore,
                ruleSearch: ruleSearch,
                ruleBookInfo: ruleBookInfo,
                ruleToc: ruleToc,
                ruleContent: ruleContent,
                ruleReview: ruleReview,
                charset: charset,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookSourcesTable,
      BookSource,
      $$BookSourcesTableFilterComposer,
      $$BookSourcesTableOrderingComposer,
      $$BookSourcesTableAnnotationComposer,
      $$BookSourcesTableCreateCompanionBuilder,
      $$BookSourcesTableUpdateCompanionBuilder,
      (
        BookSource,
        BaseReferences<_$AppDatabase, $BookSourcesTable, BookSource>,
      ),
      BookSource,
      PrefetchHooks Function()
    >;
typedef $$ChaptersTableCreateCompanionBuilder =
    ChaptersCompanion Function({
      required String url,
      required String title,
      Value<bool> isVolume,
      required String baseUrl,
      required String bookUrl,
      required int index,
      Value<bool> isVip,
      Value<bool> isPay,
      Value<String?> resourceUrl,
      Value<String?> tag,
      Value<String?> wordCount,
      Value<int?> start,
      Value<int?> end,
      Value<String?> startFragmentId,
      Value<String?> endFragmentId,
      Value<int> level,
      Value<String?> parentId,
      Value<String?> variable,
      Value<String?> imageUrls,
      Value<bool> isFallback,
      Value<int> rowid,
    });
typedef $$ChaptersTableUpdateCompanionBuilder =
    ChaptersCompanion Function({
      Value<String> url,
      Value<String> title,
      Value<bool> isVolume,
      Value<String> baseUrl,
      Value<String> bookUrl,
      Value<int> index,
      Value<bool> isVip,
      Value<bool> isPay,
      Value<String?> resourceUrl,
      Value<String?> tag,
      Value<String?> wordCount,
      Value<int?> start,
      Value<int?> end,
      Value<String?> startFragmentId,
      Value<String?> endFragmentId,
      Value<int> level,
      Value<String?> parentId,
      Value<String?> variable,
      Value<String?> imageUrls,
      Value<bool> isFallback,
      Value<int> rowid,
    });

class $$ChaptersTableFilterComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVolume => $composableBuilder(
    column: $table.isVolume,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isVip => $composableBuilder(
    column: $table.isVip,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPay => $composableBuilder(
    column: $table.isPay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageUrls => $composableBuilder(
    column: $table.imageUrls,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isFallback => $composableBuilder(
    column: $table.isFallback,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ChaptersTableOrderingComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVolume => $composableBuilder(
    column: $table.isVolume,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get index => $composableBuilder(
    column: $table.index,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isVip => $composableBuilder(
    column: $table.isVip,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPay => $composableBuilder(
    column: $table.isPay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tag => $composableBuilder(
    column: $table.tag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get start => $composableBuilder(
    column: $table.start,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get end => $composableBuilder(
    column: $table.end,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageUrls => $composableBuilder(
    column: $table.imageUrls,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isFallback => $composableBuilder(
    column: $table.isFallback,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ChaptersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChaptersTable> {
  $$ChaptersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get isVolume =>
      $composableBuilder(column: $table.isVolume, builder: (column) => column);

  GeneratedColumn<String> get baseUrl =>
      $composableBuilder(column: $table.baseUrl, builder: (column) => column);

  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<bool> get isVip =>
      $composableBuilder(column: $table.isVip, builder: (column) => column);

  GeneratedColumn<bool> get isPay =>
      $composableBuilder(column: $table.isPay, builder: (column) => column);

  GeneratedColumn<String> get resourceUrl => $composableBuilder(
    column: $table.resourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get tag =>
      $composableBuilder(column: $table.tag, builder: (column) => column);

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<int> get start =>
      $composableBuilder(column: $table.start, builder: (column) => column);

  GeneratedColumn<int> get end =>
      $composableBuilder(column: $table.end, builder: (column) => column);

  GeneratedColumn<String> get startFragmentId => $composableBuilder(
    column: $table.startFragmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get endFragmentId => $composableBuilder(
    column: $table.endFragmentId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get imageUrls =>
      $composableBuilder(column: $table.imageUrls, builder: (column) => column);

  GeneratedColumn<bool> get isFallback => $composableBuilder(
    column: $table.isFallback,
    builder: (column) => column,
  );
}

class $$ChaptersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ChaptersTable,
          BookChapterData,
          $$ChaptersTableFilterComposer,
          $$ChaptersTableOrderingComposer,
          $$ChaptersTableAnnotationComposer,
          $$ChaptersTableCreateCompanionBuilder,
          $$ChaptersTableUpdateCompanionBuilder,
          (
            BookChapterData,
            BaseReferences<_$AppDatabase, $ChaptersTable, BookChapterData>,
          ),
          BookChapterData,
          PrefetchHooks Function()
        > {
  $$ChaptersTableTableManager(_$AppDatabase db, $ChaptersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChaptersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChaptersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChaptersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> url = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<bool> isVolume = const Value.absent(),
                Value<String> baseUrl = const Value.absent(),
                Value<String> bookUrl = const Value.absent(),
                Value<int> index = const Value.absent(),
                Value<bool> isVip = const Value.absent(),
                Value<bool> isPay = const Value.absent(),
                Value<String?> resourceUrl = const Value.absent(),
                Value<String?> tag = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int?> start = const Value.absent(),
                Value<int?> end = const Value.absent(),
                Value<String?> startFragmentId = const Value.absent(),
                Value<String?> endFragmentId = const Value.absent(),
                Value<int> level = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> imageUrls = const Value.absent(),
                Value<bool> isFallback = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChaptersCompanion(
                url: url,
                title: title,
                isVolume: isVolume,
                baseUrl: baseUrl,
                bookUrl: bookUrl,
                index: index,
                isVip: isVip,
                isPay: isPay,
                resourceUrl: resourceUrl,
                tag: tag,
                wordCount: wordCount,
                start: start,
                end: end,
                startFragmentId: startFragmentId,
                endFragmentId: endFragmentId,
                level: level,
                parentId: parentId,
                variable: variable,
                imageUrls: imageUrls,
                isFallback: isFallback,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String url,
                required String title,
                Value<bool> isVolume = const Value.absent(),
                required String baseUrl,
                required String bookUrl,
                required int index,
                Value<bool> isVip = const Value.absent(),
                Value<bool> isPay = const Value.absent(),
                Value<String?> resourceUrl = const Value.absent(),
                Value<String?> tag = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int?> start = const Value.absent(),
                Value<int?> end = const Value.absent(),
                Value<String?> startFragmentId = const Value.absent(),
                Value<String?> endFragmentId = const Value.absent(),
                Value<int> level = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> imageUrls = const Value.absent(),
                Value<bool> isFallback = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ChaptersCompanion.insert(
                url: url,
                title: title,
                isVolume: isVolume,
                baseUrl: baseUrl,
                bookUrl: bookUrl,
                index: index,
                isVip: isVip,
                isPay: isPay,
                resourceUrl: resourceUrl,
                tag: tag,
                wordCount: wordCount,
                start: start,
                end: end,
                startFragmentId: startFragmentId,
                endFragmentId: endFragmentId,
                level: level,
                parentId: parentId,
                variable: variable,
                imageUrls: imageUrls,
                isFallback: isFallback,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ChaptersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ChaptersTable,
      BookChapterData,
      $$ChaptersTableFilterComposer,
      $$ChaptersTableOrderingComposer,
      $$ChaptersTableAnnotationComposer,
      $$ChaptersTableCreateCompanionBuilder,
      $$ChaptersTableUpdateCompanionBuilder,
      (
        BookChapterData,
        BaseReferences<_$AppDatabase, $ChaptersTable, BookChapterData>,
      ),
      BookChapterData,
      PrefetchHooks Function()
    >;
typedef $$SearchBooksTableCreateCompanionBuilder =
    SearchBooksCompanion Function({
      required String bookUrl,
      required String origin,
      required String originName,
      Value<String> name,
      Value<String> author,
      Value<String?> kind,
      Value<String?> coverUrl,
      Value<String?> intro,
      Value<int> type,
      Value<String?> latestChapterTitle,
      Value<int> tocUrl,
      Value<int> time,
      Value<String?> wordCount,
      Value<int> originOrder,
      Value<String?> variable,
      Value<int> rowid,
    });
typedef $$SearchBooksTableUpdateCompanionBuilder =
    SearchBooksCompanion Function({
      Value<String> bookUrl,
      Value<String> origin,
      Value<String> originName,
      Value<String> name,
      Value<String> author,
      Value<String?> kind,
      Value<String?> coverUrl,
      Value<String?> intro,
      Value<int> type,
      Value<String?> latestChapterTitle,
      Value<int> tocUrl,
      Value<int> time,
      Value<String?> wordCount,
      Value<int> originOrder,
      Value<String?> variable,
      Value<int> rowid,
    });

class $$SearchBooksTableFilterComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SearchBooksTableOrderingComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverUrl => $composableBuilder(
    column: $table.coverUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get intro => $composableBuilder(
    column: $table.intro,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tocUrl => $composableBuilder(
    column: $table.tocUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get wordCount => $composableBuilder(
    column: $table.wordCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SearchBooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $SearchBooksTable> {
  $$SearchBooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get originName => $composableBuilder(
    column: $table.originName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get coverUrl =>
      $composableBuilder(column: $table.coverUrl, builder: (column) => column);

  GeneratedColumn<String> get intro =>
      $composableBuilder(column: $table.intro, builder: (column) => column);

  GeneratedColumn<int> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get latestChapterTitle => $composableBuilder(
    column: $table.latestChapterTitle,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tocUrl =>
      $composableBuilder(column: $table.tocUrl, builder: (column) => column);

  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get wordCount =>
      $composableBuilder(column: $table.wordCount, builder: (column) => column);

  GeneratedColumn<int> get originOrder => $composableBuilder(
    column: $table.originOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$SearchBooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SearchBooksTable,
          SearchBookData,
          $$SearchBooksTableFilterComposer,
          $$SearchBooksTableOrderingComposer,
          $$SearchBooksTableAnnotationComposer,
          $$SearchBooksTableCreateCompanionBuilder,
          $$SearchBooksTableUpdateCompanionBuilder,
          (
            SearchBookData,
            BaseReferences<_$AppDatabase, $SearchBooksTable, SearchBookData>,
          ),
          SearchBookData,
          PrefetchHooks Function()
        > {
  $$SearchBooksTableTableManager(_$AppDatabase db, $SearchBooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SearchBooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SearchBooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SearchBooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String> originName = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> tocUrl = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchBooksCompanion(
                bookUrl: bookUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                coverUrl: coverUrl,
                intro: intro,
                type: type,
                latestChapterTitle: latestChapterTitle,
                tocUrl: tocUrl,
                time: time,
                wordCount: wordCount,
                originOrder: originOrder,
                variable: variable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookUrl,
                required String origin,
                required String originName,
                Value<String> name = const Value.absent(),
                Value<String> author = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<String?> coverUrl = const Value.absent(),
                Value<String?> intro = const Value.absent(),
                Value<int> type = const Value.absent(),
                Value<String?> latestChapterTitle = const Value.absent(),
                Value<int> tocUrl = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<String?> wordCount = const Value.absent(),
                Value<int> originOrder = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SearchBooksCompanion.insert(
                bookUrl: bookUrl,
                origin: origin,
                originName: originName,
                name: name,
                author: author,
                kind: kind,
                coverUrl: coverUrl,
                intro: intro,
                type: type,
                latestChapterTitle: latestChapterTitle,
                tocUrl: tocUrl,
                time: time,
                wordCount: wordCount,
                originOrder: originOrder,
                variable: variable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SearchBooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SearchBooksTable,
      SearchBookData,
      $$SearchBooksTableFilterComposer,
      $$SearchBooksTableOrderingComposer,
      $$SearchBooksTableAnnotationComposer,
      $$SearchBooksTableCreateCompanionBuilder,
      $$SearchBooksTableUpdateCompanionBuilder,
      (
        SearchBookData,
        BaseReferences<_$AppDatabase, $SearchBooksTable, SearchBookData>,
      ),
      SearchBookData,
      PrefetchHooks Function()
    >;
typedef $$SearchKeywordsTableCreateCompanionBuilder =
    SearchKeywordsCompanion Function({
      Value<int> id,
      Value<String> word,
      Value<int> usage,
      Value<int> lastUseTime,
      Value<bool> isRegex,
    });
typedef $$SearchKeywordsTableUpdateCompanionBuilder =
    SearchKeywordsCompanion Function({
      Value<int> id,
      Value<String> word,
      Value<int> usage,
      Value<int> lastUseTime,
      Value<bool> isRegex,
    });

class $$SearchKeywordsTableFilterComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SearchKeywordsTableOrderingComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get word => $composableBuilder(
    column: $table.word,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get usage => $composableBuilder(
    column: $table.usage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SearchKeywordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SearchKeywordsTable> {
  $$SearchKeywordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get word =>
      $composableBuilder(column: $table.word, builder: (column) => column);

  GeneratedColumn<int> get usage =>
      $composableBuilder(column: $table.usage, builder: (column) => column);

  GeneratedColumn<int> get lastUseTime => $composableBuilder(
    column: $table.lastUseTime,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRegex =>
      $composableBuilder(column: $table.isRegex, builder: (column) => column);
}

class $$SearchKeywordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SearchKeywordsTable,
          SearchKeyword,
          $$SearchKeywordsTableFilterComposer,
          $$SearchKeywordsTableOrderingComposer,
          $$SearchKeywordsTableAnnotationComposer,
          $$SearchKeywordsTableCreateCompanionBuilder,
          $$SearchKeywordsTableUpdateCompanionBuilder,
          (
            SearchKeyword,
            BaseReferences<_$AppDatabase, $SearchKeywordsTable, SearchKeyword>,
          ),
          SearchKeyword,
          PrefetchHooks Function()
        > {
  $$SearchKeywordsTableTableManager(
    _$AppDatabase db,
    $SearchKeywordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SearchKeywordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SearchKeywordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SearchKeywordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> word = const Value.absent(),
                Value<int> usage = const Value.absent(),
                Value<int> lastUseTime = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
              }) => SearchKeywordsCompanion(
                id: id,
                word: word,
                usage: usage,
                lastUseTime: lastUseTime,
                isRegex: isRegex,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> word = const Value.absent(),
                Value<int> usage = const Value.absent(),
                Value<int> lastUseTime = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
              }) => SearchKeywordsCompanion.insert(
                id: id,
                word: word,
                usage: usage,
                lastUseTime: lastUseTime,
                isRegex: isRegex,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SearchKeywordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SearchKeywordsTable,
      SearchKeyword,
      $$SearchKeywordsTableFilterComposer,
      $$SearchKeywordsTableOrderingComposer,
      $$SearchKeywordsTableAnnotationComposer,
      $$SearchKeywordsTableCreateCompanionBuilder,
      $$SearchKeywordsTableUpdateCompanionBuilder,
      (
        SearchKeyword,
        BaseReferences<_$AppDatabase, $SearchKeywordsTable, SearchKeyword>,
      ),
      SearchKeyword,
      PrefetchHooks Function()
    >;
typedef $$ReplaceRulesTableCreateCompanionBuilder =
    ReplaceRulesCompanion Function({
      Value<int> id,
      Value<bool> isEnabled,
      Value<String> name,
      Value<String?> group,
      Value<String> pattern,
      Value<String> replacement,
      Value<bool> isRegex,
      Value<bool> ignoreCase,
      Value<String> bookSourceUrl,
      Value<String?> scope,
      Value<bool> scopeTitle,
      Value<bool> scopeContent,
      Value<String?> excludeScope,
      Value<int> timeoutMillisecond,
      Value<int> order,
      Value<int?> scopeType,
    });
typedef $$ReplaceRulesTableUpdateCompanionBuilder =
    ReplaceRulesCompanion Function({
      Value<int> id,
      Value<bool> isEnabled,
      Value<String> name,
      Value<String?> group,
      Value<String> pattern,
      Value<String> replacement,
      Value<bool> isRegex,
      Value<bool> ignoreCase,
      Value<String> bookSourceUrl,
      Value<String?> scope,
      Value<bool> scopeTitle,
      Value<bool> scopeContent,
      Value<String?> excludeScope,
      Value<int> timeoutMillisecond,
      Value<int> order,
      Value<int?> scopeType,
    });

class $$ReplaceRulesTableFilterComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ignoreCase => $composableBuilder(
    column: $table.ignoreCase,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scopeType => $composableBuilder(
    column: $table.scopeType,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReplaceRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get group => $composableBuilder(
    column: $table.group,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pattern => $composableBuilder(
    column: $table.pattern,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRegex => $composableBuilder(
    column: $table.isRegex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ignoreCase => $composableBuilder(
    column: $table.ignoreCase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scopeType => $composableBuilder(
    column: $table.scopeType,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReplaceRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReplaceRulesTable> {
  $$ReplaceRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<String> get pattern =>
      $composableBuilder(column: $table.pattern, builder: (column) => column);

  GeneratedColumn<String> get replacement => $composableBuilder(
    column: $table.replacement,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRegex =>
      $composableBuilder(column: $table.isRegex, builder: (column) => column);

  GeneratedColumn<bool> get ignoreCase => $composableBuilder(
    column: $table.ignoreCase,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookSourceUrl => $composableBuilder(
    column: $table.bookSourceUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<bool> get scopeTitle => $composableBuilder(
    column: $table.scopeTitle,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get scopeContent => $composableBuilder(
    column: $table.scopeContent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get excludeScope => $composableBuilder(
    column: $table.excludeScope,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timeoutMillisecond => $composableBuilder(
    column: $table.timeoutMillisecond,
    builder: (column) => column,
  );

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);

  GeneratedColumn<int> get scopeType =>
      $composableBuilder(column: $table.scopeType, builder: (column) => column);
}

class $$ReplaceRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReplaceRulesTable,
          ReplaceRule,
          $$ReplaceRulesTableFilterComposer,
          $$ReplaceRulesTableOrderingComposer,
          $$ReplaceRulesTableAnnotationComposer,
          $$ReplaceRulesTableCreateCompanionBuilder,
          $$ReplaceRulesTableUpdateCompanionBuilder,
          (
            ReplaceRule,
            BaseReferences<_$AppDatabase, $ReplaceRulesTable, ReplaceRule>,
          ),
          ReplaceRule,
          PrefetchHooks Function()
        > {
  $$ReplaceRulesTableTableManager(_$AppDatabase db, $ReplaceRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReplaceRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReplaceRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReplaceRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
                Value<bool> ignoreCase = const Value.absent(),
                Value<String> bookSourceUrl = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<bool> scopeTitle = const Value.absent(),
                Value<bool> scopeContent = const Value.absent(),
                Value<String?> excludeScope = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int?> scopeType = const Value.absent(),
              }) => ReplaceRulesCompanion(
                id: id,
                isEnabled: isEnabled,
                name: name,
                group: group,
                pattern: pattern,
                replacement: replacement,
                isRegex: isRegex,
                ignoreCase: ignoreCase,
                bookSourceUrl: bookSourceUrl,
                scope: scope,
                scopeTitle: scopeTitle,
                scopeContent: scopeContent,
                excludeScope: excludeScope,
                timeoutMillisecond: timeoutMillisecond,
                order: order,
                scopeType: scopeType,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> group = const Value.absent(),
                Value<String> pattern = const Value.absent(),
                Value<String> replacement = const Value.absent(),
                Value<bool> isRegex = const Value.absent(),
                Value<bool> ignoreCase = const Value.absent(),
                Value<String> bookSourceUrl = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<bool> scopeTitle = const Value.absent(),
                Value<bool> scopeContent = const Value.absent(),
                Value<String?> excludeScope = const Value.absent(),
                Value<int> timeoutMillisecond = const Value.absent(),
                Value<int> order = const Value.absent(),
                Value<int?> scopeType = const Value.absent(),
              }) => ReplaceRulesCompanion.insert(
                id: id,
                isEnabled: isEnabled,
                name: name,
                group: group,
                pattern: pattern,
                replacement: replacement,
                isRegex: isRegex,
                ignoreCase: ignoreCase,
                bookSourceUrl: bookSourceUrl,
                scope: scope,
                scopeTitle: scopeTitle,
                scopeContent: scopeContent,
                excludeScope: excludeScope,
                timeoutMillisecond: timeoutMillisecond,
                order: order,
                scopeType: scopeType,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReplaceRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReplaceRulesTable,
      ReplaceRule,
      $$ReplaceRulesTableFilterComposer,
      $$ReplaceRulesTableOrderingComposer,
      $$ReplaceRulesTableAnnotationComposer,
      $$ReplaceRulesTableCreateCompanionBuilder,
      $$ReplaceRulesTableUpdateCompanionBuilder,
      (
        ReplaceRule,
        BaseReferences<_$AppDatabase, $ReplaceRulesTable, ReplaceRule>,
      ),
      ReplaceRule,
      PrefetchHooks Function()
    >;
typedef $$BookmarksTableCreateCompanionBuilder =
    BookmarksCompanion Function({
      Value<int> id,
      required String bookUrl,
      Value<String> bookName,
      Value<String> chapterName,
      Value<String> chapterUrl,
      Value<String> bookAuthor,
      Value<int> pageIndex,
      Value<String?> pagePos,
      Value<String?> content,
      Value<int> time,
      Value<String?> variable,
    });
typedef $$BookmarksTableUpdateCompanionBuilder =
    BookmarksCompanion Function({
      Value<int> id,
      Value<String> bookUrl,
      Value<String> bookName,
      Value<String> chapterName,
      Value<String> chapterUrl,
      Value<String> bookAuthor,
      Value<int> pageIndex,
      Value<String?> pagePos,
      Value<String?> content,
      Value<int> time,
      Value<String?> variable,
    });

class $$BookmarksTableFilterComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pagePos => $composableBuilder(
    column: $table.pagePos,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookmarksTableOrderingComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookName => $composableBuilder(
    column: $table.bookName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageIndex => $composableBuilder(
    column: $table.pageIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pagePos => $composableBuilder(
    column: $table.pagePos,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookmarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookmarksTable> {
  $$BookmarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get bookName =>
      $composableBuilder(column: $table.bookName, builder: (column) => column);

  GeneratedColumn<String> get chapterName => $composableBuilder(
    column: $table.chapterName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get chapterUrl => $composableBuilder(
    column: $table.chapterUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get bookAuthor => $composableBuilder(
    column: $table.bookAuthor,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageIndex =>
      $composableBuilder(column: $table.pageIndex, builder: (column) => column);

  GeneratedColumn<String> get pagePos =>
      $composableBuilder(column: $table.pagePos, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$BookmarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookmarksTable,
          Bookmark,
          $$BookmarksTableFilterComposer,
          $$BookmarksTableOrderingComposer,
          $$BookmarksTableAnnotationComposer,
          $$BookmarksTableCreateCompanionBuilder,
          $$BookmarksTableUpdateCompanionBuilder,
          (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
          Bookmark,
          PrefetchHooks Function()
        > {
  $$BookmarksTableTableManager(_$AppDatabase db, $BookmarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookmarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookmarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookmarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> bookUrl = const Value.absent(),
                Value<String> bookName = const Value.absent(),
                Value<String> chapterName = const Value.absent(),
                Value<String> chapterUrl = const Value.absent(),
                Value<String> bookAuthor = const Value.absent(),
                Value<int> pageIndex = const Value.absent(),
                Value<String?> pagePos = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<String?> variable = const Value.absent(),
              }) => BookmarksCompanion(
                id: id,
                bookUrl: bookUrl,
                bookName: bookName,
                chapterName: chapterName,
                chapterUrl: chapterUrl,
                bookAuthor: bookAuthor,
                pageIndex: pageIndex,
                pagePos: pagePos,
                content: content,
                time: time,
                variable: variable,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String bookUrl,
                Value<String> bookName = const Value.absent(),
                Value<String> chapterName = const Value.absent(),
                Value<String> chapterUrl = const Value.absent(),
                Value<String> bookAuthor = const Value.absent(),
                Value<int> pageIndex = const Value.absent(),
                Value<String?> pagePos = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<int> time = const Value.absent(),
                Value<String?> variable = const Value.absent(),
              }) => BookmarksCompanion.insert(
                id: id,
                bookUrl: bookUrl,
                bookName: bookName,
                chapterName: chapterName,
                chapterUrl: chapterUrl,
                bookAuthor: bookAuthor,
                pageIndex: pageIndex,
                pagePos: pagePos,
                content: content,
                time: time,
                variable: variable,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookmarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookmarksTable,
      Bookmark,
      $$BookmarksTableFilterComposer,
      $$BookmarksTableOrderingComposer,
      $$BookmarksTableAnnotationComposer,
      $$BookmarksTableCreateCompanionBuilder,
      $$BookmarksTableUpdateCompanionBuilder,
      (Bookmark, BaseReferences<_$AppDatabase, $BookmarksTable, Bookmark>),
      Bookmark,
      PrefetchHooks Function()
    >;
typedef $$CookiesTableCreateCompanionBuilder =
    CookiesCompanion Function({
      required String host,
      Value<String> cookie,
      Value<int> rowid,
    });
typedef $$CookiesTableUpdateCompanionBuilder =
    CookiesCompanion Function({
      Value<String> host,
      Value<String> cookie,
      Value<int> rowid,
    });

class $$CookiesTableFilterComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cookie => $composableBuilder(
    column: $table.cookie,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CookiesTableOrderingComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cookie => $composableBuilder(
    column: $table.cookie,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CookiesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CookiesTable> {
  $$CookiesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get host =>
      $composableBuilder(column: $table.host, builder: (column) => column);

  GeneratedColumn<String> get cookie =>
      $composableBuilder(column: $table.cookie, builder: (column) => column);
}

class $$CookiesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CookiesTable,
          Cooky,
          $$CookiesTableFilterComposer,
          $$CookiesTableOrderingComposer,
          $$CookiesTableAnnotationComposer,
          $$CookiesTableCreateCompanionBuilder,
          $$CookiesTableUpdateCompanionBuilder,
          (Cooky, BaseReferences<_$AppDatabase, $CookiesTable, Cooky>),
          Cooky,
          PrefetchHooks Function()
        > {
  $$CookiesTableTableManager(_$AppDatabase db, $CookiesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CookiesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CookiesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CookiesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> host = const Value.absent(),
                Value<String> cookie = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CookiesCompanion(host: host, cookie: cookie, rowid: rowid),
          createCompanionCallback:
              ({
                required String host,
                Value<String> cookie = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CookiesCompanion.insert(
                host: host,
                cookie: cookie,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CookiesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CookiesTable,
      Cooky,
      $$CookiesTableFilterComposer,
      $$CookiesTableOrderingComposer,
      $$CookiesTableAnnotationComposer,
      $$CookiesTableCreateCompanionBuilder,
      $$CookiesTableUpdateCompanionBuilder,
      (Cooky, BaseReferences<_$AppDatabase, $CookiesTable, Cooky>),
      Cooky,
      PrefetchHooks Function()
    >;
typedef $$RssSourcesTableCreateCompanionBuilder =
    RssSourcesCompanion Function({
      required String sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<bool> enabledCookieJar,
      Value<String?> sourceGroup,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<String?> singleUrl,
      Value<int> lastUpdateTime,
      Value<int> sort,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> variable,
      Value<String?> jsLib,
      Value<int> rowid,
    });
typedef $$RssSourcesTableUpdateCompanionBuilder =
    RssSourcesCompanion Function({
      Value<String> sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<bool> enabledCookieJar,
      Value<String?> sourceGroup,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<String?> singleUrl,
      Value<int> lastUpdateTime,
      Value<int> sort,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> variable,
      Value<String?> jsLib,
      Value<int> rowid,
    });

class $$RssSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssSourcesTable> {
  $$RssSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get singleUrl =>
      $composableBuilder(column: $table.singleUrl, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);
}

class $$RssSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssSourcesTable,
          RssSource,
          $$RssSourcesTableFilterComposer,
          $$RssSourcesTableOrderingComposer,
          $$RssSourcesTableAnnotationComposer,
          $$RssSourcesTableCreateCompanionBuilder,
          $$RssSourcesTableUpdateCompanionBuilder,
          (
            RssSource,
            BaseReferences<_$AppDatabase, $RssSourcesTable, RssSource>,
          ),
          RssSource,
          PrefetchHooks Function()
        > {
  $$RssSourcesTableTableManager(_$AppDatabase db, $RssSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceUrl = const Value.absent(),
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> singleUrl = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> sort = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssSourcesCompanion(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                enabledCookieJar: enabledCookieJar,
                sourceGroup: sourceGroup,
                customOrder: customOrder,
                enabled: enabled,
                singleUrl: singleUrl,
                lastUpdateTime: lastUpdateTime,
                sort: sort,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                variable: variable,
                jsLib: jsLib,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceUrl,
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> singleUrl = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> sort = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssSourcesCompanion.insert(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                enabledCookieJar: enabledCookieJar,
                sourceGroup: sourceGroup,
                customOrder: customOrder,
                enabled: enabled,
                singleUrl: singleUrl,
                lastUpdateTime: lastUpdateTime,
                sort: sort,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                variable: variable,
                jsLib: jsLib,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssSourcesTable,
      RssSource,
      $$RssSourcesTableFilterComposer,
      $$RssSourcesTableOrderingComposer,
      $$RssSourcesTableAnnotationComposer,
      $$RssSourcesTableCreateCompanionBuilder,
      $$RssSourcesTableUpdateCompanionBuilder,
      (RssSource, BaseReferences<_$AppDatabase, $RssSourcesTable, RssSource>),
      RssSource,
      PrefetchHooks Function()
    >;
typedef $$RssArticlesTableCreateCompanionBuilder =
    RssArticlesCompanion Function({
      required String origin,
      Value<String?> sort,
      required String title,
      required String link,
      Value<String?> description,
      Value<String?> image,
      Value<String?> content,
      Value<String?> variable,
      Value<int> pubDate,
      Value<int> rowid,
    });
typedef $$RssArticlesTableUpdateCompanionBuilder =
    RssArticlesCompanion Function({
      Value<String> origin,
      Value<String?> sort,
      Value<String> title,
      Value<String> link,
      Value<String?> description,
      Value<String?> image,
      Value<String?> content,
      Value<String?> variable,
      Value<int> pubDate,
      Value<int> rowid,
    });

class $$RssArticlesTableFilterComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssArticlesTableOrderingComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssArticlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssArticlesTable> {
  $$RssArticlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get pubDate =>
      $composableBuilder(column: $table.pubDate, builder: (column) => column);
}

class $$RssArticlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssArticlesTable,
          RssArticle,
          $$RssArticlesTableFilterComposer,
          $$RssArticlesTableOrderingComposer,
          $$RssArticlesTableAnnotationComposer,
          $$RssArticlesTableCreateCompanionBuilder,
          $$RssArticlesTableUpdateCompanionBuilder,
          (
            RssArticle,
            BaseReferences<_$AppDatabase, $RssArticlesTable, RssArticle>,
          ),
          RssArticle,
          PrefetchHooks Function()
        > {
  $$RssArticlesTableTableManager(_$AppDatabase db, $RssArticlesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssArticlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssArticlesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssArticlesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> origin = const Value.absent(),
                Value<String?> sort = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> pubDate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssArticlesCompanion(
                origin: origin,
                sort: sort,
                title: title,
                link: link,
                description: description,
                image: image,
                content: content,
                variable: variable,
                pubDate: pubDate,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String origin,
                Value<String?> sort = const Value.absent(),
                required String title,
                required String link,
                Value<String?> description = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> pubDate = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssArticlesCompanion.insert(
                origin: origin,
                sort: sort,
                title: title,
                link: link,
                description: description,
                image: image,
                content: content,
                variable: variable,
                pubDate: pubDate,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssArticlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssArticlesTable,
      RssArticle,
      $$RssArticlesTableFilterComposer,
      $$RssArticlesTableOrderingComposer,
      $$RssArticlesTableAnnotationComposer,
      $$RssArticlesTableCreateCompanionBuilder,
      $$RssArticlesTableUpdateCompanionBuilder,
      (
        RssArticle,
        BaseReferences<_$AppDatabase, $RssArticlesTable, RssArticle>,
      ),
      RssArticle,
      PrefetchHooks Function()
    >;
typedef $$RssStarsTableCreateCompanionBuilder =
    RssStarsCompanion Function({
      Value<int> id,
      required String origin,
      Value<String?> sort,
      required String title,
      required String link,
      Value<String?> description,
      Value<String?> image,
      Value<String?> content,
      Value<String?> variable,
      Value<int> pubDate,
      Value<int> starDate,
    });
typedef $$RssStarsTableUpdateCompanionBuilder =
    RssStarsCompanion Function({
      Value<int> id,
      Value<String> origin,
      Value<String?> sort,
      Value<String> title,
      Value<String> link,
      Value<String?> description,
      Value<String?> image,
      Value<String?> content,
      Value<String?> variable,
      Value<int> pubDate,
      Value<int> starDate,
    });

class $$RssStarsTableFilterComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get starDate => $composableBuilder(
    column: $table.starDate,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssStarsTableOrderingComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sort => $composableBuilder(
    column: $table.sort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get image => $composableBuilder(
    column: $table.image,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pubDate => $composableBuilder(
    column: $table.pubDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get starDate => $composableBuilder(
    column: $table.starDate,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssStarsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssStarsTable> {
  $$RssStarsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get sort =>
      $composableBuilder(column: $table.sort, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get image =>
      $composableBuilder(column: $table.image, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<int> get pubDate =>
      $composableBuilder(column: $table.pubDate, builder: (column) => column);

  GeneratedColumn<int> get starDate =>
      $composableBuilder(column: $table.starDate, builder: (column) => column);
}

class $$RssStarsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssStarsTable,
          RssStar,
          $$RssStarsTableFilterComposer,
          $$RssStarsTableOrderingComposer,
          $$RssStarsTableAnnotationComposer,
          $$RssStarsTableCreateCompanionBuilder,
          $$RssStarsTableUpdateCompanionBuilder,
          (RssStar, BaseReferences<_$AppDatabase, $RssStarsTable, RssStar>),
          RssStar,
          PrefetchHooks Function()
        > {
  $$RssStarsTableTableManager(_$AppDatabase db, $RssStarsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssStarsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssStarsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssStarsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> origin = const Value.absent(),
                Value<String?> sort = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> pubDate = const Value.absent(),
                Value<int> starDate = const Value.absent(),
              }) => RssStarsCompanion(
                id: id,
                origin: origin,
                sort: sort,
                title: title,
                link: link,
                description: description,
                image: image,
                content: content,
                variable: variable,
                pubDate: pubDate,
                starDate: starDate,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String origin,
                Value<String?> sort = const Value.absent(),
                required String title,
                required String link,
                Value<String?> description = const Value.absent(),
                Value<String?> image = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> pubDate = const Value.absent(),
                Value<int> starDate = const Value.absent(),
              }) => RssStarsCompanion.insert(
                id: id,
                origin: origin,
                sort: sort,
                title: title,
                link: link,
                description: description,
                image: image,
                content: content,
                variable: variable,
                pubDate: pubDate,
                starDate: starDate,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssStarsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssStarsTable,
      RssStar,
      $$RssStarsTableFilterComposer,
      $$RssStarsTableOrderingComposer,
      $$RssStarsTableAnnotationComposer,
      $$RssStarsTableCreateCompanionBuilder,
      $$RssStarsTableUpdateCompanionBuilder,
      (RssStar, BaseReferences<_$AppDatabase, $RssStarsTable, RssStar>),
      RssStar,
      PrefetchHooks Function()
    >;
typedef $$RssReadRecordsTableCreateCompanionBuilder =
    RssReadRecordsCompanion Function({
      required String origin,
      required String link,
      Value<int> rowid,
    });
typedef $$RssReadRecordsTableUpdateCompanionBuilder =
    RssReadRecordsCompanion Function({
      Value<String> origin,
      Value<String> link,
      Value<int> rowid,
    });

class $$RssReadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RssReadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get origin => $composableBuilder(
    column: $table.origin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get link => $composableBuilder(
    column: $table.link,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RssReadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RssReadRecordsTable> {
  $$RssReadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get origin =>
      $composableBuilder(column: $table.origin, builder: (column) => column);

  GeneratedColumn<String> get link =>
      $composableBuilder(column: $table.link, builder: (column) => column);
}

class $$RssReadRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RssReadRecordsTable,
          RssReadRecord,
          $$RssReadRecordsTableFilterComposer,
          $$RssReadRecordsTableOrderingComposer,
          $$RssReadRecordsTableAnnotationComposer,
          $$RssReadRecordsTableCreateCompanionBuilder,
          $$RssReadRecordsTableUpdateCompanionBuilder,
          (
            RssReadRecord,
            BaseReferences<_$AppDatabase, $RssReadRecordsTable, RssReadRecord>,
          ),
          RssReadRecord,
          PrefetchHooks Function()
        > {
  $$RssReadRecordsTableTableManager(
    _$AppDatabase db,
    $RssReadRecordsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RssReadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RssReadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RssReadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> origin = const Value.absent(),
                Value<String> link = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RssReadRecordsCompanion(
                origin: origin,
                link: link,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String origin,
                required String link,
                Value<int> rowid = const Value.absent(),
              }) => RssReadRecordsCompanion.insert(
                origin: origin,
                link: link,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RssReadRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RssReadRecordsTable,
      RssReadRecord,
      $$RssReadRecordsTableFilterComposer,
      $$RssReadRecordsTableOrderingComposer,
      $$RssReadRecordsTableAnnotationComposer,
      $$RssReadRecordsTableCreateCompanionBuilder,
      $$RssReadRecordsTableUpdateCompanionBuilder,
      (
        RssReadRecord,
        BaseReferences<_$AppDatabase, $RssReadRecordsTable, RssReadRecord>,
      ),
      RssReadRecord,
      PrefetchHooks Function()
    >;
typedef $$TxtTocRulesTableCreateCompanionBuilder =
    TxtTocRulesCompanion Function({
      required String name,
      Value<String?> rule,
      Value<bool> isEnabled,
      Value<String?> scope,
      Value<int?> sourceId,
      Value<String?> example,
      Value<int> serialNumber,
      Value<int> rowid,
    });
typedef $$TxtTocRulesTableUpdateCompanionBuilder =
    TxtTocRulesCompanion Function({
      Value<String> name,
      Value<String?> rule,
      Value<bool> isEnabled,
      Value<String?> scope,
      Value<int?> sourceId,
      Value<String?> example,
      Value<int> serialNumber,
      Value<int> rowid,
    });

class $$TxtTocRulesTableFilterComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get example => $composableBuilder(
    column: $table.example,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TxtTocRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEnabled => $composableBuilder(
    column: $table.isEnabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get scope => $composableBuilder(
    column: $table.scope,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get example => $composableBuilder(
    column: $table.example,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TxtTocRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TxtTocRulesTable> {
  $$TxtTocRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get rule =>
      $composableBuilder(column: $table.rule, builder: (column) => column);

  GeneratedColumn<bool> get isEnabled =>
      $composableBuilder(column: $table.isEnabled, builder: (column) => column);

  GeneratedColumn<String> get scope =>
      $composableBuilder(column: $table.scope, builder: (column) => column);

  GeneratedColumn<int> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get example =>
      $composableBuilder(column: $table.example, builder: (column) => column);

  GeneratedColumn<int> get serialNumber => $composableBuilder(
    column: $table.serialNumber,
    builder: (column) => column,
  );
}

class $$TxtTocRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TxtTocRulesTable,
          TxtTocRule,
          $$TxtTocRulesTableFilterComposer,
          $$TxtTocRulesTableOrderingComposer,
          $$TxtTocRulesTableAnnotationComposer,
          $$TxtTocRulesTableCreateCompanionBuilder,
          $$TxtTocRulesTableUpdateCompanionBuilder,
          (
            TxtTocRule,
            BaseReferences<_$AppDatabase, $TxtTocRulesTable, TxtTocRule>,
          ),
          TxtTocRule,
          PrefetchHooks Function()
        > {
  $$TxtTocRulesTableTableManager(_$AppDatabase db, $TxtTocRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TxtTocRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TxtTocRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TxtTocRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<String?> rule = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<int?> sourceId = const Value.absent(),
                Value<String?> example = const Value.absent(),
                Value<int> serialNumber = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TxtTocRulesCompanion(
                name: name,
                rule: rule,
                isEnabled: isEnabled,
                scope: scope,
                sourceId: sourceId,
                example: example,
                serialNumber: serialNumber,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                Value<String?> rule = const Value.absent(),
                Value<bool> isEnabled = const Value.absent(),
                Value<String?> scope = const Value.absent(),
                Value<int?> sourceId = const Value.absent(),
                Value<String?> example = const Value.absent(),
                Value<int> serialNumber = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TxtTocRulesCompanion.insert(
                name: name,
                rule: rule,
                isEnabled: isEnabled,
                scope: scope,
                sourceId: sourceId,
                example: example,
                serialNumber: serialNumber,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TxtTocRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TxtTocRulesTable,
      TxtTocRule,
      $$TxtTocRulesTableFilterComposer,
      $$TxtTocRulesTableOrderingComposer,
      $$TxtTocRulesTableAnnotationComposer,
      $$TxtTocRulesTableCreateCompanionBuilder,
      $$TxtTocRulesTableUpdateCompanionBuilder,
      (
        TxtTocRule,
        BaseReferences<_$AppDatabase, $TxtTocRulesTable, TxtTocRule>,
      ),
      TxtTocRule,
      PrefetchHooks Function()
    >;
typedef $$ReadRecordsTableCreateCompanionBuilder =
    ReadRecordsCompanion Function({
      required String bookUrl,
      Value<int> readTime,
      Value<int> readChapter,
      Value<int> readPage,
      Value<int> rowid,
    });
typedef $$ReadRecordsTableUpdateCompanionBuilder =
    ReadRecordsCompanion Function({
      Value<String> bookUrl,
      Value<int> readTime,
      Value<int> readChapter,
      Value<int> readPage,
      Value<int> rowid,
    });

class $$ReadRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readChapter => $composableBuilder(
    column: $table.readChapter,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get readPage => $composableBuilder(
    column: $table.readPage,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ReadRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readTime => $composableBuilder(
    column: $table.readTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readChapter => $composableBuilder(
    column: $table.readChapter,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get readPage => $composableBuilder(
    column: $table.readPage,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReadRecordsTable> {
  $$ReadRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<int> get readTime =>
      $composableBuilder(column: $table.readTime, builder: (column) => column);

  GeneratedColumn<int> get readChapter => $composableBuilder(
    column: $table.readChapter,
    builder: (column) => column,
  );

  GeneratedColumn<int> get readPage =>
      $composableBuilder(column: $table.readPage, builder: (column) => column);
}

class $$ReadRecordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReadRecordsTable,
          ReadRecord,
          $$ReadRecordsTableFilterComposer,
          $$ReadRecordsTableOrderingComposer,
          $$ReadRecordsTableAnnotationComposer,
          $$ReadRecordsTableCreateCompanionBuilder,
          $$ReadRecordsTableUpdateCompanionBuilder,
          (
            ReadRecord,
            BaseReferences<_$AppDatabase, $ReadRecordsTable, ReadRecord>,
          ),
          ReadRecord,
          PrefetchHooks Function()
        > {
  $$ReadRecordsTableTableManager(_$AppDatabase db, $ReadRecordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookUrl = const Value.absent(),
                Value<int> readTime = const Value.absent(),
                Value<int> readChapter = const Value.absent(),
                Value<int> readPage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadRecordsCompanion(
                bookUrl: bookUrl,
                readTime: readTime,
                readChapter: readChapter,
                readPage: readPage,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookUrl,
                Value<int> readTime = const Value.absent(),
                Value<int> readChapter = const Value.absent(),
                Value<int> readPage = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ReadRecordsCompanion.insert(
                bookUrl: bookUrl,
                readTime: readTime,
                readChapter: readChapter,
                readPage: readPage,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ReadRecordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReadRecordsTable,
      ReadRecord,
      $$ReadRecordsTableFilterComposer,
      $$ReadRecordsTableOrderingComposer,
      $$ReadRecordsTableAnnotationComposer,
      $$ReadRecordsTableCreateCompanionBuilder,
      $$ReadRecordsTableUpdateCompanionBuilder,
      (
        ReadRecord,
        BaseReferences<_$AppDatabase, $ReadRecordsTable, ReadRecord>,
      ),
      ReadRecord,
      PrefetchHooks Function()
    >;
typedef $$HttpTTSTableCreateCompanionBuilder =
    HttpTTSCompanion Function({
      required String name,
      Value<String> url,
      Value<String?> contentType,
      Value<String?> body,
      Value<int> lastUpdateTime,
      Value<bool> enabled,
      Value<String?> variable,
      Value<int> rowid,
    });
typedef $$HttpTTSTableUpdateCompanionBuilder =
    HttpTTSCompanion Function({
      Value<String> name,
      Value<String> url,
      Value<String?> contentType,
      Value<String?> body,
      Value<int> lastUpdateTime,
      Value<bool> enabled,
      Value<String?> variable,
      Value<int> rowid,
    });

class $$HttpTTSTableFilterComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HttpTTSTableOrderingComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get url => $composableBuilder(
    column: $table.url,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HttpTTSTableAnnotationComposer
    extends Composer<_$AppDatabase, $HttpTTSTable> {
  $$HttpTTSTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get url =>
      $composableBuilder(column: $table.url, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$HttpTTSTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HttpTTSTable,
          HttpTtsData,
          $$HttpTTSTableFilterComposer,
          $$HttpTTSTableOrderingComposer,
          $$HttpTTSTableAnnotationComposer,
          $$HttpTTSTableCreateCompanionBuilder,
          $$HttpTTSTableUpdateCompanionBuilder,
          (
            HttpTtsData,
            BaseReferences<_$AppDatabase, $HttpTTSTable, HttpTtsData>,
          ),
          HttpTtsData,
          PrefetchHooks Function()
        > {
  $$HttpTTSTableTableManager(_$AppDatabase db, $HttpTTSTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HttpTTSTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HttpTTSTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HttpTTSTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<String> url = const Value.absent(),
                Value<String?> contentType = const Value.absent(),
                Value<String?> body = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HttpTTSCompanion(
                name: name,
                url: url,
                contentType: contentType,
                body: body,
                lastUpdateTime: lastUpdateTime,
                enabled: enabled,
                variable: variable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                Value<String> url = const Value.absent(),
                Value<String?> contentType = const Value.absent(),
                Value<String?> body = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HttpTTSCompanion.insert(
                name: name,
                url: url,
                contentType: contentType,
                body: body,
                lastUpdateTime: lastUpdateTime,
                enabled: enabled,
                variable: variable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HttpTTSTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HttpTTSTable,
      HttpTtsData,
      $$HttpTTSTableFilterComposer,
      $$HttpTTSTableOrderingComposer,
      $$HttpTTSTableAnnotationComposer,
      $$HttpTTSTableCreateCompanionBuilder,
      $$HttpTTSTableUpdateCompanionBuilder,
      (HttpTtsData, BaseReferences<_$AppDatabase, $HttpTTSTable, HttpTtsData>),
      HttpTtsData,
      PrefetchHooks Function()
    >;
typedef $$CachesTableCreateCompanionBuilder =
    CachesCompanion Function({
      required String key,
      Value<String?> value,
      Value<int> deadline,
      Value<String?> bookUrl,
      Value<String?> kind,
      Value<int?> lastAccessAt,
      Value<int> rowid,
    });
typedef $$CachesTableUpdateCompanionBuilder =
    CachesCompanion Function({
      Value<String> key,
      Value<String?> value,
      Value<int> deadline,
      Value<String?> bookUrl,
      Value<String?> kind,
      Value<int?> lastAccessAt,
      Value<int> rowid,
    });

class $$CachesTableFilterComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastAccessAt => $composableBuilder(
    column: $table.lastAccessAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deadline => $composableBuilder(
    column: $table.deadline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bookUrl => $composableBuilder(
    column: $table.bookUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastAccessAt => $composableBuilder(
    column: $table.lastAccessAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachesTable> {
  $$CachesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get deadline =>
      $composableBuilder(column: $table.deadline, builder: (column) => column);

  GeneratedColumn<String> get bookUrl =>
      $composableBuilder(column: $table.bookUrl, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get lastAccessAt => $composableBuilder(
    column: $table.lastAccessAt,
    builder: (column) => column,
  );
}

class $$CachesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachesTable,
          Cache,
          $$CachesTableFilterComposer,
          $$CachesTableOrderingComposer,
          $$CachesTableAnnotationComposer,
          $$CachesTableCreateCompanionBuilder,
          $$CachesTableUpdateCompanionBuilder,
          (Cache, BaseReferences<_$AppDatabase, $CachesTable, Cache>),
          Cache,
          PrefetchHooks Function()
        > {
  $$CachesTableTableManager(_$AppDatabase db, $CachesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String?> value = const Value.absent(),
                Value<int> deadline = const Value.absent(),
                Value<String?> bookUrl = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<int?> lastAccessAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachesCompanion(
                key: key,
                value: value,
                deadline: deadline,
                bookUrl: bookUrl,
                kind: kind,
                lastAccessAt: lastAccessAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String key,
                Value<String?> value = const Value.absent(),
                Value<int> deadline = const Value.absent(),
                Value<String?> bookUrl = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<int?> lastAccessAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachesCompanion.insert(
                key: key,
                value: value,
                deadline: deadline,
                bookUrl: bookUrl,
                kind: kind,
                lastAccessAt: lastAccessAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachesTable,
      Cache,
      $$CachesTableFilterComposer,
      $$CachesTableOrderingComposer,
      $$CachesTableAnnotationComposer,
      $$CachesTableCreateCompanionBuilder,
      $$CachesTableUpdateCompanionBuilder,
      (Cache, BaseReferences<_$AppDatabase, $CachesTable, Cache>),
      Cache,
      PrefetchHooks Function()
    >;
typedef $$RuleSubsTableCreateCompanionBuilder =
    RuleSubsCompanion Function({
      required String sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<String?> sourceGroup,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<int> lastUpdateTime,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> variable,
      Value<int> rowid,
    });
typedef $$RuleSubsTableUpdateCompanionBuilder =
    RuleSubsCompanion Function({
      Value<String> sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<String?> sourceGroup,
      Value<int> customOrder,
      Value<bool> enabled,
      Value<int> lastUpdateTime,
      Value<String?> concurrentRate,
      Value<String?> header,
      Value<String?> loginUrl,
      Value<String?> variable,
      Value<int> rowid,
    });

class $$RuleSubsTableFilterComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RuleSubsTableOrderingComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RuleSubsTableAnnotationComposer
    extends Composer<_$AppDatabase, $RuleSubsTable> {
  $$RuleSubsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$RuleSubsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RuleSubsTable,
          RuleSub,
          $$RuleSubsTableFilterComposer,
          $$RuleSubsTableOrderingComposer,
          $$RuleSubsTableAnnotationComposer,
          $$RuleSubsTableCreateCompanionBuilder,
          $$RuleSubsTableUpdateCompanionBuilder,
          (RuleSub, BaseReferences<_$AppDatabase, $RuleSubsTable, RuleSub>),
          RuleSub,
          PrefetchHooks Function()
        > {
  $$RuleSubsTableTableManager(_$AppDatabase db, $RuleSubsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RuleSubsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RuleSubsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RuleSubsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceUrl = const Value.absent(),
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RuleSubsCompanion(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                customOrder: customOrder,
                enabled: enabled,
                lastUpdateTime: lastUpdateTime,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                variable: variable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceUrl,
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RuleSubsCompanion.insert(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                customOrder: customOrder,
                enabled: enabled,
                lastUpdateTime: lastUpdateTime,
                concurrentRate: concurrentRate,
                header: header,
                loginUrl: loginUrl,
                variable: variable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RuleSubsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RuleSubsTable,
      RuleSub,
      $$RuleSubsTableFilterComposer,
      $$RuleSubsTableOrderingComposer,
      $$RuleSubsTableAnnotationComposer,
      $$RuleSubsTableCreateCompanionBuilder,
      $$RuleSubsTableUpdateCompanionBuilder,
      (RuleSub, BaseReferences<_$AppDatabase, $RuleSubsTable, RuleSub>),
      RuleSub,
      PrefetchHooks Function()
    >;
typedef $$DictRulesTableCreateCompanionBuilder =
    DictRulesCompanion Function({
      Value<int> id,
      required String name,
      Value<String?> rule,
      Value<bool> enabled,
      Value<String?> variable,
    });
typedef $$DictRulesTableUpdateCompanionBuilder =
    DictRulesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> rule,
      Value<bool> enabled,
      Value<String?> variable,
    });

class $$DictRulesTableFilterComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DictRulesTableOrderingComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rule => $composableBuilder(
    column: $table.rule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DictRulesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DictRulesTable> {
  $$DictRulesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get rule =>
      $composableBuilder(column: $table.rule, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$DictRulesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DictRulesTable,
          DictRule,
          $$DictRulesTableFilterComposer,
          $$DictRulesTableOrderingComposer,
          $$DictRulesTableAnnotationComposer,
          $$DictRulesTableCreateCompanionBuilder,
          $$DictRulesTableUpdateCompanionBuilder,
          (DictRule, BaseReferences<_$AppDatabase, $DictRulesTable, DictRule>),
          DictRule,
          PrefetchHooks Function()
        > {
  $$DictRulesTableTableManager(_$AppDatabase db, $DictRulesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DictRulesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DictRulesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DictRulesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> rule = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
              }) => DictRulesCompanion(
                id: id,
                name: name,
                rule: rule,
                enabled: enabled,
                variable: variable,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String?> rule = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
              }) => DictRulesCompanion.insert(
                id: id,
                name: name,
                rule: rule,
                enabled: enabled,
                variable: variable,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DictRulesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DictRulesTable,
      DictRule,
      $$DictRulesTableFilterComposer,
      $$DictRulesTableOrderingComposer,
      $$DictRulesTableAnnotationComposer,
      $$DictRulesTableCreateCompanionBuilder,
      $$DictRulesTableUpdateCompanionBuilder,
      (DictRule, BaseReferences<_$AppDatabase, $DictRulesTable, DictRule>),
      DictRule,
      PrefetchHooks Function()
    >;
typedef $$KeyboardAssistsTableCreateCompanionBuilder =
    KeyboardAssistsCompanion Function({
      Value<int> id,
      Value<String> keyEvent,
      Value<String> action,
      Value<int> order,
    });
typedef $$KeyboardAssistsTableUpdateCompanionBuilder =
    KeyboardAssistsCompanion Function({
      Value<int> id,
      Value<String> keyEvent,
      Value<String> action,
      Value<int> order,
    });

class $$KeyboardAssistsTableFilterComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keyEvent => $composableBuilder(
    column: $table.keyEvent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KeyboardAssistsTableOrderingComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keyEvent => $composableBuilder(
    column: $table.keyEvent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get action => $composableBuilder(
    column: $table.action,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get order => $composableBuilder(
    column: $table.order,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyboardAssistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $KeyboardAssistsTable> {
  $$KeyboardAssistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get keyEvent =>
      $composableBuilder(column: $table.keyEvent, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<int> get order =>
      $composableBuilder(column: $table.order, builder: (column) => column);
}

class $$KeyboardAssistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KeyboardAssistsTable,
          KeyboardAssist,
          $$KeyboardAssistsTableFilterComposer,
          $$KeyboardAssistsTableOrderingComposer,
          $$KeyboardAssistsTableAnnotationComposer,
          $$KeyboardAssistsTableCreateCompanionBuilder,
          $$KeyboardAssistsTableUpdateCompanionBuilder,
          (
            KeyboardAssist,
            BaseReferences<
              _$AppDatabase,
              $KeyboardAssistsTable,
              KeyboardAssist
            >,
          ),
          KeyboardAssist,
          PrefetchHooks Function()
        > {
  $$KeyboardAssistsTableTableManager(
    _$AppDatabase db,
    $KeyboardAssistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyboardAssistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyboardAssistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyboardAssistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> keyEvent = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<int> order = const Value.absent(),
              }) => KeyboardAssistsCompanion(
                id: id,
                keyEvent: keyEvent,
                action: action,
                order: order,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> keyEvent = const Value.absent(),
                Value<String> action = const Value.absent(),
                Value<int> order = const Value.absent(),
              }) => KeyboardAssistsCompanion.insert(
                id: id,
                keyEvent: keyEvent,
                action: action,
                order: order,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KeyboardAssistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KeyboardAssistsTable,
      KeyboardAssist,
      $$KeyboardAssistsTableFilterComposer,
      $$KeyboardAssistsTableOrderingComposer,
      $$KeyboardAssistsTableAnnotationComposer,
      $$KeyboardAssistsTableCreateCompanionBuilder,
      $$KeyboardAssistsTableUpdateCompanionBuilder,
      (
        KeyboardAssist,
        BaseReferences<_$AppDatabase, $KeyboardAssistsTable, KeyboardAssist>,
      ),
      KeyboardAssist,
      PrefetchHooks Function()
    >;
typedef $$ServersTableCreateCompanionBuilder =
    ServersCompanion Function({
      required String name,
      Value<String> host,
      Value<int> port,
      Value<String> secretKey,
      Value<bool> enabled,
      Value<String?> variable,
      Value<int> rowid,
    });
typedef $$ServersTableUpdateCompanionBuilder =
    ServersCompanion Function({
      Value<String> name,
      Value<String> host,
      Value<int> port,
      Value<String> secretKey,
      Value<bool> enabled,
      Value<String?> variable,
      Value<int> rowid,
    });

class $$ServersTableFilterComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get port => $composableBuilder(
    column: $table.port,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get secretKey => $composableBuilder(
    column: $table.secretKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ServersTableOrderingComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get host => $composableBuilder(
    column: $table.host,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get port => $composableBuilder(
    column: $table.port,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get secretKey => $composableBuilder(
    column: $table.secretKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get host =>
      $composableBuilder(column: $table.host, builder: (column) => column);

  GeneratedColumn<int> get port =>
      $composableBuilder(column: $table.port, builder: (column) => column);

  GeneratedColumn<String> get secretKey =>
      $composableBuilder(column: $table.secretKey, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$ServersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ServersTable,
          Server,
          $$ServersTableFilterComposer,
          $$ServersTableOrderingComposer,
          $$ServersTableAnnotationComposer,
          $$ServersTableCreateCompanionBuilder,
          $$ServersTableUpdateCompanionBuilder,
          (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
          Server,
          PrefetchHooks Function()
        > {
  $$ServersTableTableManager(_$AppDatabase db, $ServersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ServersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> name = const Value.absent(),
                Value<String> host = const Value.absent(),
                Value<int> port = const Value.absent(),
                Value<String> secretKey = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServersCompanion(
                name: name,
                host: host,
                port: port,
                secretKey: secretKey,
                enabled: enabled,
                variable: variable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String name,
                Value<String> host = const Value.absent(),
                Value<int> port = const Value.absent(),
                Value<String> secretKey = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServersCompanion.insert(
                name: name,
                host: host,
                port: port,
                secretKey: secretKey,
                enabled: enabled,
                variable: variable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ServersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ServersTable,
      Server,
      $$ServersTableFilterComposer,
      $$ServersTableOrderingComposer,
      $$ServersTableAnnotationComposer,
      $$ServersTableCreateCompanionBuilder,
      $$ServersTableUpdateCompanionBuilder,
      (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
      Server,
      PrefetchHooks Function()
    >;
typedef $$SubscriptionSourcesTableCreateCompanionBuilder =
    SubscriptionSourcesCompanion Function({
      required String sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<String?> sourceGroup,
      Value<String?> sourceComment,
      Value<bool> enabled,
      Value<int> lastUpdateTime,
      Value<int> customOrder,
      Value<String?> header,
      Value<String?> variable,
      Value<String?> variableComment,
      Value<String?> sortUrl,
      Value<String?> jsLib,
      Value<String?> concurrentRate,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<bool> singleUrl,
      Value<bool> enableJs,
      Value<bool> enabledCookieJar,
      Value<bool> loadWithBaseUrl,
      Value<bool> cacheFirst,
      Value<bool> preload,
      Value<bool> showWebLog,
      Value<String?> injectJs,
      Value<String?> jsUrlInterceptor,
      Value<String?> style,
      Value<int> articleStyle,
      Value<String?> articleListRule,
      Value<String?> articleTitleRule,
      Value<String?> articleDescriptionRule,
      Value<String?> articleContentRule,
      Value<String?> articleUrlRule,
      Value<String?> articleImageRule,
      Value<String?> articleTimeRule,
      Value<String?> articleNextPageRule,
      Value<String?> coverDecodeJs,
      Value<String?> contentWhitelist,
      Value<String?> contentBlacklist,
      Value<int> rowid,
    });
typedef $$SubscriptionSourcesTableUpdateCompanionBuilder =
    SubscriptionSourcesCompanion Function({
      Value<String> sourceUrl,
      Value<String> sourceName,
      Value<String?> sourceIcon,
      Value<String?> sourceGroup,
      Value<String?> sourceComment,
      Value<bool> enabled,
      Value<int> lastUpdateTime,
      Value<int> customOrder,
      Value<String?> header,
      Value<String?> variable,
      Value<String?> variableComment,
      Value<String?> sortUrl,
      Value<String?> jsLib,
      Value<String?> concurrentRate,
      Value<String?> loginUrl,
      Value<String?> loginUi,
      Value<String?> loginCheckJs,
      Value<bool> singleUrl,
      Value<bool> enableJs,
      Value<bool> enabledCookieJar,
      Value<bool> loadWithBaseUrl,
      Value<bool> cacheFirst,
      Value<bool> preload,
      Value<bool> showWebLog,
      Value<String?> injectJs,
      Value<String?> jsUrlInterceptor,
      Value<String?> style,
      Value<int> articleStyle,
      Value<String?> articleListRule,
      Value<String?> articleTitleRule,
      Value<String?> articleDescriptionRule,
      Value<String?> articleContentRule,
      Value<String?> articleUrlRule,
      Value<String?> articleImageRule,
      Value<String?> articleTimeRule,
      Value<String?> articleNextPageRule,
      Value<String?> coverDecodeJs,
      Value<String?> contentWhitelist,
      Value<String?> contentBlacklist,
      Value<int> rowid,
    });

class $$SubscriptionSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $SubscriptionSourcesTable> {
  $$SubscriptionSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sortUrl => $composableBuilder(
    column: $table.sortUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enableJs => $composableBuilder(
    column: $table.enableJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get preload => $composableBuilder(
    column: $table.preload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get injectJs => $composableBuilder(
    column: $table.injectJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get jsUrlInterceptor => $composableBuilder(
    column: $table.jsUrlInterceptor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleListRule => $composableBuilder(
    column: $table.articleListRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleTitleRule => $composableBuilder(
    column: $table.articleTitleRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleDescriptionRule => $composableBuilder(
    column: $table.articleDescriptionRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleContentRule => $composableBuilder(
    column: $table.articleContentRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleUrlRule => $composableBuilder(
    column: $table.articleUrlRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleImageRule => $composableBuilder(
    column: $table.articleImageRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleTimeRule => $composableBuilder(
    column: $table.articleTimeRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleNextPageRule => $composableBuilder(
    column: $table.articleNextPageRule,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubscriptionSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $SubscriptionSourcesTable> {
  $$SubscriptionSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get header => $composableBuilder(
    column: $table.header,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sortUrl => $composableBuilder(
    column: $table.sortUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsLib => $composableBuilder(
    column: $table.jsLib,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUrl => $composableBuilder(
    column: $table.loginUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginUi => $composableBuilder(
    column: $table.loginUi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get singleUrl => $composableBuilder(
    column: $table.singleUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enableJs => $composableBuilder(
    column: $table.enableJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get preload => $composableBuilder(
    column: $table.preload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get injectJs => $composableBuilder(
    column: $table.injectJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get jsUrlInterceptor => $composableBuilder(
    column: $table.jsUrlInterceptor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get style => $composableBuilder(
    column: $table.style,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleListRule => $composableBuilder(
    column: $table.articleListRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleTitleRule => $composableBuilder(
    column: $table.articleTitleRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleDescriptionRule => $composableBuilder(
    column: $table.articleDescriptionRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleContentRule => $composableBuilder(
    column: $table.articleContentRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleUrlRule => $composableBuilder(
    column: $table.articleUrlRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleImageRule => $composableBuilder(
    column: $table.articleImageRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleTimeRule => $composableBuilder(
    column: $table.articleTimeRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleNextPageRule => $composableBuilder(
    column: $table.articleNextPageRule,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubscriptionSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubscriptionSourcesTable> {
  $$SubscriptionSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get sourceName => $composableBuilder(
    column: $table.sourceName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceIcon => $composableBuilder(
    column: $table.sourceIcon,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceGroup => $composableBuilder(
    column: $table.sourceGroup,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceComment => $composableBuilder(
    column: $table.sourceComment,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<int> get lastUpdateTime => $composableBuilder(
    column: $table.lastUpdateTime,
    builder: (column) => column,
  );

  GeneratedColumn<int> get customOrder => $composableBuilder(
    column: $table.customOrder,
    builder: (column) => column,
  );

  GeneratedColumn<String> get header =>
      $composableBuilder(column: $table.header, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);

  GeneratedColumn<String> get variableComment => $composableBuilder(
    column: $table.variableComment,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sortUrl =>
      $composableBuilder(column: $table.sortUrl, builder: (column) => column);

  GeneratedColumn<String> get jsLib =>
      $composableBuilder(column: $table.jsLib, builder: (column) => column);

  GeneratedColumn<String> get concurrentRate => $composableBuilder(
    column: $table.concurrentRate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get loginUrl =>
      $composableBuilder(column: $table.loginUrl, builder: (column) => column);

  GeneratedColumn<String> get loginUi =>
      $composableBuilder(column: $table.loginUi, builder: (column) => column);

  GeneratedColumn<String> get loginCheckJs => $composableBuilder(
    column: $table.loginCheckJs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get singleUrl =>
      $composableBuilder(column: $table.singleUrl, builder: (column) => column);

  GeneratedColumn<bool> get enableJs =>
      $composableBuilder(column: $table.enableJs, builder: (column) => column);

  GeneratedColumn<bool> get enabledCookieJar => $composableBuilder(
    column: $table.enabledCookieJar,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get loadWithBaseUrl => $composableBuilder(
    column: $table.loadWithBaseUrl,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get cacheFirst => $composableBuilder(
    column: $table.cacheFirst,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get preload =>
      $composableBuilder(column: $table.preload, builder: (column) => column);

  GeneratedColumn<bool> get showWebLog => $composableBuilder(
    column: $table.showWebLog,
    builder: (column) => column,
  );

  GeneratedColumn<String> get injectJs =>
      $composableBuilder(column: $table.injectJs, builder: (column) => column);

  GeneratedColumn<String> get jsUrlInterceptor => $composableBuilder(
    column: $table.jsUrlInterceptor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get style =>
      $composableBuilder(column: $table.style, builder: (column) => column);

  GeneratedColumn<int> get articleStyle => $composableBuilder(
    column: $table.articleStyle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleListRule => $composableBuilder(
    column: $table.articleListRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleTitleRule => $composableBuilder(
    column: $table.articleTitleRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleDescriptionRule => $composableBuilder(
    column: $table.articleDescriptionRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleContentRule => $composableBuilder(
    column: $table.articleContentRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleUrlRule => $composableBuilder(
    column: $table.articleUrlRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleImageRule => $composableBuilder(
    column: $table.articleImageRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleTimeRule => $composableBuilder(
    column: $table.articleTimeRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get articleNextPageRule => $composableBuilder(
    column: $table.articleNextPageRule,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverDecodeJs => $composableBuilder(
    column: $table.coverDecodeJs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentWhitelist => $composableBuilder(
    column: $table.contentWhitelist,
    builder: (column) => column,
  );

  GeneratedColumn<String> get contentBlacklist => $composableBuilder(
    column: $table.contentBlacklist,
    builder: (column) => column,
  );
}

class $$SubscriptionSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubscriptionSourcesTable,
          SubscriptionSource,
          $$SubscriptionSourcesTableFilterComposer,
          $$SubscriptionSourcesTableOrderingComposer,
          $$SubscriptionSourcesTableAnnotationComposer,
          $$SubscriptionSourcesTableCreateCompanionBuilder,
          $$SubscriptionSourcesTableUpdateCompanionBuilder,
          (
            SubscriptionSource,
            BaseReferences<
              _$AppDatabase,
              $SubscriptionSourcesTable,
              SubscriptionSource
            >,
          ),
          SubscriptionSource,
          PrefetchHooks Function()
        > {
  $$SubscriptionSourcesTableTableManager(
    _$AppDatabase db,
    $SubscriptionSourcesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubscriptionSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubscriptionSourcesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SubscriptionSourcesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sourceUrl = const Value.absent(),
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<String?> sourceComment = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<String?> sortUrl = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<bool> singleUrl = const Value.absent(),
                Value<bool> enableJs = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<bool> loadWithBaseUrl = const Value.absent(),
                Value<bool> cacheFirst = const Value.absent(),
                Value<bool> preload = const Value.absent(),
                Value<bool> showWebLog = const Value.absent(),
                Value<String?> injectJs = const Value.absent(),
                Value<String?> jsUrlInterceptor = const Value.absent(),
                Value<String?> style = const Value.absent(),
                Value<int> articleStyle = const Value.absent(),
                Value<String?> articleListRule = const Value.absent(),
                Value<String?> articleTitleRule = const Value.absent(),
                Value<String?> articleDescriptionRule = const Value.absent(),
                Value<String?> articleContentRule = const Value.absent(),
                Value<String?> articleUrlRule = const Value.absent(),
                Value<String?> articleImageRule = const Value.absent(),
                Value<String?> articleTimeRule = const Value.absent(),
                Value<String?> articleNextPageRule = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> contentWhitelist = const Value.absent(),
                Value<String?> contentBlacklist = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionSourcesCompanion(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                sourceComment: sourceComment,
                enabled: enabled,
                lastUpdateTime: lastUpdateTime,
                customOrder: customOrder,
                header: header,
                variable: variable,
                variableComment: variableComment,
                sortUrl: sortUrl,
                jsLib: jsLib,
                concurrentRate: concurrentRate,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                singleUrl: singleUrl,
                enableJs: enableJs,
                enabledCookieJar: enabledCookieJar,
                loadWithBaseUrl: loadWithBaseUrl,
                cacheFirst: cacheFirst,
                preload: preload,
                showWebLog: showWebLog,
                injectJs: injectJs,
                jsUrlInterceptor: jsUrlInterceptor,
                style: style,
                articleStyle: articleStyle,
                articleListRule: articleListRule,
                articleTitleRule: articleTitleRule,
                articleDescriptionRule: articleDescriptionRule,
                articleContentRule: articleContentRule,
                articleUrlRule: articleUrlRule,
                articleImageRule: articleImageRule,
                articleTimeRule: articleTimeRule,
                articleNextPageRule: articleNextPageRule,
                coverDecodeJs: coverDecodeJs,
                contentWhitelist: contentWhitelist,
                contentBlacklist: contentBlacklist,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceUrl,
                Value<String> sourceName = const Value.absent(),
                Value<String?> sourceIcon = const Value.absent(),
                Value<String?> sourceGroup = const Value.absent(),
                Value<String?> sourceComment = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<int> lastUpdateTime = const Value.absent(),
                Value<int> customOrder = const Value.absent(),
                Value<String?> header = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<String?> variableComment = const Value.absent(),
                Value<String?> sortUrl = const Value.absent(),
                Value<String?> jsLib = const Value.absent(),
                Value<String?> concurrentRate = const Value.absent(),
                Value<String?> loginUrl = const Value.absent(),
                Value<String?> loginUi = const Value.absent(),
                Value<String?> loginCheckJs = const Value.absent(),
                Value<bool> singleUrl = const Value.absent(),
                Value<bool> enableJs = const Value.absent(),
                Value<bool> enabledCookieJar = const Value.absent(),
                Value<bool> loadWithBaseUrl = const Value.absent(),
                Value<bool> cacheFirst = const Value.absent(),
                Value<bool> preload = const Value.absent(),
                Value<bool> showWebLog = const Value.absent(),
                Value<String?> injectJs = const Value.absent(),
                Value<String?> jsUrlInterceptor = const Value.absent(),
                Value<String?> style = const Value.absent(),
                Value<int> articleStyle = const Value.absent(),
                Value<String?> articleListRule = const Value.absent(),
                Value<String?> articleTitleRule = const Value.absent(),
                Value<String?> articleDescriptionRule = const Value.absent(),
                Value<String?> articleContentRule = const Value.absent(),
                Value<String?> articleUrlRule = const Value.absent(),
                Value<String?> articleImageRule = const Value.absent(),
                Value<String?> articleTimeRule = const Value.absent(),
                Value<String?> articleNextPageRule = const Value.absent(),
                Value<String?> coverDecodeJs = const Value.absent(),
                Value<String?> contentWhitelist = const Value.absent(),
                Value<String?> contentBlacklist = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionSourcesCompanion.insert(
                sourceUrl: sourceUrl,
                sourceName: sourceName,
                sourceIcon: sourceIcon,
                sourceGroup: sourceGroup,
                sourceComment: sourceComment,
                enabled: enabled,
                lastUpdateTime: lastUpdateTime,
                customOrder: customOrder,
                header: header,
                variable: variable,
                variableComment: variableComment,
                sortUrl: sortUrl,
                jsLib: jsLib,
                concurrentRate: concurrentRate,
                loginUrl: loginUrl,
                loginUi: loginUi,
                loginCheckJs: loginCheckJs,
                singleUrl: singleUrl,
                enableJs: enableJs,
                enabledCookieJar: enabledCookieJar,
                loadWithBaseUrl: loadWithBaseUrl,
                cacheFirst: cacheFirst,
                preload: preload,
                showWebLog: showWebLog,
                injectJs: injectJs,
                jsUrlInterceptor: jsUrlInterceptor,
                style: style,
                articleStyle: articleStyle,
                articleListRule: articleListRule,
                articleTitleRule: articleTitleRule,
                articleDescriptionRule: articleDescriptionRule,
                articleContentRule: articleContentRule,
                articleUrlRule: articleUrlRule,
                articleImageRule: articleImageRule,
                articleTimeRule: articleTimeRule,
                articleNextPageRule: articleNextPageRule,
                coverDecodeJs: coverDecodeJs,
                contentWhitelist: contentWhitelist,
                contentBlacklist: contentBlacklist,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SubscriptionSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubscriptionSourcesTable,
      SubscriptionSource,
      $$SubscriptionSourcesTableFilterComposer,
      $$SubscriptionSourcesTableOrderingComposer,
      $$SubscriptionSourcesTableAnnotationComposer,
      $$SubscriptionSourcesTableCreateCompanionBuilder,
      $$SubscriptionSourcesTableUpdateCompanionBuilder,
      (
        SubscriptionSource,
        BaseReferences<
          _$AppDatabase,
          $SubscriptionSourcesTable,
          SubscriptionSource
        >,
      ),
      SubscriptionSource,
      PrefetchHooks Function()
    >;
typedef $$SubscriptionArticlesTableCreateCompanionBuilder =
    SubscriptionArticlesCompanion Function({
      required String sourceUrl,
      required String title,
      required String articleUrl,
      Value<String?> description,
      Value<String?> content,
      Value<String?> imageUrl,
      Value<int> publishTime,
      Value<bool> isRead,
      Value<bool> isStarred,
      Value<String?> variable,
      Value<int> rowid,
    });
typedef $$SubscriptionArticlesTableUpdateCompanionBuilder =
    SubscriptionArticlesCompanion Function({
      Value<String> sourceUrl,
      Value<String> title,
      Value<String> articleUrl,
      Value<String?> description,
      Value<String?> content,
      Value<String?> imageUrl,
      Value<int> publishTime,
      Value<bool> isRead,
      Value<bool> isStarred,
      Value<String?> variable,
      Value<int> rowid,
    });

class $$SubscriptionArticlesTableFilterComposer
    extends Composer<_$AppDatabase, $SubscriptionArticlesTable> {
  $$SubscriptionArticlesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get articleUrl => $composableBuilder(
    column: $table.articleUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get publishTime => $composableBuilder(
    column: $table.publishTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isStarred => $composableBuilder(
    column: $table.isStarred,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SubscriptionArticlesTableOrderingComposer
    extends Composer<_$AppDatabase, $SubscriptionArticlesTable> {
  $$SubscriptionArticlesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get articleUrl => $composableBuilder(
    column: $table.articleUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageUrl => $composableBuilder(
    column: $table.imageUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get publishTime => $composableBuilder(
    column: $table.publishTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isRead => $composableBuilder(
    column: $table.isRead,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isStarred => $composableBuilder(
    column: $table.isStarred,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get variable => $composableBuilder(
    column: $table.variable,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SubscriptionArticlesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SubscriptionArticlesTable> {
  $$SubscriptionArticlesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get articleUrl => $composableBuilder(
    column: $table.articleUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get imageUrl =>
      $composableBuilder(column: $table.imageUrl, builder: (column) => column);

  GeneratedColumn<int> get publishTime => $composableBuilder(
    column: $table.publishTime,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isRead =>
      $composableBuilder(column: $table.isRead, builder: (column) => column);

  GeneratedColumn<bool> get isStarred =>
      $composableBuilder(column: $table.isStarred, builder: (column) => column);

  GeneratedColumn<String> get variable =>
      $composableBuilder(column: $table.variable, builder: (column) => column);
}

class $$SubscriptionArticlesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SubscriptionArticlesTable,
          SubscriptionArticle,
          $$SubscriptionArticlesTableFilterComposer,
          $$SubscriptionArticlesTableOrderingComposer,
          $$SubscriptionArticlesTableAnnotationComposer,
          $$SubscriptionArticlesTableCreateCompanionBuilder,
          $$SubscriptionArticlesTableUpdateCompanionBuilder,
          (
            SubscriptionArticle,
            BaseReferences<
              _$AppDatabase,
              $SubscriptionArticlesTable,
              SubscriptionArticle
            >,
          ),
          SubscriptionArticle,
          PrefetchHooks Function()
        > {
  $$SubscriptionArticlesTableTableManager(
    _$AppDatabase db,
    $SubscriptionArticlesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SubscriptionArticlesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SubscriptionArticlesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$SubscriptionArticlesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> sourceUrl = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> articleUrl = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> imageUrl = const Value.absent(),
                Value<int> publishTime = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> isStarred = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionArticlesCompanion(
                sourceUrl: sourceUrl,
                title: title,
                articleUrl: articleUrl,
                description: description,
                content: content,
                imageUrl: imageUrl,
                publishTime: publishTime,
                isRead: isRead,
                isStarred: isStarred,
                variable: variable,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceUrl,
                required String title,
                required String articleUrl,
                Value<String?> description = const Value.absent(),
                Value<String?> content = const Value.absent(),
                Value<String?> imageUrl = const Value.absent(),
                Value<int> publishTime = const Value.absent(),
                Value<bool> isRead = const Value.absent(),
                Value<bool> isStarred = const Value.absent(),
                Value<String?> variable = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SubscriptionArticlesCompanion.insert(
                sourceUrl: sourceUrl,
                title: title,
                articleUrl: articleUrl,
                description: description,
                content: content,
                imageUrl: imageUrl,
                publishTime: publishTime,
                isRead: isRead,
                isStarred: isStarred,
                variable: variable,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SubscriptionArticlesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SubscriptionArticlesTable,
      SubscriptionArticle,
      $$SubscriptionArticlesTableFilterComposer,
      $$SubscriptionArticlesTableOrderingComposer,
      $$SubscriptionArticlesTableAnnotationComposer,
      $$SubscriptionArticlesTableCreateCompanionBuilder,
      $$SubscriptionArticlesTableUpdateCompanionBuilder,
      (
        SubscriptionArticle,
        BaseReferences<
          _$AppDatabase,
          $SubscriptionArticlesTable,
          SubscriptionArticle
        >,
      ),
      SubscriptionArticle,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db, _db.books);
  $$BookGroupsTableTableManager get bookGroups =>
      $$BookGroupsTableTableManager(_db, _db.bookGroups);
  $$BookSourcesTableTableManager get bookSources =>
      $$BookSourcesTableTableManager(_db, _db.bookSources);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db, _db.chapters);
  $$SearchBooksTableTableManager get searchBooks =>
      $$SearchBooksTableTableManager(_db, _db.searchBooks);
  $$SearchKeywordsTableTableManager get searchKeywords =>
      $$SearchKeywordsTableTableManager(_db, _db.searchKeywords);
  $$ReplaceRulesTableTableManager get replaceRules =>
      $$ReplaceRulesTableTableManager(_db, _db.replaceRules);
  $$BookmarksTableTableManager get bookmarks =>
      $$BookmarksTableTableManager(_db, _db.bookmarks);
  $$CookiesTableTableManager get cookies =>
      $$CookiesTableTableManager(_db, _db.cookies);
  $$RssSourcesTableTableManager get rssSources =>
      $$RssSourcesTableTableManager(_db, _db.rssSources);
  $$RssArticlesTableTableManager get rssArticles =>
      $$RssArticlesTableTableManager(_db, _db.rssArticles);
  $$RssStarsTableTableManager get rssStars =>
      $$RssStarsTableTableManager(_db, _db.rssStars);
  $$RssReadRecordsTableTableManager get rssReadRecords =>
      $$RssReadRecordsTableTableManager(_db, _db.rssReadRecords);
  $$TxtTocRulesTableTableManager get txtTocRules =>
      $$TxtTocRulesTableTableManager(_db, _db.txtTocRules);
  $$ReadRecordsTableTableManager get readRecords =>
      $$ReadRecordsTableTableManager(_db, _db.readRecords);
  $$HttpTTSTableTableManager get httpTTS =>
      $$HttpTTSTableTableManager(_db, _db.httpTTS);
  $$CachesTableTableManager get caches =>
      $$CachesTableTableManager(_db, _db.caches);
  $$RuleSubsTableTableManager get ruleSubs =>
      $$RuleSubsTableTableManager(_db, _db.ruleSubs);
  $$DictRulesTableTableManager get dictRules =>
      $$DictRulesTableTableManager(_db, _db.dictRules);
  $$KeyboardAssistsTableTableManager get keyboardAssists =>
      $$KeyboardAssistsTableTableManager(_db, _db.keyboardAssists);
  $$ServersTableTableManager get servers =>
      $$ServersTableTableManager(_db, _db.servers);
  $$SubscriptionSourcesTableTableManager get subscriptionSources =>
      $$SubscriptionSourcesTableTableManager(_db, _db.subscriptionSources);
  $$SubscriptionArticlesTableTableManager get subscriptionArticles =>
      $$SubscriptionArticlesTableTableManager(_db, _db.subscriptionArticles);
}
