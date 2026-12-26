# Ayoub Moto
Moto taxi and delivery: main page, order page with live tracking, driver page and admin panel.

- `python3 tools/build.py` builds the four pages. Raise `V` in it after changing css or js.
- All words (English and Arabic) are in `js/words.js`.
- Orders, drivers and settings live in the database (schema `ay`), reached only through the `ay_*` functions.
- The Android apps (customer, driver, admin) are in `android/`. GitHub Actions builds them unsigned on the `apk-build` branch and tests them on a virtual phone. They are signed with the private key (not in this repo) and placed in `app/`. For a new version raise `CODE` in `android/build.sh` and `app/version.json`.
- Phone notifications are sent by the `ayoub-push` function and shown by `sw.js`.
