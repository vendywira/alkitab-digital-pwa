# Alkitab PWA Mockup — Workflow Document

Dokumen ini menjelaskan alur kerja lengkap membuat mockup Alkitab PWA menggunakan FigCraft Desktop mode Attach + OpenCode (MCP) di macOS.

## Prasyarat

Sebelum mulai, pastikan FigCraft Desktop versi Mac sudah terinstall (bukan web editor), `figcraft-cli` tersedia dalam paket desktop, OpenCode sudah terinstall dan berjalan, dan kamu mengetahui absolute path ke `figcraft-cli`. Cek path CLI dengan salah satu perintah berikut: `ls ~/Downloads/figcraft-cli*/figcraft-cli` jika dari download zip, `ls ~/figcraft/target/release/figcraft-cli` jika dari source build, atau `which figcraft-cli` jika terinstall via brew. Catat path absolutnya, contoh `/Users/namamu/Downloads/figcraft-cli-0.7.0/figcraft-cli`.

## Arsitektur

Alur kerja menggunakan tiga komponen: OpenCode sebagai agent, `figcraft-cli` sebagai jembatan MCP, dan FigCraft Desktop sebagai kanvas live. OpenCode terhubung ke `figcraft-cli` lewat stdio MCP, lalu `figcraft-cli` terhubung ke FigCraft Desktop lewat loopback di port kontrol 7979. FigCraft Desktop dibuka dengan `--control 7979` untuk membuka channel kontrol, OpenCode menjalankan `figcraft-cli mcp --attach 7979` untuk terhubung ke channel tersebut, AI mengirim perintah desain lewat MCP, FigCraft merespons dan menggambar langsung di kanvas, dan kamu melihat perubahan secara live di jendela FigCraft.

## Langkah 1: Jalankan FigCraft dengan Control Channel

Buka Terminal dan jalankan `open -n /Applications/FigCraft.app --args --control 7979`. Jika `open --args` tidak meneruskan argumen di versi macOS kamu, jalankan binary langsung dengan `/Applications/FigCraft.app/Contents/MacOS/figcraft --control 7979`. Jika muncul error `timed out waiting for the UI`, buat wrapper script sementara dengan perintah `cat > /tmp/figcraft-wrapper.sh << 'EOF'` lalu isi `#!/bin/bash` dan `exec /Applications/FigCraft.app/Contents/MacOS/figcraft --control 7979` dan `EOF`, kemudian jalankan `chmod +x /tmp/figcraft-wrapper.sh` dan `/tmp/figcraft-wrapper.sh`. Jika berhasil, jendela FigCraft terbuka dan siap menerima perintah di port 7979. Verifikasi port terbuka dengan `lsof -i :7979`, harusnya muncul proses FigCraft.

## Langkah 2: Konfigurasi MCP di OpenCode

OpenCode menggunakan format konfigurasi sendiri, bukan `.mcp.json` Claude. Edit file config OpenCode di lokasi global `~/.config/opencode/opencode.json` atau project-level `.opencode/opencode.json` di root proyek. Tambahkan blok `mcp` dengan nama `figcraft-app`, `type` bernilai `local`, `command` berupa array yang berisi path absolut ke `figcraft-cli`, argumen `mcp`, dan argumen `--attach 7979`, serta `enabled` bernilai `true`. Contoh isi config: `{"mcp": {"figcraft-app": {"type": "local", "command": ["/Users/namamu/Downloads/figcraft-cli-0.7.0/figcraft-cli", "mcp", "--attach", "7979"], "enabled": true}}}`. Ganti path contoh dengan path absolut yang kamu catat di Langkah 1. Pastikan `type` harus `local` bukan `stdio`, `command` berupa array bukan string, path harus absolut mulai dari `/`, dan flag `--attach 7979` wajib ada agar mode live attach aktif.

## Langkah 3: Restart OpenCode

Setelah mengubah config, tutup dan buka kembali OpenCode agar config terbaca. Verifikasi MCP terdaftar dengan `opencode mcp list`, harusnya muncul `figcraft-app` dengan status enabled.

