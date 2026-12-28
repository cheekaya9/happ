# HaLak

نظام متابعة الشحنات والمناديب. مشروع Supabase: `happ`.

## القاعدة
- الهيكل في `supabase/00_full_setup.sql` (يُشغَّل مرة واحدة على مشروع فارغ).
- دوال Edge في `supabase/functions/` (`device-poll` و`self-register` بدون verify_jwt).

## أول حساب مدير
1. من Supabase: Authentication ثم Users ثم Add user، بالبريد `رقم_الموبايل@halak.app` وكلمة مرور، مع Auto Confirm.
2. من SQL Editor (ضع رقمك):

```sql
update public.users set role = 'admin', approved = true, phone = '01XXXXXXXXX', username = 'المدير'
where email = '01XXXXXXXXX@halak.app';
```

## النشر
- الويب: Settings ثم Pages ثم فرع main.
- الأندرويد: أضف السرّين `KEYSTORE_BASE64` و`KEYSTORE_PASSWORD` ثم شغّل Build APK.
