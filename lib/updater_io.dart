import 'dart:ffi' show Abi;

String apkNameFor() {
  final a = Abi.current();
  if (a == Abi.androidArm) return 'app-armeabi-v7a-release.apk';
  if (a == Abi.androidX64) return 'app-x86_64-release.apk';
  return 'app-arm64-v8a-release.apk';
}
