# Ayoub Moto
Moto taxi and delivery: main page, order page with live tracking, driver page and admin panel.

- `python3 tools/build.py` builds the four pages. Raise `V` in it after changing css or js.
- All words (English and Arabic) are in `js/words.js`.
- Orders, drivers and settings live in the database (schema `ay`), reached only through the `ay_*` functions.
- Phone notifications are sent by the `ayoub-push` function and shown by `sw.js`.
