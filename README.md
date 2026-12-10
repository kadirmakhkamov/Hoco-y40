# Soatim — Hoco Y40 uchun shaxsiy iPhone ilovasi

FitCloudPro o'rniga ishlatiladigan, faqat o'zingiz uchun yozilgan ilova. Soat bilan
ishlab chiqaruvchining rasmiy **FitCloudKit SDK** (MIT litsenziyasi) orqali gaplashadi.
Ma'lumotlar faqat iPhone'ingizda saqlanadi, hech qayerga yuborilmaydi.

## 1-bosqichda nimalar bor

| Bo'lim | Imkoniyatlar |
|---|---|
| Ulash | Qidirish, bog'lash, FitCloudPro'dan «majburan» o'tkazish, avtomatik qayta ulanish |
| Bugun | Qadamlar halqasi, masofa, kaloriya, puls, SpO2, bosim, uyqu, ob-havo, batareya |
| Tarix | 7/30 kunlik grafiklar: qadam, puls, SpO2, uyqu bosqichlari, mashg'ulotlar, stress, harorat |
| Soat | Bildirishnomalar (Telegram, WhatsApp, Instagram…), budilniklar, siferblatni almashtirish, harakatsizlik va suv eslatmalari, avtomatik o'lchov, yorqinlik/tebranish, bilakni ko'tarish, «Bezovta qilmaslik», vaqt formati, soat tili, qayta yuklash, zavod sozlamalari |
| iPhone | **Haqiqiy Dynamic Island** (batareya, qadam, puls, qidiruv, sinxronlash), telefonni soatdan topish, soatdan kamerani boshqarish, ob-havoni avtomatik yuborish |
| Profil | Bo'y/vazn/yosh, kunlik maqsad, CSV eksport, aloqa jurnali |

iOS 26 da ilova o'zi **Liquid Glass** ko'rinishida bo'ladi (Xcode 26 bilan yig'iladi), ichidagi belgilar —
Apple'ning SF Symbols to'plami.

## Kerakli narsalar

- iPhone (iOS 17 yoki yangi), Dynamic Island uchun iPhone 14 Pro yoki yangiroq
- Windows kompyuter va USB kabel
- Bepul Apple ID va bepul GitHub hisobi

## Ilovani yig'ish (Mac kerak emas)

Ilova GitHub'ning bulutdagi Mac kompyuterida yig'iladi. Ochiq (public) repozitoriyda bu bepul.

1. github.com da hisob oching va **yangi public repozitoriy** yarating (masalan `soatim`).
2. Shu papkadagi barcha fayllarni repozitoriyga yuklang (`.github` papkasi ham bo'lishi shart).
3. Repozitoriyda **Actions → «IPA yig'ish» → Run workflow** ni bosing.
4. 10–20 daqiqadan so'ng ish yashil bo'ladi. Pastdagi **Artifacts** bo'limidan `Soatim-ipa` ni yuklab oling
   va zip'ni oching — ichida `Soatim.ipa` bo'ladi.

Agar ish qizil bo'lsa, `build-log` faylini yuboring — xatoni tuzatamiz.

## iPhone'ga o'rnatish (Sideloadly, bepul Apple ID)

1. Windows'ga **iTunes** va **iCloud**'ni Apple saytidan o'rnating (Microsoft Store versiyasi ishlamaydi).
2. **Sideloadly**'ni sideloadly.io dan o'rnating.
3. iPhone'ni kabel bilan ulang, telefonda «Ishonish (Trust)» ni bosing.
4. Sideloadly'ga `Soatim.ipa` ni tashlang, Apple ID'ingizni kiriting va **Start** ni bosing.
5. iPhone'da: **Sozlamalar → Umumiy → VPN va qurilmalarni boshqarish** → Apple ID'ingiz → «Ishonish».
6. iPhone'da: **Sozlamalar → Maxfiylik va xavfsizlik → Developer Mode** ni yoqing (telefon qayta yuklanadi).

**Muhim:** bepul Apple ID bilan o'rnatilgan ilova **7 kun** ishlaydi. Har hafta Sideloadly orqali
qayta o'rnating (ma'lumotlar saqlanib qoladi) yoki Sideloadly'dagi avtomatik yangilashni yoqing.
Yiliga 99 USD lik Apple Developer obunasi bo'lsa, bu muddat 1 yilga uzayadi.

