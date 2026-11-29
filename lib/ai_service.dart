import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:path_provider/path_provider.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'config.dart';

const aiStyles = {'anime':'Anime', 'cartoon':'3D Cartoon', 'cyberpunk':'Cyberpunk', 'comic':'Comic', 'oil':'Oil painting', 'young_adult':'Younger adult', 'space_hero':'Space hero', 'fairytale':'Fairytale hero'};
class LimitException implements Exception {}
Future<File> generateAi(File src, String style) async {
  if (!cloudEnabled) throw StateError('Cloud generation is not configured.');
  if (!aiStyles.containsKey(style)) throw ArgumentError('Unknown style');
  if (await src.length() > 4 * 1024 * 1024) {
    throw Exception(tr('Choose a smaller photo (up to 4 MB).', 'Alege o fotografie mai mică (până la 4 MB).'));
  }
  final user = await Purchases.appUserID;
  final client = http.Client();
  try {
    final request = http.MultipartRequest('POST', Uri.parse('$backendUrl/generate'))
      ..headers['x-customer-id'] = user
      ..fields['style'] = style
      ..files.add(await http.MultipartFile.fromPath('image', src.path, contentType: MediaType('image', src.path.toLowerCase().endsWith('.png') ? 'png' : src.path.toLowerCase().endsWith('.webp') ? 'webp' : 'jpeg')));
    final response = await http.Response.fromStream(await client.send(request)).timeout(const Duration(seconds:120));
    if (response.statusCode == 402 || response.statusCode == 429) throw LimitException();
    if (response.statusCode != 200) throw Exception(tr('Generation is unavailable. No result was saved.', 'Generarea nu este disponibilă. Nu a fost salvat niciun rezultat.'));
    final payload = jsonDecode(response.body) as Map<String,dynamic>;
    final bytes = base64Decode(payload['image'] as String);
    if (bytes.isEmpty || bytes.length > 20 * 1024 * 1024) throw const FormatException('Invalid image');
    final dir = await getTemporaryDirectory();
    return await File('${dir.path}/glow43_ai_${DateTime.now().microsecondsSinceEpoch}.png').writeAsBytes(bytes);
  } finally { client.close(); }
}
