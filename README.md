# Lab Server (.NET) — Performance & Energy Efficiency

## تشغيل
1. حط صورك (`.jpg` أو `.jpeg` أو `.png`) في المجلدات `images/Tech/`، `images/Sports/`، `images/Music/`، `images/Food/`، `images/Travel/`، `images/Science/`. أسماء المجلدات حساسة لحالة الأحرف.
2. `dotnet run`  →  http://0.0.0.0:5080  (أول مرة بينزّل ImageSharp، محتاج إنترنت)

## هيكل المشروع
    Controllers/   ItemsController, ImagesController, LikesController, StatsController
    Services/      ItemService, ImageService (resize), StatsService
    Models/        Item, ItemsQuery, PagedResponse, LikeRequests, StatsSnapshot
    Data/          ItemSeeder (الـ 60 item)
    Middleware/    TrafficMeterMiddleware (عدّ البايتات), NaiveModeMiddleware, CountingStream
    images/        صورك الأصلية

## الـ endpoints
| | Naive | Optimized |
|---|---|---|
| القايمة | `GET /items?mode=naive` | `GET /items?offset=0&limit=10&fields=id,title,category` |
| الصور | `GET /images/{id}?size=400` | `GET /images/{id}?size=64` |
| Likes | `POST /likes` `{"itemId":1}` | `POST /likes/batch` `{"itemIds":[1,2,3,4,5]}` |

- `GET /stats` → `{requests, totalKB, imageKB, likesReceived}`
- `POST /reset` أو `GET /reset` → تصفير العدادات
- `GET /items` بيرجّع 10 عناصر افتراضيًا بالحقول `id,title,category`. نطاق `limit` من 1 إلى 100.
- `gzip=off` يعطّل الضغط، و`gzip=on` يسمح بالضغط حتى مع `mode=naive` لما العميل يبعت `Accept-Encoding: gzip` ونوع الرد يقبل الضغط. صور JPEG بتتبعَت بدون gzip.
- Android emulator: `http://10.0.2.2:5080` — وأندرويد 9+ محتاج `android:usesCleartextTraffic="true"`.
