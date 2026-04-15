// ignore_for_file: avoid_print
import 'dart:io';

void main() {
  final result = Process.runSync('lpstat', ['-a']);
  print('lpstat: ${result.stdout}');
  
  final dir = Directory('/dev');
  final entities = dir.listSync();
  for (var entity in entities) {
    if (entity.path.contains('cu.usbmodem') || entity.path.contains('cu.usbserial') || entity.path.contains('cu.Niimbot')) {
      print('Serial Device: ${entity.path}');
    }
  }
}
