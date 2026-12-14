# Week 12 Performance and Energy Efficiency Lab

A Flutter app and an ASP.NET Core server for the Week 12 *Performance and Energy Efficiency* lab. Slide 12 defines five optimizations on a list of 60 items. Slide 14 asks you to compare **Naive** and **Optimized** under the same viewing and liking scenario, record requests and response data, and identify which technique saved the most. The app provides both presets and lets you enable each optimization independently to measure its effect.

**Result from the controlled benchmark**. Optimized mode used **38.03 KB** compared with **580.35 KB** in Naive mode, a **93.4% reduction** in response data. Thumbnails saved the most data on their own. Batching likes saved the most requests on its own.

## Run locally in Chrome

You need Flutter stable meeting the version in [pubspec.yaml](pubspec.yaml), the .NET 8 SDK, and Chrome. Run each command from the indicated directory. Keep the server terminal open while using the app.

In terminal 1, from the repository root, start PerfServer.

```sh
cd PerfServer
dotnet run
```

If port `5080` is already in use and [the stats endpoint](http://127.0.0.1:5080/stats) returns the traffic counters, reuse the running PerfServer.

In terminal 2, from the repository root, start Flutter.

```sh
flutter pub get
flutter run -d chrome
```

In the app, the **Base URL** for Chrome is `http://127.0.0.1:5080`. Use `http://10.0.2.2:5080` on the standard Android emulator. On a physical device, enter the server PC's LAN IP and keep both devices on the same network.

## The five optimizations

| Switch | Naive | Optimized | What changes |
| --- | --- | --- | --- |
| Fields | Fetches `id`, `title`, `category`, and the long `description` | Fetches `id`, `title`, and `category` | Less JSON per item |
| Gzip | Items response uses identity encoding | Items response uses gzip when negotiated | Fewer bytes for the same JSON |
| Pagination | Fetches metadata for all 60 items in one request | Fetches 10 at a time. Scrolling near the end loads the next page and shows a spinner below the items | Defers rows that the user has yet to browse |
| Thumbnails | Downloads `400 × 400` JPEGs | Downloads `64 × 64` JPEGs | Smaller image responses for the same display box |
| Batch likes | Sends one request per tap | Sends a batch at five queued taps or five seconds after the first queued tap | Groups small updates into fewer requests |

Both presets render images lazily as rows come into view. The **Naive** mode's first request contains all 60 items' JSON metadata. Image requests happen separately as the user scrolls, even in Naive mode. The loaded-items counter tracks list rows received from the server. Image and like traffic can keep arriving after that counter stops changing.

## Architecture and API

| Layer | Responsibility |
| --- | --- |
| [Home screen](lib/screens/home_screen.dart) | Shows settings, the lazy list, the pagination spinner, and saved runs |
| [Lab session](lib/services/lab_session.dart) | Applies settings, tracks the next offset, prevents simultaneous page loads, and manages resets and measurement snapshots |
| [API client](lib/services/api_client.dart) | Builds URLs and reads server responses using the selected switches |
| [Likes batcher](lib/services/likes_batcher.dart) | Queues likes, flushes on size or time, and exposes pending likes |
| [PerfServer](PerfServer/) | Serves a fixed 60-item dataset, JPEGs at the requested size, like endpoints, and server counters |
| [Traffic middleware](PerfServer/Middleware/TrafficMeterMiddleware.cs) | Counts response-body bytes after compression for the measured endpoints |

| API | Example use |
| --- | --- |
| `GET /items?mode=naive` | One response containing the full list |
| `GET /items?offset=0&limit=10&fields=id,title,category&gzip=on` | First optimized page. The second uses `offset=10` |
| `GET /images/1?size=400` or `?size=64` | Requests the same source image at the selected size |
| `POST /likes` | Sends one tap with body `{"itemId":1}` |
| `POST /likes/batch` | Sends several taps with body `{"itemIds":[1,2,3,4,5]}` |
| `GET /stats` | Reads cumulative counters |
| `POST /reset` | Zeros the server counters for the next experiment |

The app uses the PerfServer in this repository for independent switch tests. It supports `limit=100` for settings that fetch all rows with a custom field list or compression setting, and `gzip=on` or `gzip=off` for items. To inspect the generated URLs for all 32 combinations, run `dart run tool/print_urls.dart` from the repository root.

## What the traffic card counts

| Metric | Meaning |
| --- | --- |
| Requests | Number of calls to `/items`, `/images`, and `/likes` since Reset. A batch call counts as one request |
| Total KB | Response-body bytes sent by those endpoints divided by 1,024. Compressed responses contribute their compressed body size |
| Image KB | The portion of Total KB sent by the image endpoint |
| Likes | Total like events the server received. A batch of five counts as five likes |
| Pending likes | Taps queued or still being sent by the app |

HTTP headers, request bodies, connection overhead, `/stats`, and `/reset` are outside these counters. Chrome's transferred size can differ because DevTools reports transfer details using its own accounting.

**Why can the number rise after Refresh stats?** The card shows a snapshot. It takes an initial reading after each item load, while images may still be downloading. **Refresh stats** reads the latest cumulative counters and adds zero measured requests or bytes. Once images have finished and **Pending likes** is zero, repeated refreshes should return identical figures if no measured traffic occurs.

**Reset** clears the current list and Flutter's image cache, discards queued likes, waits for likes already being sent, and zeros the server counters. The server counters are shared, so run the experiment with one client. Saved rows stay in the app for the current session. Use **Copy as table** to export them before reloading or closing the app.

## Demo for the lab discussion

1. Open Chrome DevTools with `F12`. Select **Network**, turn on **Disable cache**, and keep DevTools open throughout both runs.
2. Choose **Naive**, click **Reset**, clear the Network log, then click **Load items**. Filter by `items` to show the single `mode=naive` request. The response contains all 60 items and their descriptions. The response headers have no `Content-Encoding: gzip` for this request.
3. Browse about the first 20 items and tap **Like** on 10 of them. Wait for image requests to finish and **Pending likes** to reach zero, then click **Refresh stats** and **Save run**.
4. Choose **Optimized** and repeat the same sequence. Show the first `offset=0&limit=10` request, then scroll near the end of the first page. The app requests `offset=10&limit=10` automatically and updates the list counter to `20 of 60`. Stop around the same viewing point for each run. Scrolling close enough to the second page's end can request page three.
5. Open an optimized `/items` request and check **Headers → Response Headers → Content-Encoding** for `gzip`. Chrome can offer gzip in the request headers in both presets. The response header tells you what the server used.
6. Clear the filter and check the image URLs for `size=400` or `size=64`. Filter by `likes` to compare individual POSTs and batch POSTs. Ten quick taps produce two batches of five. A pause of five seconds with a partial batch can produce more than two POSTs.
7. Compare the saved values. To isolate each optimization, start with **Naive**, turn on exactly one switch, reset, and repeat the scenario. For a focused gzip comparison, keep Fields and Pagination identical and compare the same page's **Size** and response headers with Gzip on and off.

## Measured results

These are real PerfServer readings from two matching repetitions of a controlled HTTP benchmark. Each run reset an isolated server, used the URLs generated by the Flutter app, downloaded the same first 20 images, and submitted the same 10 likes. The paginated cases fetched exactly two pages. The batch cases sent two batches of five. Browser runs can vary with scrolling, viewport size, caching, and the timing of taps. Flutter widget tests separately verify the scroll trigger and footer spinner.

| Run | Requests | Total KB | Image KB | Likes | Data saved vs. Naive |
| --- | ---: | ---: | ---: | ---: | ---: |
| Naive | 31 | 580.35 | 531.21 | 10 | — |
| **Optimized** | **24** | **38.03** | **37.55** | **10** | **93.4%** |
| Fields only | 31 | 534.54 | 531.21 | 10 | 7.9% |
| Gzip only | 31 | 532.78 | 531.21 | 10 | 8.2% |
| Pagination only | 32 | 547.99 | 531.21 | 10 | 5.6% |
| **Thumbnails only** | 31 | 86.69 | 37.55 | 10 | **85.1%** |
| **Batch likes only** | **23** | 579.92 | 531.21 | 10 | 0.1% |

Percentages use the unrounded counters and the formula `(Naive Total KB − Run Total KB) / Naive Total KB × 100`.

- **Thumbnails saved the most data**. The 20 image responses went from **531.21 KB** to **37.55 KB**, saving **493.67 KB**.
- **Batching saved the most requests by itself**. The 10 like POSTs became 2 batch POSTs. Total requests went from **31** to **23** in the batching-only run.
- **Pagination traded one extra list request for less JSON**. It took two requests to read 20 items instead of one request returning 60. That explains why the pagination-only row uses 32 requests and still saves 32.36 KB.
- **Fields and gzip reduce JSON traffic**. Their individual effects are measured against Naive. With both enabled, gzip works on the already smaller payload, so the individual saved-byte figures should not be added to predict the Optimized result.
- **Combined result**. Naive used 1 list request, 20 image requests, and 10 like requests. Optimized used 2 page requests, 20 image requests, and 2 batch requests.

### What this shows about energy

Sending fewer bytes can reduce the time spent transferring data. Grouping small requests can also reduce network radio wake-ups when taps are spread out. This lab records network traffic as evidence for those mechanisms. A direct battery measurement would require an energy profiler and a controlled device and network setup.

## Common demo situations

| Situation | What to check |
| --- | --- |
| The second page has yet to load | Confirm **Pagination** is enabled, then scroll near the last loaded item. Check Network for the next offset. If the first page fits the entire viewport, the app can load the next page automatically so the list can scroll |
| The spinner is hard to see | Local requests can finish quickly. Check the next offset in Network for proof of the page fetch |
| Requests rise every time you refresh the reading | Check whether any image, item, or like calls finished between readings. With the view idle and only `/stats` appearing, the server counters should stay steady |
| The app says PerfServer is unreachable | Open [the stats endpoint](http://127.0.0.1:5080/stats) on the server PC and check the app's **Base URL** |
| No visible gzip saving | Inspect an `/items` response with the same fields and offset in both runs. JPEG sizes are controlled by **Thumbnails** |
| Saved totals differ from the benchmark | Check how many images and pages were actually requested, whether DevTools caching was disabled, and whether 10 likes reached the server |

## Verify the implementation

```sh
flutter analyze
flutter test
```

The [tests](test/) cover preset and switch behavior, independent URL generation, automatic pagination and its spinner, duplicate and concurrent page protection, and batching by count and time.

### ملخص سريع للمناقشة

جرّبنا نفس السيناريو في الوضعين على أول 20 عنصر و10 Likes. **Naive** جاب بيانات الـ60 عنصر مرة واحدة، و**Optimized** جاب صفحتين كل واحدة 10 عناصر. عدّاد السيرفر بيحسب حجم الردود بعد الضغط، وقراءة المقارنة بناخدها بعد ما الصور والـLikes يخلصوا. إجمالي البيانات نزل من **580.35 KB** لـ**38.03 KB**. الصور المصغّرة وفّرت أكبر حجم بيانات، وتجميع الـLikes قلّل عدد الطلبات أكتر من أي تحسين لوحده.
