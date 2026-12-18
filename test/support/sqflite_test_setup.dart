import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void initializeSqfliteForTests() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
}
