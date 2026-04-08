import 'dart:io'; void main() { final dir = Directory('/dev'); final entities = dir.listSync(); for(var e in entities){ if (e.path.contains('cu.usbmodem')) print(e.path); } }
