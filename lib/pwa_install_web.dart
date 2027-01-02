import 'dart:js' as js;

bool get pwaInstallable {
  try {
    return js.context['mimiDeferredPrompt'] != null;
  } catch (_) {
    return false;
  }
}

void pwaTriggerInstall() {
  try {
    js.context.callMethod('mimiTriggerInstall');
  } catch (_) {}
}
