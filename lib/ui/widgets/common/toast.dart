import 'package:flutter/material.dart';

extension ToastExtension on BuildContext {
  void showToast(String message, {bool isError = false, bool isInfo = false}) {
    ScaffoldMessenger.of(this).showSnackBar(SnackBar(
      content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
      backgroundColor: isError ? Colors.redAccent : (isInfo ? Colors.orangeAccent : Colors.green),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      width: 350,
      duration: const Duration(seconds: 3),
    ));
  }
}
