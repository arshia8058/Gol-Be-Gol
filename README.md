# گل‌به‌گل ⚽ Gol-Be-Gol

اپلیکیشن فوتبالی اندروید با رابط **فارسی و انگلیسی** (RTL/LTR)، نتایج زنده، جدول لیگ‌ها، جزئیات مسابقه، ترکیب روی زمین، آمار، علاقه‌مندی‌ها، ویجت خانگی و اعلان گل — بدون نیاز به ساخت حساب کاربری.

A Persian/English Android football app (Flutter) with live scores, league tables, match details, pitch lineups, stats, favorites, a home-screen widget and goal notifications — no account needed.

## معماری / Architecture

```
GOAL API  ──▶  Backend (Node.js on Cloudflare Workers, cache + quota guard)  ──▶  Flutter app
               golbegol-api.hsdoebc.workers.dev                                 app/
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

## قابلیت‌ها / Features

- خانه: مسابقات زنده، بازی‌های امروز، انتخاب تاریخ، فیلتر لیگ، مسابقات موردعلاقه
- جزئیات مسابقه: نتیجه و دقیقه، رویدادها، ترکیب روی زمین، آمار مقایسه‌ای، جدول لیگ، رودررو
- صفحه لیگ: جدول، بازی‌های گذشته/آینده، بهترین گلزنان
- صفحه تیم: اطلاعات، بازیکنان، مسابقات، آمار
- جست‌وجوی تیم، بازیکن و لیگ؛ علاقه‌مندی‌های محلی
- تنظیمات: زبان، تم، اعلان‌ها، منطقه زمانی، اندازه متن، تقویم شمسی/میلادی
- ویجت اندروید، اشتراک‌گذاری نتیجه به‌صورت کارت تصویری، حالت بدون اسپویل
- Skeleton loading، حالت خالی/خطا، کش آفلاین، وضعیت اتصال و آخرین به‌روزرسانی

## اعلان‌ها / Notifications

- اعلان محلی (گل/شروع/پایان) با بررسی دوره‌ای پس‌زمینه روی گوشی کار می‌کند.
- پوش واقعی FCM آماده است اما نیازمند پروژه Firebase شماست: `google-services.json` را در `app/android/app/` بگذارید و دو خط پلاگین را طبق `app/NOTES.md` فعال کنید؛ سمت سرور هم سکرت‌های `FCM_SERVICE_ACCOUNT_JSON` و `WEBHOOK_SECRET` لازم‌اند (جزئیات در `backend/README.md`). هیچ‌کدام را در چت یا ریپو نفرستید.
- Local goal/kickoff/full-time notifications work via periodic background checks. Real FCM push is implemented but needs your Firebase project: place `google-services.json` in `app/android/app/`, enable the plugin lines per `app/NOTES.md`, and set `FCM_SERVICE_ACCOUNT_JSON` + `WEBHOOK_SECRET` backend secrets (see `backend/README.md`). Never commit or chat-send them.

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
