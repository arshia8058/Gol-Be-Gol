# گل‌به‌گل ⚽ Gol-Be-Gol

اپلیکیشن فوتبالی اندروید با رابط **فارسی و انگلیسی** (RTL/LTR)، نتایج زنده، جدول لیگ‌ها، جزئیات مسابقه، ترکیب روی زمین، آمار، علاقه‌مندی‌ها، ویجت خانگی و اعلان گل — بدون نیاز به ساخت حساب کاربری.

A Persian/English Android football app (Flutter) with live scores, league tables, match details, pitch lineups, stats, favorites, a home-screen widget and goal notifications — no account needed.

## معماری / Architecture

```
GOAL API  ──▶  Backend (Node.js on Cloudflare Workers, cache + quota guard)  ──▶  Flutter app
               (deployed backend URL, kept out of docs)                       app/
```

- کلید GOAL API فقط به‌صورت Secret روی بک‌اند است (`GOAL_API_KEY`) و هرگز داخل اپ یا ریپو نیست.
- The GOAL API key lives only as a backend secret (`GOAL_API_KEY`); it is never in the app or repo.
- بک‌اند پاسخ‌ها را نرمال و کش می‌کند تا سهمیه پلن رایگان (۱٬۰۰۰ درخواست/روز) رعایت شود.
- The backend normalizes and caches responses to respect the free-plan quota (1,000 requests/day).
- حساب GOAL API طبق شرایط سرویس باید متعلق به فرد ۱۸ سال به بالا باشد.
- Per GOAL API terms, the account holder must be 18+.

## ساختار / Structure

| مسیر | توضیح |
|---|---|
| `app/` | اپ Flutter اندروید (فارسی/انگلیسی، تم روشن/تیره، تقویم شمسی/میلادی) |
| `backend/` | بک‌اند Node.js روی Cloudflare Workers + تست‌ها |
| `.github/workflows/build.yml` | تست بک‌اند + analyze/test فلاتر + ساخت APK و انتشار prerelease |

## قابلیت‌ها / Features (v2.0.0)

- خانه: مسابقات زنده، بازی‌های امروز، انتخاب تاریخ، فیلتر لیگ، مسابقات موردعلاقه، ابزارها
- طراحی Premium Dark: مشکی عمیق + سبز نئونی، کارت‌های گرد مدرن، انیمیشن نرم؛ تم روشن هم هست
- جزئیات مسابقه با تب‌ها: نمای کلی (رویداد + گزارش لحظه‌ای)، ترکیب روی زمین با امتیاز بازیکن، آمار، خط زمانی، رودررو، جدول لیگ (با فرم و منطقه‌بندی)
- صفحه بازیکن: عکس/آواتار، اطلاعات، تیم، آمار فصل و امتیاز، نمودار بازی‌به‌بازی فقط با داده واقعی، علاقه‌مندی و مقایسه
- صفحه تیم: سرمربی، بازیکنان با عکس و لمس به صفحه بازیکن، مسابقات، آمار، مقایسه تیم‌ها
- صفحه لیگ: جدول، بازی‌های گذشته/آینده، بهترین گلزنان (لمس به صفحه بازیکن)
- جستجوی هوشمند فارسی/انگلیسی: نرمال‌سازی حروف فارسی/عربی، ترجمه نام‌ها (آرسنال ← Arsenal)، تحمل غلط تایپی، پیشنهاد خودکار، جستجوهای اخیر و کش نتایج
- خبرها: فید خبر (منبع ESPN، متن انگلیسی) با فیلتر نقل‌وانتقالات و کش آفلاین
- فانتزی محلی: بودجه مجازی ۱۰۰، ترکیب ۱۱ نفره + کاپیتان، چیدمان، تعویض هفتگی محدود، امتیاز از رویدادهای واقعی بازی‌ها، تیم هفته و لیگ خصوصی محلی — بدون پول و بدون رقیب ساختگی
- ترکیب‌ساز: چیدمان‌های مختلف، انتخاب بازیکن از جستجو/علاقه‌مندی/نام دستی، ذخیره محلی و اشتراک تصویری
- مقایسه بازیکنان با نوارهای آمار واقعی
- پروفایل محلی: نام، رنگ آواتار، تیم و بازیکن محبوب (بدون حساب کاربری)
- به‌روزرسانی درون‌برنامه‌ای از GitHub Releases با بررسی SHA-256 قبل از نصب
- تنظیمات: زبان، تم، اعلان‌ها (گل/شروع/پایان/کارت قرمز)، منطقه زمانی، اندازه متن، تقویم شمسی/میلادی؛ لمس اعلان بازی را باز می‌کند
- ویجت اندروید، اشتراک‌گذاری نتیجه به‌صورت کارت تصویری، حالت بدون اسپویل
- Skeleton loading، حالت خالی/خطا، کش آفلاین، وضعیت اتصال و آخرین به‌روزرسانی

> نکته به‌روزرسانی: نسخه ۱٫۰٫۰ آپدیتر ندارد؛ برای رفتن به نسخه ۲ یک بار APK را دستی نصب کنید. از نسخه ۲ به بعد به‌روزرسانی داخل خود برنامه انجام می‌شود.
> Update note: v1.0.0 has no updater; install the v2 APK once manually. From v2 on, updates happen in-app.

## اعلان‌ها / Notifications

- اعلان محلی (گل/شروع/پایان/کارت قرمز) با بررسی دوره‌ای پس‌زمینه روی گوشی کار می‌کند؛ لمس اعلان صفحه بازی را باز می‌کند.
- پوش واقعی FCM آماده است اما نیازمند پروژه Firebase شماست: `google-services.json` را در `app/android/app/` بگذارید و دو خط پلاگین را طبق `app/NOTES.md` فعال کنید؛ سمت سرور هم سکرت‌های `FCM_SERVICE_ACCOUNT_JSON` و `WEBHOOK_SECRET` لازم‌اند (جزئیات در `backend/README.md`). هیچ‌کدام را در چت یا ریپو نفرستید.
- Local goal/kickoff/full-time/red-card notifications work via periodic background checks; tapping one opens the match. Real FCM push is implemented but needs your Firebase project: place `google-services.json` in `app/android/app/`, enable the plugin lines per `app/NOTES.md`, and set `FCM_SERVICE_ACCOUNT_JSON` + `WEBHOOK_SECRET` backend secrets (see `backend/README.md`). Never commit or chat-send them.

## زنده / Live updates

پلن رایگان GOAL API یک اتصال WebSocket می‌دهد؛ پیش‌فرض اپ پولینگ هوشمند از طریق کش بک‌اند است و سوکت زنده به‌صورت گزینه آزمایشی در تنظیمات هست.
The free plan allows one WebSocket connection; the app defaults to smart polling through the backend cache, with an experimental live-socket toggle in Settings.

## ساخت / Build

APK از GitHub Actions ساخته و در Releases منتشر می‌شود (نسخه آزمایشی با امضای دیباگ، برای تست روی گوشی).
The APK is built by GitHub Actions and published in Releases (test build, debug-signed).

محلی / Locally:

```bash
cd backend && node --test
cd app && flutter pub get && flutter analyze && flutter test
flutter build apk --release
```

## نکته حقوقی / Legal

نشان باشگاه‌ها متعلق به صاحبان آن‌هاست؛ اپ به‌صورت پیش‌فرض حروف اول نام تیم را نشان می‌دهد. این برنامه وابسته به هیچ لیگ یا باشگاهی نیست.
Club crests belong to their owners; the app shows team initials by default. This app is not affiliated with any league or club.
