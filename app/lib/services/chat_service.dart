
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class ChatService {
  static const String baseUrl = 'http://localhost:3000/api';

  static Future<String> askChat(
    List<Map<String, String>> messages,
    String token,
  ) async {
    final response = await http.post(
      Uri.parse('$baseUrl/chat'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'messages': messages,
      }),
    );

    debugPrint('Chat status: ${response.statusCode}');
    debugPrint('Chat response: ${response.body}');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data['reply'];
    } else {
      throw Exception(
        'Erreur serveur: ${response.statusCode} - ${response.body}',
      );
    }
  }
}
