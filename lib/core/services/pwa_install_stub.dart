/// Di luar web tidak ada prompt instalasi browser.
bool get canInstall => false;

void initPwaInstall() {}

Future<bool> promptInstall() async => false;
