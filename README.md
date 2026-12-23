<div align="center">

<img src="assets/mod_menu_icon.png" alt="InstaPlus Icon" width="120" style="border-radius:25px"/>

# InstaPlus

**The Ultimate Instagram Power-Up Tweak for iOS**

![iOS](https://img.shields.io/badge/iOS-15.0%2B-blue?style=for-the-badge&logo=apple)
![InstaPlus](https://img.shields.io/badge/InstaPlus-1.0.2--2-blue?style=for-the-badge)
![Instagram](https://img.shields.io/badge/Instagram-v458.0.0-E4405F?style=for-the-badge&logo=instagram)
![License](https://img.shields.io/badge/License-Custom_BY--NC-orange?style=for-the-badge)

*Transform your Instagram experience with real-time AI voice conversion, ultimate privacy controls, and power-user features.*

---

[🇬🇧 English](#-english) • [🇹🇷 Türkçe](#-türkçe)

</div>

---

<details open>
<summary>🇬🇧 <b>English</b></summary>

## 🌟 Key Features

> [!TIP]
> **How to open the Mod Menu:** After launching Instagram, look for the floating **✦** (Sparkle) button on your screen. Tap it anytime to open the InstaPlus Mod Menu!

<p align="center">
  <img src="assets/mod_menu_en.jpeg" alt="InstaPlus Mod Menu" width="300" style="border-radius:15px"/>
</p>

### 🎙️ AI Voice & Audio Engine
* **Real-time AI Voice Changer (RVC):** Morph your voice in Direct Messages using Retrieval-based Voice Conversion models directly embedded into Instagram's native audio engine. *(Requires **w-okada/voice-changer** as the backend server).*
* **Gallery Audio Injector:** Send any pre-recorded audio file as a live, authentic voice note in DMs.

### 📸 Media & Gallery Tools
* **Internal Gallery Pro:** 
  * Swipe-to-select and "Select All" functionality with native iOS UI.
  * Dedicated built-in media viewer with quick export and delete actions.
  * Blazing fast scrolling with background thumbnail generation.
* **Smart Story Downloader:** Download stories seamlessly with accurate username detection and precise photo/video extraction.
* **Gallery to Instant Snaps:** Send photos/videos from your camera roll as freshly captured "Instant" snaps.
* **One-Tap Media Downloader:** Save Posts, Reels, Stories, IGTV, and DM Media (Photos/Videos) directly to your Photos app or internal gallery via a custom download button.

### 🎥 Advanced Calling & Camera (New)
* **Live RVC in Calls:** Transform your voice in real-time during audio and video calls.
* **Fake Camera:** Spoof your live camera feed during video calls or story capturing with pre-recorded videos from your gallery.

### 🔋 Ultimate Battery Optimization (New)
* **Extreme Power Saver Engine:** In tests, battery drain dropped from **15% per hour to a remarkable 6% per hour**, marking a massive **150% improvement** (2.5x more efficient) in battery life!
* **ProMotion 60 FPS Cap:** Forces a maximum frame rate of 60 FPS on 120Hz ProMotion displays.
* **True OLED Dark Mode:** Replaces Meta's dark gray UI elements with #000000 True Black for maximum battery savings on OLED screens.
* **Aggressive Memory Purge:** Drastically reduces memory consumption by forcibly purging image caches from RAM when navigating tabs.
* **Telemetry & Background Task Blocker:** Prevents Instagram from executing unnecessary background tasks and blocks telemetry data collection.
* **Camera Quick-Sleep:** Automatically kills background camera instances immediately when you leave the story/camera views.
* **Location Services & Shimmer Blocker:** Stops GPS pings and disables heavy UI loading animations.

### 👻 Privacy & Customization
* **Ultimate Ghost Mode:**
  * Read DMs without triggering "Seen" receipts.
  * Watch Stories 100% anonymously.
  * Suppress "Typing..." indicators.
* **100% Ad-Free Feed:** Block sponsored posts and story ads effortlessly.
* **Meta Analytics Blocker:** Completely blocks Meta's internal telemetry and analytics trackers from collecting your usage data.
* **Action Confirmation Shields:** Prevents accidental interactions by adding confirmation dialogs for liking posts/reels (double-tap and heart button), following users, and initiating audio/video calls in DMs.
* **Native Mod Menu:** Tweak settings, control background noise reduction, and select RVC models directly within Instagram's original Settings.

---

## 📝 Changelog

### [v1.0.2-2](https://github.com/eYushaa/InstaPlus/releases/tag/1.0.2-2)
* Updated playback, voice messages, call confirmations and privacy controls for Instagram 458.0.0.
* Improved video quality selection for Reels, Stories and DMs, along with media selection in mixed carousels.
* Moved photo downloads off the main thread and added video validation before saving.

The ARM64 build passed static checks. On-device testing is still pending, including deleted-message retention and Story ad filtering.

### v1.0.2-1
* **Live RVC & Fake Camera:** Added real-time voice conversion for calls and live camera spoofing with gallery videos.
* **Ultimate Battery Optimization Engine:** Introduced an aggressive battery saving module featuring a 60 FPS Cap, True OLED Black, Camera Quick-Sleep, Background Task Blocker, and Aggressive Memory Purging. Reduces battery usage from 15%/hour down to 6%/hour (150% efficiency boost).
* **Meta Analytics Blocker:** Added strict blocking of Meta's telemetry and analytics trackers.
* **Optimization Mod Menu:** Added a dedicated settings screen with toggles for 10+ new optimization features.

### v1.0.2
* **Full English Localization:** 
  * The Mod Menu is now fully localized.
  * Added an elegant language picker inside the Settings row to seamlessly toggle between English and Turkish.
* **Bug Fixes:**
  * Fixed several bugs related to double-tap like confirmation and follow confirmation.

### v1.0.1
* **Massive Gallery UI Overhaul:**
  * Implemented swipe-to-select and "Select All" functionalities.
  * Added a dedicated SingleMediaViewController with a bottom toolbar for viewing, deleting, and exporting single items natively.
  * Solved scrolling performance issues by moving video thumbnail generation to a background thread.
  * Replaced custom UI elements with native iOS SF Symbols for a premium look and feel.
* **Bug Fixes:**
  * **Media Downloader Overhaul:** Resolved core issues in the `MediaExtractor` engine where stories were incorrectly saved as photos, wrong usernames were assigned from the feed, and duplicate images were saved from DMs. You can now comfortably download Posts, Reels, Stories, and DM photos/videos in the highest possible quality without any issues.

---

## 🚀 Installation Guide

> [!IMPORTANT]
> Make sure to follow step 3 carefully to avoid sideload detection!

1. Download the latest `.dylib` easily from the [Latest Release](https://github.com/eYushaa/InstaPlus/releases/latest) page.
2. Inject the `.dylib` into a decrypted Instagram `.ipa` using **Sideloadly**.
3. **Crucial:** Enable **Sideload Spoofer** in Sideloadly's advanced settings before installation.

---

## 🔮 Roadmap & Upcoming Features

### v1.0.3 (Upcoming)
- [x] **Bug Fixes & Performance:** Continuous improvements for a seamless user experience.
- [ ] **Language Support Expansion:** Adding support for more languages beyond Turkish and English.
- [ ] **"Follows You" Badge:** Quickly see if a user follows you directly on their profile.
- [ ] **Auto-Scroll Reels:** Automatically swipe to the next Reel when the current one finishes.
- [ ] **Hide Online Status:** Appear offline while still being able to see when others are active.
- [ ] **Non-Followers Tracker:** A dedicated section in your Following list to see who doesn't follow you back, with an auto-unfollow capability.
- [ ] **Text & Comment Copier:** Easily select and copy text from post captions and comments.
- [ ] **Smart Ghost Mode:** If you send a message, all previous messages from that user will automatically be marked as "Seen".

### v1.0.2
- [x] **Full Localization:** English UI translation for the embedded Mod Menu.
- [x] **Bug Fixes:** Feed double-tap liking and follow features were activated, follow confirmation dialog was added.

### v1.0.1
- [x] **Dedicated RVC-Server:** A custom lightweight [RVC-Server](https://github.com/eYushaa/RVC-FK) backend.
- [x] **Stability Boost:** Performance tweaks for Ghost Mode and Media Downloader.
- [x] **Media Downloader Bug Fixes:** Resolved extraction (wrong username/format) and duplication bugs, allowing seamless high-quality downloads for Posts, Reels, Stories, and DMs.

</details>

---

<details>
<summary>🇹🇷 <b>Türkçe</b></summary>

## 🌟 Öne Çıkan Özellikler

> [!TIP]
> **Mod Menüyü Nasıl Açarım?:** Uygulamaya girdikten sonra ekranın köşesinde yer alan hareket ettirilebilir **✦** (Yıldız) butonuna dokunarak InstaPlus Mod Menüsüne istediğiniz an ulaşabilirsiniz!

<p align="center">
  <img src="assets/mod_menu_tr.jpeg" alt="InstaPlus Mod Menüsü" width="300" style="border-radius:15px"/>
</p>

### 🎙️ Yapay Zeka Ses Teknolojisi
* **Canlı AI Ses Değiştirici (RVC):** DM sesli mesajlarında sesinizi RVC modelleriyle anında dönüştürün. Instagram'ın yerel ses motoruyla sıfır gecikmeli tam entegrasyon. *(Arka plan sunucusu olarak **w-okada/voice-changer** kullanılmasını gerektirir).*
* **Sahte Sesli Mesaj Gönderici:** Cihazınızdaki dilediğiniz ses dosyasını, o an canlı kaydedilmiş orijinal bir sesli mesaj gibi iletin.

### 📸 Medya & Galeri Araçları
* **Gelişmiş Dahili Galeri:**
  * Parmağınızı kaydırarak çoklu seçim yapma, "Tümünü Seç" ve orijinal Apple arayüzü.
  * Medyaları anında görüntülemek, film rulosuna aktarmak veya silmek için özel medya görüntüleyici.
  * Arka planda küçük resim yükleme teknolojisiyle sıfır kasma, akıcı kaydırma deneyimi.
* **Akıllı Hikaye İndirici:** Hikayeleri doğru kullanıcı adları ve orijinal formatlarıyla (fotoğraf/video ayrımıyla) kusursuzca indirin.
* **Galeriden Şipşak Fotoğraf:** Galerinizdeki medya dosyalarını sanki o saniye kameradan çekilmiş gibi "Şipşak" formatında gönderin.
* **Tek Dokunuşla Medya İndirici:** Gönderi, Reels, Hikayeler, IGTV ve DM Medyalarını (Fotoğraf/Video) özel indirme butonuyla doğrudan film rulosuna veya uygulamanın dahili galerisine kaydedin.

### 🎥 Gelişmiş Arama & Kamera (Yeni)
* **Aramalarda Canlı RVC:** Sesli ve görüntülü aramalarda sesinizi gerçek zamanlı olarak yapay zeka ile dönüştürün.
* **Sahte Kamera (Fake Camera):** Görüntülü aramalarda veya hikaye çekerken kameranızı manipüle ederek galerinizdeki videoları canlıymış gibi gösterin.

### 🔋 İleri Düzey Batarya Optimizasyonu (Yeni)
* **Ekstrem Güç Tasarruf Motoru:** Batarya performansı testlerinde 1 saatte **%15** harcayan Instagram, bu özellikler sayesinde 1 saatte yalnızca **%6** batarya harcayan hale geldi. Bu da performansta inanılmaz bir **%150'lik (2.5 kat) verimlilik artışı** demektir!
* **ProMotion 60 FPS Sınırı:** 120Hz ekranlarda Instagram'ı 60 FPS'e sabitleyerek ciddi güç tasarrufu sağlar.
* **OLED Gerçek Siyah Tema:** Meta'nın koyu gri arayüz renklerini tam siyah (#000000) yaparak OLED ekranlarda batarya tasarrufu sağlar.
* **Agresif Bellek (RAM) Temizleyici:** Sekmeler arası geçişte Instagram'ın gereksiz RAM kullanımını sıfırlayarak çökme ve şişmeleri engeller.
* **Telemetri ve Arka Plan Görev Engelleyici:** İstatistik/veri gönderme (telemetry) özelliklerini tamamen kapatır ve Instagram'ın gereksiz arka plan servislerini dondurur.
* **Kamera Hızlı Uyku Modu:** Kameradan çıktığınız an arkada açık kalan kamera oturumunu anında öldürür.
* **Konum Takibi (GPS) ve Animasyon Kapatıcı:** Arka planda GPS kullanımını yasaklar ve cihazı yoran görsel yükleme animasyonlarını devre dışı bırakır.

### 👻 Gizlilik & Özelleştirme
* **Gelişmiş Hayalet Modu (Ghost Mode):**
  * Okundu ("Görüldü") bilgisini gizleyin.
  * Hikayeleri izlerken tamamen anonim kalın.
  * "Yazıyor..." bildirimini engelleyin.
* **Sıfır Reklam Deneyimi:** Akış ve hikayelerdeki tüm sponsorlu içerikleri tamamen engelleyin.
* **Meta Analitik Engelleyici:** Meta'nın arka planda çalışan izleme ve telemetri servislerini tamamen engelleyerek kullanım verilerinizin toplanmasını durdurur.
* **Etkileşim Onay Kalkanı:** Yanlışlıkla etkileşime girmeyi önlemek için post/reels beğenilerinde (çift tıklama ve kalp butonu), kullanıcı takiplerinde ve DM'lerdeki sesli/görüntülü aramalarda çalışan özel onay uyarıları.
* **Gömülü Mod Menüsü:** RVC modellerini seçmek ve gürültü engelleyici ayarlarını yapmak için Instagram'ın orijinal Ayarlar menüsüne entegre arayüz.

---

## 📝 Güncelleme Geçmişi (Changelog)

### [v1.0.2-2](https://github.com/eYushaa/InstaPlus/releases/tag/1.0.2-2)
* Instagram 458.0.0 için oynatıcı, sesli mesaj, arama onayı ve gizlilik kontrolleri güncellendi.
* Reels, hikâye ve DM videolarında kalite seçimi iyileştirildi. Karma gönderilerde seçili medya daha doğru algılanıyor.
* Fotoğraf indirme arka plana taşındı. Videolar kaydedilmeden önce dosyada video kanalı olup olmadığı kontrol ediliyor.

ARM64 derlemesi statik kontrollerden geçti. Silinen mesajları saklama ve hikâye reklamlarını filtreleme dahil, özellikler henüz cihazda test edilmedi.

### v1.0.2-1
* **Canlı RVC & Sahte Kamera:** Sesli/görüntülü aramalar için gerçek zamanlı ses dönüştürme ve kamerada galeri videolarını oynatabilen Sahte Kamera (Fake Camera) özellikleri eklendi.
* **İleri Düzey Batarya Optimizasyon Motoru:** 60 FPS Sınırı, OLED Gerçek Siyah, Kamera Hızlı Uyku, Arka Plan Görev Engelleyici ve Agresif RAM Temizleyici barındıran ekstrem batarya modülü eklendi. Saatlik %15 olan batarya tüketimini %6'ya düşürür (%150 verimlilik artışı).
* **Meta Analitik Engelleyici:** Meta'nın telemetri ve izleme servislerini durduran engelleyici eklendi.
* **Optimizasyon Menüsü:** 10'dan fazla yeni batarya özelliği için özel bir ayarlar ekranı (Mod Menüye entegre) eklendi.

### v1.0.2
* **Tam İngilizce Dil Desteği:**
  * Mod Menüsü tamamen yerelleştirildi (İngilizce & Türkçe).
  * Ayarlar satırına İngilizce ve Türkçe arasında anında geçiş yapmanızı sağlayan şık bir dil seçici eklendi.
* **Hata Düzeltmeleri:**
  * Çift tıklama (double-tap) ile beğenme ve takip etme (follow) onay ekranlarıyla alakalı bazı buglar fixlendi.

### v1.0.1
* **Gelişmiş Galeri Arayüzü Güncellemesi:**
  * Parmağı kaydırarak çoklu seçim ve "Tümünü Seç" özellikleri eklendi.
  * Medyaları tekil olarak görüntülemek, silmek ve film rulosuna aktarmak için orijinal Apple tarzında araç çubuğuna sahip özel bir medya görüntüleyici eklendi.
  * Video küçük resimlerinin oluşturulması arka plana taşınarak kaydırma (scrolling) sırasında yaşanan kasma sorunu tamamen çözüldü.
  * Emoji tabanlı eski seçim ikonları yerini orijinal iOS ikonlarına bıraktı.
* **Hata Düzeltmeleri (Bug Fixes):**
  * **Media Downloader (Medya İndirici) İyileştirmeleri:** `MediaExtractor` motorunda hikaye videolarının fotoğraf olarak kaydedilmesi, yanlış kullanıcı adı çekilmesi ve DM'lerde aynı medyanın çift kaydedilmesi gibi kritik sorunlar tamamen giderildi. Artık postları, reels videolarını, hikayeleri (story) ve DM fotoğraf/videolarını en yüksek kalitede, kusursuz bir şekilde indirebilirsiniz.

---

## 🚀 Kurulum Adımları

> [!CAUTION]
> Uygulamanın sorunsuz çalışması için 3. adımı eksiksiz uyguladığınızdan emin olun!

1. En güncel `.dylib` dosyasını [En Son Sürüm (Latest Release)](https://github.com/eYushaa/InstaPlus/releases/latest) sayfasından kolayca indirin.
2. `.dylib` dosyasını şifresi çözülmüş (decrypted) bir Instagram `.ipa` dosyasına **Sideloadly** ile enjekte edin.
3. **Önemli:** Yükleme aşamasından önce Sideloadly gelişmiş ayarlarından **Sideload Spoofer** seçeneğini aktif edin.

---

## 🔮 Gelecek Güncellemeler (Roadmap)

### v1.0.3 (Yakında)
- [x] **Bug Fixes & Performance:** Genel hata düzeltmeleri ve hız aşırtmaları.
- [ ] **Dil Desteği Genişletmesi:** Farklı global diller için destek sağlanması.
- [ ] **"Seni Takip Ediyor" Rozeti:** Kullanıcıların profiline girdiğinizde sizi takip edip etmediğini gösteren yerel bir ibare.
- [ ] **Reelsleri Otomatik Geçme:** İzlenen Reels videosu bittiğinde otomatik olarak diğerine kaydırma özelliği.
- [ ] **Çevrimiçi Durumunu Gizleme:** Diğer kişilerin aktifliğini görebilirken, kendi çevrimiçi durumunuzu tamamen gizleme özelliği.
- [ ] **Geri Takip Etmeyenler Asistanı:** "Takip Edilenler" sekmesine özel bir bölüm ekleyerek sizi takip etmeyenleri topluca görme ve otomatik takipten çıkma (auto-unfollow) özelliği.
- [ ] **Yorum ve Açıklama Kopyalayıcı:** Post açıklamalarını (caption) ve yorumları seçip kolayca kopyalama özelliği.
- [ ] **Akıllı Hayalet Modu:** Hayalet modundayken karşı tarafa mesaj gönderdiğiniz an, o sohbetin önceki mesajlarına otomatik olarak "Görüldü" atılması.

### v1.0.2
- [x] **Tam Dil Desteği:** Mod Menüsü için İngilizce arayüz seçeneği eklendi.
- [x] **Hata Düzeltmeleri:** Akıştaki (Feed) çift tıklama (double-tap) ile beğenme ve takip etme özellikleri aktif edildi, takip etme uyarısı eklendi.

### v1.0.1
- [x] **Özel RVC Sunucusu:** Projeye özel [RVC-Server](https://github.com/eYushaa/RVC-FK) backendi (arka planı) eklenecektir.
- [x] **Kararlılık İyileştirmeleri:** Medya İndirici ve Hayalet Modu için performans düzenlemeleri.
- [x] **Media Downloader (İndirici) Hata Düzeltmeleri:** Yanlış kullanıcı adı çekilmesi, hikaye ve DM kaydetme sorunları çözülerek post, reels ve hikayeleri en yüksek kalitede indirme imkanı sağlandı.

</details>

---

<div align="center">
  <p>Crafted with ❤️ by <a href="https://github.com/eYushaa"><b>eYushaa</b></a></p>
</div>