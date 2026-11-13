from pathlib import Path
import hashlib,json,re,shutil
nl=chr(10)
root=Path('build/task-tmp/epub-open-20261113/parser-probe')
files=['lib/model/local_book/'+p for p in ['epub_parser.dart','epub_document_context.dart','epub_style_resolver.dart','epub_content_marker.dart','epub_heading.dart','epub_paragraph.dart','epub_list.dart','epub_image.dart','book_file_parser.dart','local_book_result.dart']]+['lib/data/entities/book.dart','lib/data/entities/book.g.dart','lib/data/entities/base_book.dart','lib/utils/path_utils.dart']
hashes={}
for name in files:
 src=Path(name);dst=root/name;dst.parent.mkdir(parents=True,exist_ok=True)
 shutil.copyfile(src,dst);hashes[name]=hashlib.sha256(src.read_bytes()).hexdigest()
(root/'sources.json').write_text(json.dumps(hashes,indent=2),encoding='utf-8')
(root/'lib/config').mkdir(parents=True,exist_ok=True)
constants=Path('lib/config/app_constants.dart').read_text(encoding='utf-8')
values=[re.search(r'static const String '+n+r' = ([^;]+);',constants).group(0) for n in ['localScheme','localOrigin']]
(root/'lib/config/app_constants.dart').write_text('class AppConstants {'+''.join(values)+'}',encoding='utf-8')
(root/'lib/utils/logger.dart').write_text("class LogHelper { static void info(String s) {} static void debug(String s) {} static void warning(String s,{Object? error,StackTrace? stackTrace}) {} static void error(String s,{Object? error,StackTrace? stackTrace}) {} }",encoding='utf-8')
folder=root/'lib/model/local_book'
(folder/'profile_support.dart').write_text("final profile = <String,int>{}; T timed<T>(String key,T Function() fn) {final w=Stopwatch()..start();try{return fn();}finally{profile.update(key,(v)=>v+w.elapsedMicroseconds,ifAbsent:()=>w.elapsedMicroseconds);}}",encoding='utf-8')
p=folder/'epub_parser.dart';s="import 'profile_support.dart';"+nl+p.read_text(encoding='utf-8')
s=s.replace('  Future<LocalBookResult> parse(File file) async {','  Future<LocalBookResult> parse(File file) async {'+nl+"    final clock = Stopwatch()..start();"+nl+"    void mark(String key) { profile[key]=clock.elapsedMicroseconds; clock.reset(); }")
s=s.replace('    final images = await _extractImages(package.archive, bookUrl);',"    mark('packageUs');"+nl+'    final images = await _extractImages(package.archive, bookUrl);'+nl+"    mark('extractImagesUs');")
s=s.replace('    final buffer = StringBuffer();',"    mark('chaptersUs');"+nl+'    final buffer = StringBuffer();',1)
s=s.replace('    final cachePath = PathUtils.getEpubCachePath(bookUrl);',"    mark('assembleUs');"+nl+'    final cachePath = PathUtils.getEpubCachePath(bookUrl);',1)
s=s.replace('    final metadata = package.metadata;',"    mark('writeUs');"+nl+'    final metadata = package.metadata;',1)
s=s.replace('final context = documents.contextFor(documentPath, xhtml);',"final context = timed('domUs', () => documents.contextFor(documentPath, xhtml));")
s=s.replace('final documentStyles = documents.stylesFor(context);',"final documentStyles = timed('stylesUs', () => documents.stylesFor(context));")
s=s.replace('var result = HtmlUnescape().convert(value);',"var result = timed('unescapeUs', () => HtmlUnescape().convert(value));")
p.write_text(s,encoding='utf-8')
(root/'main.dart').write_text("import 'dart:convert'; import 'dart:io'; import 'lib/model/local_book/epub_parser.dart'; import 'lib/model/local_book/profile_support.dart'; import 'lib/utils/path_utils.dart'; Future<void> main(List<String> args) async {final root=Directory.current.path; if(!File('$root/.epub-open-sandbox').existsSync()) throw StateError('sandbox required'); PathUtils.init(projectRoot:root); final w=Stopwatch()..start(); final r=await EpubParser().parse(File(args[0])); final result={'totalUs':w.elapsedMicroseconds,'stages':profile,'chapters':r.chapters.length,'chars':r.fullContent.length}; await File('profile.json').writeAsString(jsonEncode(result)); print(jsonEncode(result));}",encoding='utf-8')
print(root)
