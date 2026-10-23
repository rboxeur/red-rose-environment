## PERKENALAN

Wine adalah program yang memberi kemampuan untuk menjalankan program
Microsoft Windows (termasuk executable DOS, Windows 3.x, Win32 dan 
Win64) ke Unix. Terdiri atas pemuat program yang memuat dan menjalankan
berkas biner Windwos dan sebuah pustaka (bernama Winelib) yang 
mengimplementasikan panggilan API Windows ke fungsi yang sebanding di
Unix, X11 atau Mac.  Pustaka ini juga memungkinkan porting kode Windows
menjadi executable Unix native.

Wine adalah perangkat lunak bebas, dirilis dibawah GNU LGPL; silahkan
melihat berkas LICENSE untuk rinciannya.


## MULAI CEPAT

Dari direktori teratas berkas sumber Wine (yang mengandung berkas ini),
jalankan:

```
./configure
make
```

Kemudian antara menginstal Wine:
```
make install
```

Atau menjalankan wine langsung dari direktori build:
```
./wine notepad
```

Jalankan program dengan `wine program`. Untuk informasi lebih lanjut
dan pemecahan masalah, baca sisa berkas ini, halaman man Wine, dan
situs https://www.winehq.org yang sangat kaya akan informasi.


## PERSYARATAN

Untuk menjalankan Wine, anda harus setidaknya memiliki salah satu dari:
- Linux versi 2.6.22 atau yang lebih baru
- FreeBSD 12.4 atau yang lebih baru
- Solaris x86 9 atau yang lebih baru
- NetBSD-current
- macOS 10.15 atau yang lebih baru

Wine memerlukan dukungan pada level thread agar bisa berjalan, yang 
hanya sistem operasi yang disebutkan diatas yang mendukung, sistem
operasi lain yang juga mendukung thread di kernel juga mungkin akan
didukung di masa mendatang.

**info FreeBSD**:
  Baca https://wiki.freebsd.org/Wine untuk informasi lebih lanjut.

**Solaris info**:
  Anda kemungkinan besar akan perlu untuk mem-build Wine dengan toolchain
  GNU (gcc, gas, dll.). Peringatan, memasang gas *tidak* menjamin bahwa
  ia akan digunakan oleh gcc. Me-rekompilasi gcc setelah memasang gas
  atau membuat symlink ke cc, as dan ld ke peralatan gnu pernah dinyatakan
  diperlukan.

**info NetBSD**:
  Pastikan anda memiliki opsi USER_LDT, SYSVSHM, SYSVSEM, dan SYSVMSG
  yang aktif dalam kernel anda.

**info macOS**:
  Anda memerlukan Xcode/Xcode Command Line Tools atau Apple cctools

**Sistem berkas yang didukung**:
  Wine seharusnya bisa berjalan di semua jenis sistem berkas. Beberapa
  masalah kompatibilitas juga sudah dilaporkan jika menggunakan berkas
  yang diakses lewat Samba. Dan juga, NTFS tidak menyediakan semua
  fitur sistem berkas yang diperlukan oleh beberapa aplikasi. 
  Disarankan untuk menggunakan sistem berkas yang native di Unix.

**Persyaratan dasar**:
  Anda harus memiliki berkas-berkas include untuk development X11
  yang terpasang (dinamakan xorg-dev di Debian, dan libX11-devel di Red
  Hat ). Tentu saja anda juga akan memerlukan make (kemungkinan besar
  GNU make). Anda juga akan perlu flex versi 2.5.33 atau lebih baru 
  dan bison.

**Pustaka dukungan opsional**:
  Configure akan menampilkan himbauan jika pustaka opsional tidak 
  ditemukan di sistem anda. Lihat 
  https://gitlab.winehq.org/wine/wine/-/wikis/Building-Wine untuk 
  petunjuk ke package apa saja yang harus anda install. Pada platform
  64-bit, anda juga harus memastikan bahwa versi 32-bit untuk 
  pustaka-pustaka ini juga terpasang.

  
## MENGKOMPILASI

Untuk mem-build Wine, jalankan:

```
./configure
make
```

Ini akan mem-build si program "wine" dan banyak biner/pustaka dukungan 
lain. Program "wine" akan memuat dan menjalankan executable Windows.
Pustakan "libwine" ("winelib") bisa dipakai untuk mengkompilasi dan
menghubungkan kode sumber Windows dibawah Unix.

Untuk melihat opsi konfigurasi untuk kompilasi, panggil `./configure --help`.

Untuk info lebih, lihat https://gitlab.winehq.org/wine/wine/-/wikis/Building-Wine


## PERSIAPAN

Sekali wine di build dengan benar, anda bisa memanggil `make install`;
ini akan menginstal executable wine beserta pustaka-pustaka, halaman
man Wine, dan berkas lain yang diperlukan.

Jangan lupa untuk meng-uninstall instalasi Wine sebelumnya yang bisa
saja bertentangan terlebih dahulu. Coba antara `dpkg -r wine` atau 
`rpm -e wine` atau `make uninstall` sebelum menginstal.

Begitu terinstal, anda dapat menjalankan alat konfigurasi `winecfg`.
Lihat area dukungan di https://www.winehq.org/ untuk petunjuk konfigurasi


## MENJALANKAN PROGRAM

Ketika memanggil Wine, anda bisa memberikan keseluruhan jalur ke 
executable, atau hanya nama berkasnya saja.

Sebagai contoh, untuk membuka notepad:

```
wine notepad            (menggunakan jalur cari yang di atur
wine notepad.exe         dalam registry untuk mencari berkas)

wine c:\\windows\\notepad.exe      (menggunakan sintaks nama berkas DOS)

wine ~/.wine/drive_c/windows/notepad.exe  (menggunakan sintaks nama berkas Unix)

wine notepad.exe readme.txt          (menjalankan program dengan parameter)
```

Wine tidak sempurna, beberapa program mungkin crash. Jika itu terjadi maka
anda akan mendapatkan catatan crash yang anda harus sertakan ke laporan
anda ketika melaporkan sebuah bug.


## MENDAPATKAN INFORMASI LEBIH

- **WWW**: Cukup banyak informasi tentang Wine tersedia di WineHQ di 
	https://www.winehq.org/ : berbagai Panduan Wine, database aplikasi, tracking
	bug. Mungkin dari sini adalah titik terbaik untuk memulai.

- **FAQ**: Pertanyaan yang sering ditanyakan tentang Wine tersedia di
	   https://gitlab.winehq.org/wine/wine/-/wikis/FAQ

- **Wiki**: The Wine Wiki berada di https://gitlab.winehq.org/wine/wine/-/wikis/

- **Gitlab**: Pengembangan Wine diselenggarakan di https://gitlab.winehq.org

- **Mailing lists**:
	Ada beberapa mailing list untuk pengguna dan pengembang Wine; lihat
	https://gitlab.winehq.org/wine/wine/-/wikis/Forums untuk informasi
	lebih.

- **Bugs**: Laporkan bug ke Bugzilla Wine di https://bugs.winehq.org
	Silahkan cari di database bugzilla ini untuk mengecek apakah masalah
	anda sudah diketahui atau sudah diseleseikan sebelum membuat laporan baru

- **IRC**: Bantuan daring tersedia di kanal `#WineHQ` di irc.libera.chat.
