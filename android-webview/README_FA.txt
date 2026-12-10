حمله تاسی برای اندروید

این پروژه یک پوسته اندرویدی WebView برای اجرای آفلاین فایل HTML اصلی است.
فایل بازی بدون بازنویسی منطق یا تغییر محتوای آن در مسیر app/src/main/assets/index.html قرار دارد.
ذخیره‌سازی localStorage با DOM Storage فعال است.

ساخت خودکار APK:
1) به تب Actions مخزن بروید.
2) گردش کار Build Hamle Tasi Android APK را اجرا کنید.
3) پس از موفقیت، artifact با نام HamleTasi-Android-debug را دریافت کنید.
4) ZIP را استخراج کنید تا app-debug.apk به دست آید.

ساخت محلی:
1) پروژه را در Android Studio باز کنید.
2) Android SDK Platform 35 را نصب کنید.
3) از منوی Build گزینه Build APK(s) را انتخاب کنید.

شناسه برنامه: ir.alinoori.hamletasi
حداقل اندروید: Android 6.0 (API 23)

فایل HTML اصلی در ریشه مخزن نیز نگهداری می‌شود و workflow آن را هنگام ساخت عیناً در assets کپی می‌کند.
