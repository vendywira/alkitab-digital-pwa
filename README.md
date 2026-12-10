# Alkitab PWA

## Versioning

Versi aplikasi disimpan di `pubspec.yaml` (`version: x.y.z+build`).

- Naikkan patch otomatis: `./scripts/bump_version.sh`
- Set versi manual: `./scripts/bump_version.sh 2.1.0`
- Rilis web: `./release_web.sh` (otomatis bump patch) atau `./release_web.sh 2.1.0`

UI membaca versi dari package info, jadi tidak perlu mengubah teks versi manual.
