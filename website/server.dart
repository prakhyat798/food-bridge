import 'dart:io';

const Map<String, String> mimeTypes = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.apk': 'application/vnd.android.package-archive',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
  '.map': 'application/json',
};

Future<void> serveDirectory({
  required String directoryPath,
  required int port,
  bool spaFallback = false,
}) async {
  final dir = Directory(directoryPath);
  if (!dir.existsSync()) {
    stdout.writeln('Directory does not exist: $directoryPath');
    return;
  }

  HttpServer server;
  try {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
  } catch (e) {
    stdout.writeln('Port $port is already in use or unavailable: $e');
    return;
  }

  stdout.writeln('Serving $directoryPath on http://127.0.0.1:$port/');

  await for (HttpRequest request in server) {
    try {
      final res = request.response;
      res.headers.set('Access-Control-Allow-Origin', '*');
      res.headers.set('Access-Control-Allow-Methods', 'GET, HEAD, OPTIONS');
      res.headers.set('Access-Control-Allow-Headers', '*');
      res.headers.set('Cache-Control', 'no-cache');

      if (request.method == 'OPTIONS') {
        res.statusCode = HttpStatus.ok;
        await res.close();
        continue;
      }

      if (request.method != 'GET' && request.method != 'HEAD') {
        res.statusCode = HttpStatus.methodNotAllowed;
        await res.close();
        continue;
      }

      String pathPart = Uri.decodeComponent(request.uri.path);
      if (pathPart == '/' || pathPart.isEmpty) {
        pathPart = '/index.html';
      }

      String normalizedRel = pathPart.replaceAll('\\', '/');
      if (normalizedRel.startsWith('/')) {
        normalizedRel = normalizedRel.substring(1);
      }

      final canonicalRoot = dir.resolveSymbolicLinksSync();
      File file = File('$canonicalRoot${Platform.pathSeparator}${normalizedRel.replaceAll('/', Platform.pathSeparator)}');
      final resolvedPath = file.absolute.uri.normalizePath().toFilePath();
      if (!resolvedPath.startsWith(canonicalRoot)) {
        res.statusCode = HttpStatus.forbidden;
        res.write('Forbidden');
        await res.close();
        continue;
      }
      file = File(resolvedPath);

      if (!file.existsSync() && spaFallback) {
        final candidate = File('${dir.path}${Platform.pathSeparator}index.html');
        if (candidate.existsSync()) {
          file = candidate;
        }
      }

      if (!file.existsSync() || file.statSync().type != FileSystemEntityType.file) {
        res.statusCode = HttpStatus.notFound;
        res.write('Not Found');
        await res.close();
        continue;
      }

      final ext = file.path.contains('.') ? file.path.substring(file.path.lastIndexOf('.')).toLowerCase() : '';
      final mime = mimeTypes[ext] ?? 'application/octet-stream';
      res.headers.set('Content-Type', mime);

      if (request.method == 'HEAD') {
        await res.close();
        continue;
      }

      await file.openRead().pipe(res);
    } catch (e) {
      try {
        request.response.statusCode = HttpStatus.internalServerError;
        await request.response.close();
      } catch (_) {}
    }
  }
}

void main(List<String> args) async {
  final scriptDir = File(Platform.script.toFilePath()).parent;
  final rootDir = scriptDir.path.endsWith('website') ? scriptDir.parent : scriptDir;

  final websiteDir = '${rootDir.path}${Platform.pathSeparator}website';
  final buildWebDir = '${rootDir.path}${Platform.pathSeparator}build${Platform.pathSeparator}web';

  // Start website on 8081
  serveDirectory(directoryPath: websiteDir, port: 8081, spaFallback: false);

  // If build/web exists, serve Flutter app on 8080
  if (Directory(buildWebDir).existsSync()) {
    serveDirectory(directoryPath: buildWebDir, port: 8080, spaFallback: true);
  }
}
