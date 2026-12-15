# Streak: خطوات التشغيل

## 1) قاعدة البيانات والدخول (Supabase، مجاني)
1. ادخل supabase.com وسوّ مشروع جديد.
2. من Authentication > Sign In / Providers، تأكد إن Email مفعّل، وعطّل "Confirm email" لو ظهر.
3. من SQL Editor، شغّل `supabase.sql` مرة وحدة، بعد ما تكمل الخطوة 4 أدناه (الحسابات) لأن آخر جزء يربطها.
4. من Authentication > Users > Add user، سوّ حساب لكل شخص:
   - Email: `USERNAME@streak.local`
   - Password: الباسورد اللي تختاره
5. بعدها شغّل آخر جزء في `supabase.sql` (insert into profiles) عشان يربط الحسابات بالأسماء AN و AB.

## 2) ربط الموقع بالمشروع
من Project Settings > API انسخ Project URL و anon public key، وحطهم في أول `index.html` مكان `SUPABASE_URL` و `SUPABASE_ANON_KEY`.

## 3) التجربة محلياً
```
python3 -m http.server 8000
```
وافتح http://localhost:8000

## 4) التثبيت على الآيفون
1. افتح رابط الموقع من Safari.
2. زر المشاركة، ثم "إضافة إلى الشاشة الرئيسية".

## ملاحظات
- البن 4 أرقام يتخزن على الجهاز بس. "نسيت البن" يمسحه ويطلب تسويه من جديد.
- الباسورد يتحفظ عند Supabase Auth، ما يتحفظ بالملفات.
- التنبيه ✗ يشتغل والتطبيق مفتوح. إشعارات الخلفية على الآيفون تحتاج إعداد إضافي.
- الحد الأقصى 3 مهام. ما فيه حذف مهام حالياً.
