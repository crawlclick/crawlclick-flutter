# Data handling

This page explains what the CrawlClick Flutter SDK stores, what it sends over the network and what to consider when submitting your app to the App Store or Google Play.

## Data stored on the device

| Data | Storage | When it is cleared |
| --- | --- | --- |
| `crawlclick.cc_click` | SharedPreferences or memory | When consumed, cleared, replaced or found to be expired |
| `crawlclick.cc_click_at` | SharedPreferences or memory | Cleared along with the click ID |
| Confirmed decision IDs | Memory | When the SDK instance is discarded |

The click ID is captured from the `cc_click` parameter in an incoming link. It must contain 32 hexadecimal characters.

The attribution window is set by the developer through `maxAge`. Expired clicks are removed when checked, not by a background task.

If you don't need click attribution to survive app restarts, you can use the in-memory store instead.

## Data sent over the network

The SDK sends requests to your configured backend.

### Placement requests

`POST /crawlclick/decide`

| Field | Description |
| --- | --- |
| `query` | Query supplied by your app |
| `topics` | Topics supplied by your app |
| `url` | Reference to where the answer appears |
| `safe` | Context safety flag |

All four fields are optional. Fields that are not set are left out of the request.

### Placement confirmations

`POST /crawlclick/confirm`

The request body contains only the `decision_id`. Confirmed IDs are kept in memory to avoid duplicate confirmations.

Both endpoints can receive authentication headers supplied by your app.

Placement responses contain decision, campaign, creative and disclosure information, including the advertiser's landing URL. The SDK does not persist these responses to device storage.

### Click attribution

The SDK does not automatically send stored click IDs or report conversions. Your app retrieves the click ID and handles conversion reporting through its backend.

## What the SDK does not collect

The SDK does not independently collect advertising IDs, hardware identifiers, location, contacts, photos, health information or payment information.

It does not run background analytics or build user profiles.

Keep in mind that the queries, topics, URLs and authentication headers you provide may contain personal information. Avoid sending information that is not needed for a placement.

Your backend may also receive IP addresses and maintain its own logs. Backend retention and deletion are outside the SDK's control.

## Apple App Privacy

The following categories may apply depending on how you integrate the SDK:

| Data category | When to declare it |
| --- | --- |
| Advertising Data | When collecting ad impressions, clicks or attribution data |
| Product Interaction | When collecting advertising interactions |
| User ID | When identifiers are linked to a user |
| Search History | When sending user search queries |
| Browsing History | When sending URLs that reveal browsing activity |
| Other User Content | When sending user-generated content |

Advertising-related data may fall under Third-Party Advertising or Developer's Advertising or Marketing, depending on its use.

Whether data is linked to a user or used for tracking depends on your integration. Not collecting IDFA does not necessarily mean your app is not tracking users.

### iOS privacy manifest

The SDK uses `shared_preferences` for persistent click storage. On iOS, this uses `UserDefaults`, which is a required-reason API.

Check that your resolved `shared_preferences_foundation` version includes its privacy manifest and that the manifest is included in your app build.

## Google Play Data Safety

The following categories may apply:

| Data category | When to declare it |
| --- | --- |
| App interactions | When collecting placement or click interactions |
| User IDs | When identifiers are associated with a user |
| Device or other IDs | When attribution identifiers fall under this category |
| In-app search history | When sending user search queries |
| Web browsing history | When sending browsing URLs |
| Other user-generated content | When sending content provided by users |

Depending on your integration, the purpose may be Advertising or Marketing, Analytics or App Functionality.

Data kept only on the device is generally not considered collected. If your app sends that data to a backend, review your declarations accordingly.

The SDK requires HTTPS for non-local backend URLs. You are responsible for securing any further communication from your backend.

## Before publishing

- Review the data your app sends in placement requests.
- Set an appropriate attribution window.
- Review your backend's data retention and deletion practices.
- Check whether your attribution setup qualifies as tracking.
- Verify the privacy manifests included in your iOS build.
- Update your app's privacy policy and store declarations.

The suggested declarations above are a starting point. Your final declarations should reflect how your app and backend actually handle data.
