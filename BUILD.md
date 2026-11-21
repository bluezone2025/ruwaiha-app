# تطبيق رويحه (Flutter)

تطبيق منفصل لمتجر رويحه، بيشتغل على iPhone وAndroid. بياخد المنتجات والأقسام والسلة والطلبات من نفس سيرفر الموقع (`https://ruwaihakw.com/api`)، فأي تعديل من لوحة التحكم بيظهر في التطبيق على طول. الموقع نفسه ما اتغيرش فيه أي حاجة.

## الشاشات
- الرئيسية: البنرات اللي في لوحة التحكم، الأقسام، المنتجات الجديدة، العروض، وزرار «عرض كل المنتجات».
- الأقسام، ومنتجات كل قسم مع ترتيب حسب السعر.
- صفحة المنتج: الصور، السعر والخصم، المخزون، الألوان، الكمية، الوصف وملاحظات العطر، ومنتجات مشابهة.
- البحث.
- السلة: تكبير وتصغير الكمية والحذف.
- إتمام الطلب: البيانات، المحافظة والمنطقة، طريقة التوصيل، الكوبون، والدفع عند الاستلام. الدفع الإلكتروني متجهز في التطبيق، بس مقفول (`onlinePayment` في `lib/config.dart`) لحد ما يتعمل على السيرفر عنوان بيرجّع لينك الدفع.
- تسجيل الدخول وإنشاء حساب (بنفس حسابات الموقع)، ونسيت كلمة المرور بتفتح صفحة الموقع.
- حسابي: طلباتي وتفاصيل كل طلب، المفضلة، اللغة (عربي/إنجليزي)، الصفحات، واتساب.
- حذف الحساب من جوه التطبيق (أبل بتطلبه).

## الطريقة 1: على Codemagic (من غير ماك)
1. ارفع الفولدر ده على GitHub في ريبو خاص (private).
2. ادخل codemagic.io بحساب GitHub واختار الريبو.
3. **أبل:** من App Store Connect اعمل التطبيق بالـ Bundle ID ده: `com.ruwaihakw.ruwaiha`.
   وبعدين من Users and Access ← Integrations ← App Store Connect API اعمل مفتاح (Admin أو App Manager)، وحمّل ملف ‎.p8.
   في Codemagic: Teams ← Integrations ← Developer Portal، حط المفتاح وسمّيه `ruwaiha_asc`.
4. **أندرويد:** اعمل مفتاح التوقيع (keystore) مرة واحدة على أي جهاز فيه Java:
   `keytool -genkey -v -keystore ruwaiha.jks -keyalg RSA -keysize 2048 -validity 10000 -alias ruwaiha`
   (الباسورد بتاعك إنت، احفظه هو والملف كويس، من غيرهم مش هتقدر تحدّث التطبيق بعد كده).
   في Codemagic: Code signing identities ← Android keystores، ارفع الملف وسمّيه `ruwaiha_keystore`.
5. **جوجل بلاي (اختياري للرفع التلقائي):** حط ملف حساب الخدمة (JSON) في Environment variables داخل جروب اسمه `google_play` باسم `GCLOUD_SERVICE_ACCOUNT_CREDENTIALS`.
   أول نسخة على جوجل بلاي لازم ترفعها بإيدك من Play Console (ملف ‎.aab من Artifacts).
6. شغّل workflow اسمه **Ruwaiha release**. هيطلع:
   - نسخة الآيفون على TestFlight.
   - ملف ‎.aab للأندرويد (وبيترفع على internal testing لو حطيت ملف جوجل).

## الطريقة 2: على ماك
```
bash tool/setup.sh          # مرة واحدة: بيعمل android/ و ios/ ويضبط الاسم والأيقونة والتوقيع
flutter run                 # تجربة على موبايل أو محاكي
flutter build ipa --release # نسخة الآيفون، وبعدها ارفعها من Xcode أو Transporter
flutter build appbundle --release   # نسخة الأندرويد
```
توقيع الأندرويد على الماك: اعمل ملف `android/key.properties` فيه:
```
storeFile=/المسار/ruwaiha.jks
storePassword=...
keyAlias=ruwaiha
keyPassword=...
```

## الأيقونة
حط أيقونة مربعة 1024×1024 بصيغة PNG، من غير شفافية، في `assets/icon/app_icon.png` قبل ما ترفع على المتاجر. لو مش موجودة، السكريبت بياخد أيقونة الموقع الصغيرة مؤقتًا.

## قبل الرفع على أبل
- في App Store Connect: لينك سياسة الخصوصية: `https://ruwaihakw.com` (صفحة الخصوصية في الموقع).
- حط حساب تجربة (إيميل وباسورد لعميل تجريبي) في خانة App Review عشان المراجع يجرب تسجيل الدخول.
- صور الشاشات: من محاكي iPhone 6.7 و6.5 بوصة.