## Langkah 4: Verifikasi Koneksi

Di sesi OpenCode, minta agent untuk menjalankan tool FigCraft dengan prompt `Gunakan figcraft-app untuk inspect_document dan laporkan dokumen yang sedang terbuka.` Jika berhasil, agent akan mengembalikan struktur dokumen FigCraft yang sedang terbuka seperti nama frame dan jumlah layer. Jika gagal, cek bagian Troubleshooting di bawah.

## Langkah 5: Mulai Desain

Setelah verifikasi berhasil, berikan prompt desain ke OpenCode. Prompt pertama untuk membuat frame utama: `Gunakan figcraft-app untuk membuat frame "Alkitab PWA Mockup" ukuran 390×844 dengan auto layout vertical gap 0, fill #f5f5f5, clip content true. Di dalamnya buat 3 child frame: "Top App Bar" height 56 fill #1a237e width fill, "Verse List" height fill layout vertical gap 0, "Bottom Tab Bar" height 80 fill #ffffff width fill. Setelah selesai, jalankan inspect_document dan laporkan struktur yang berhasil dibuat.` Prompt kedua untuk mengisi komponen: `Lanjutkan mockup Alkitab PWA. Isi ketiga komponen yang sudah ada. Top App Bar: tambahkan text "Kejadian 1" color #ffffff font size 18 bold, posisi center vertical left padding 16. Verse List: buat 5 item ayat, setiap item layout horizontal gap 12 padding (12,16,12,16) width fill, child 1 circle 28×28 fill #ffb300 corner radius 14 text nomor 1-5 putih bold 12px, child 2 text ayat 2 baris lorem ipsum Indonesia width fill font 14 color #212121, divider 1px color #e0e0e0. Bottom Tab Bar: layout horizontal spaceEvenly padding (8,0,8,0), 4 tab item layout vertical gap 4 align center, "PL" 12px #ffb300 active, "PB" 12px #9e9e9e, "Search" 12px #9e9e9e, "Settings" 12px #9e9e9e. Setelah selesai, ambil screenshot frame dan laporkan hasilnya.` Lihat `docs/design.md` untuk spesifikasi lengkap dan `prompts/` untuk prompt siap pakai.

## Troubleshooting

Jika muncul `timed out waiting for the UI`, pastikan FigCraft benar-benar terbuka dan visible tidak minimize, di Mac coba jalankan via `open -n` atau wrapper script. Jika agent tidak bisa connect, cek path `figcraft-cli` di config OpenCode sudah absolute dan executable dengan `chmod +x`. Jika perubahan tidak muncul, pastikan flag `--attach 7979` ada di args command. Jika port 7979 sudah dipakai, ganti port di kedua sisi yaitu FigCraft `--control 7979` dan OpenCode config `--attach 7979`. Jika OpenCode tidak mengenali MCP, restart OpenCode setelah mengubah config dan cek `opencode mcp list`. Jika MCP terdaftar tapi tool tidak muncul, pastikan `figcraft-cli` bisa dijalankan manual dengan `/path/to/figcraft-cli mcp --help`.

## Struktur Folder Proyek

Folder proyek `alkitab-pwa-mockup/` berisi `docs/` dengan `design.md` sebagai spesifikasi desain dan `workflow.md` sebagai file ini, `prompts/` dengan `01-create-frame.md` dan `02-build-components.md`, serta `reference/` dengan `index.html` sebagai shell PWA opsional, `manifest.json`, dan `sw.js`.

## Catatan Penting

MCP FigCraft memanipulasi layer desain bukan file HTML, mockup dibuat sebagai frame di FigCraft. Mode attach memerlukan FigCraft Desktop berjalan dengan `--control 7979`, tanpa ini MCP berjalan headless tanpa jendela visual. OpenCode config berbeda dari Claude, gunakan format `type: "local"` dengan `command` array. Tidak perlu menyimpan file FigCraft dulu, AI beroperasi pada dokumen yang sedang terbuka di jendela FigCraft saat ini. Jendela FigCraft harus tetap terbuka selama sesi desain, jika ditutup AI tidak bisa beroperasi.
