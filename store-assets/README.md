# App Store assets

- `listing.md` — store copy (name, subtitle, promo text, description, keywords, review notes, privacy labels), zh + en + ar.
- `output/legal/` — `privacy.html`, `terms.html` (+ `icon.png`): static Privacy Policy and Terms of Use pages in
  zh / en / ar, built from the in-app texts (`privacyBody` / `termsBody` in `AURU MUSIC/Services/Localization.swift`).
  Upload the folder to any static host; the language follows the browser, or force it with `#zh`, `#en`, `#ar`
  (e.g. App Store Connect Chinese locale → `https://<host>/privacy.html#zh`).
- `output/creative/` — two App Store previews on a real iPhone (layouts of Apple's App Store Connect
  prototypes), each in the three creative-asset sizes 5244×2950 (16:9), 3840×2560 and 1920×1280 (3:2):
  - `preview_product-page_<size>.png` — the AURU MUSIC product page opened in the App Store.
  - `preview_search-results_<size>.png` — searching "auru music" and the result shown.
- `output/promo/` — the 7 English marketing screenshots to upload, in upload order (older iOS versions show the
  first three in search results): Home, Candy Plaza, Now Playing, lyrics, search, songs, recognition.
- `output/screens/` — the same app screens full-screen without captions (website, press kit, review notes).
- Size: 1290×2796 only (the iPhone 6.9" slot). App Store Connect scales it for every smaller iPhone, and the app
  is iPhone only, so no 6.5" or iPad set is needed. RGB PNG, no alpha.

The screens are drawn in HTML from the SwiftUI layout (`src/app.js`) with fictional songs, artists,
lyrics and cover art, so nothing in them needs third-party rights.

Regenerate (needs Edge or Chrome; fonts load from Google Fonts):

    npm install
    npm run render                 # everything (replaces output/promo, screens and creative)
    node render.cjs promo 1        # one marketing slide (number = order above)
    node render.cjs raw search     # one app screen
    node render.cjs device search  # one preview in its three sizes (device product | device search)
    npm run legal                  # privacy.html + terms.html (after editing Localization.swift)
