import 'package:flutter/material.dart';

class RequestDetailPage extends StatelessWidget {
  final String id;
  const RequestDetailPage({super.key, required this.id});

  @override
  Widget build(BuildContext context) {
    // You can fetch by id here if needed.
    return Scaffold(
      appBar: AppBar(title: Text('Request $id')),
      body: const Center(child: Text('Request details go here')),
    );
  }
}