Agar Sideloadly kengaytma (Dynamic Island) tufayli xato bersa, uning «Advanced options» bo'limida
«Remove app extensions» ni belgilang — ilova Dynamic Island'siz ishlayveradi.

## Soatni FitCloudPro'dan o'tkazish

1. FitCloudPro'da sevimli siferblatlaringizni o'rnatib oling va proshivkani yangilang
   (bu ikkisi faqat FitCloudPro serveri orqali ishlaydi).
2. FitCloudPro → Qurilma → **Ajratish (Unbind)**.
3. iPhone Sozlamalar → Bluetooth → soat yonidagi (i) → **Ushbu qurilmani unutish**.
4. Soatim'ni oching → **Qidirish** → soatni tanlang → soat ekranida ✓ ni bosing →
   iPhone'dagi Bluetooth juftlash so'roviga **Juftlash** deng.
5. Agar «Soat boshqa ilovaga bog'langan» chiqsa — **Majburan bog'lash** ni bosing.

Bildirishnomalar kelmasa: Sozlamalar → Bluetooth → soat (i) → «Tizim bildirishnomalarini ulashish» ni yoqing.

## Nima mumkin emas (halol ro'yxat)

- **Soatning o'z menyusi, belgilari va boshqaruv paneli** soat proshivkasida joylashgan. Uni ilova orqali
  o'zgartirib bo'lmaydi, proshivkani almashtirish esa soatni ishdan chiqarishi mumkin.
- Apple'ning iOS belgilarini soatga ko'chirish mumkin emas (Apple dizayni). O'rniga o'zimizning
  iOS uslubidagi siferblatlarni yasash mumkin — agar soat chipi maxsus siferblatni qo'llasa.
- FitCloudPro'ning siferblat do'koni (245 ta) va proshivka yangilanishlari ularning serverida —
  bizning ilovada bo'lmaydi.
- Soatning o'zidagi «Dynamic Island» sozlamasi uchun ochiq SDK'da buyruq yo'q.
- Puls, SpO2 va bosim — tibbiy o'lchov emas.

## Keyingi bosqich

Ilova ishga tushgach: **Soat → Qurilma ma'lumoti → Hisobotni ulashish** ni bosib, hisobotni yuboring.
Unda soat chipi va qo'llaydigan barcha funksiyalar ko'rinadi. Shunga qarab qo'shamiz:
o'z rasmingizdan siferblat, Apple Health bilan sinxronlash, kontaktlar, ayollar salomatligi,
mashg'ulotlar xaritasi va boshqalar.

## Loyiha tuzilishi

```
project.yml                 XcodeGen tavsifi (Xcode loyihasi CI'da yaratiladi)
scripts/fetch-sdk.sh        FitCloudKit SDK'ni yuklab oladi (qat'iy versiya)
.github/workflows/          GitHub Actions: imzosiz .ipa yig'ish
Soatim/Bridge/              Objective-C ko'prik — SDK bilan barcha aloqa shu yerda
Soatim/Core/                Holat, ma'lumotlar ombori, ob-havo, Dynamic Island
Soatim/Views/               SwiftUI ekranlari
SoatimWidget/               Dynamic Island / qulflangan ekran kengaytmasi
Shared/                     Ilova va kengaytma uchun umumiy turlar
```

## Litsenziyalar

FitCloudKit — Copyright (c) 2017 pcjbird, MIT License
(https://github.com/htangsmart/FitCloudPro-SDK-iOS). Ob-havo — Open-Meteo (bepul, kalitsiz).
