import 'dart:convert';
import 'package:http/http.dart' as http;

class HintService {
  static const String baseUrl = 'http://localhost:3000/api';

  static Future<String> getHint(
    String question,
    String token,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/hints'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'question': question,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['hint'];
    } else {
      throw Exception('Erreur serveur: ${response.statusCode}');
    }
  }
}
