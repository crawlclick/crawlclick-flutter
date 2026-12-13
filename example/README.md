# crawlclick example

A one-screen chat app: it shows an answer, asks **your backend** for a CrawlClick placement, shows
the disclosure under the answer, and confirms it once it has been on screen for a second. It also
captures `cc_click` from a link, as an advertiser app opened by an Earn click would.

The app never holds a CrawlClick key. Point it at a backend that implements the app-backend
contract — the reference one is `partner-chat/` in
[crawlclick/examples](https://github.com/crawlclick/examples):

```bash
flutter create . --platforms=android,ios   # once, to add the platform folders
flutter run --dart-define=BACKEND_URL=http://10.0.2.2:8787   # Android emulator → host machine
```
