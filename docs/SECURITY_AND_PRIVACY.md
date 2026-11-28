# Security and privacy baseline

1. **Never embed provider secrets in a mobile app.** Obfuscation does not make an API key secret. The optional AI feature uses a server-side Worker secret.
2. The app should ask for location only when the user opens prayer/Qibla features or chooses automatic location. Explain the purpose before requesting permission. Offer manual location selection.
3. Do not upload precise location to the AI Worker. The question endpoint receives only the normalized text question and a random 32-hex device ID used solely for abuse limits (not identity, analytics or personal data) — never coordinates, birth data, prayer data or downloaded file paths. The exact notice `أسئلتك في ميزة الذكاء الاصطناعي تُرسل إلى مزوّد خارجي (Google أو Cloudflare) لمعالجتها` appears in Settings and About.
4. Do not retain the user's question on the server. Avoid request-body logging and error dumps that include user text. Set an explicit retention policy if server-side logs are later introduced.
5. Restrict CORS to production app origins where applicable. Native app requests may have no browser Origin header; do not treat CORS as authentication. Add server-side rate limiting, maximum input size, abuse protections and budget controls.
6. Do not expose user questions in analytics or crash reports.
7. Download only HTTPS URLs from the chosen audio catalogue. Validate filenames and never use API values as arbitrary filesystem paths.
8. Treat remote JSON as untrusted input: validate types, lengths and identifiers before storing or constructing URLs.
9. Never mark a partial file as a completed offline recording. Reconcile download tasks after restarts and verify the target file exists.
10. Avoid broad external storage permission. Store recitations in app-private storage by default. An export/share feature can be a separate user-triggered permission flow.
11. Use dependencies with maintained platform support. Review new package versions and changelogs before updates.
12. Religious answers must clearly state that they are general information, not fatwas; direct personal or complex cases to Dar Al-Ifta Egypt or a qualified scholar.
13. Astronomy birth data (date, optional time and coordinates) is used only for local calculation. It is never sent to the AI Worker or any other server, and it is never used to infer personality, health, luck or future.
14. Astronomy notification preferences are local-only and default to off. Scheduled notifications contain event name, local time/precision, visibility conditions, geographic visibility and verified source, and never carry the user's birth data or coordinates to a remote service.
15. The astronomy feature reuses the saved prayer location or an explicitly labeled Cairo fallback; it requests no new location permission.
16. AI providers are tried in a fixed order (Gemini → Workers AI → optional Anthropic). The same prompts and strict output validation apply to every provider, so a fallback cannot relax the no-religious-text rule. Answers are cached for 24 hours and abuse counters use SHA-256 hashes of the day/device ID; no question text or device ID is used as a storage key. If all providers fail, the app shows exactly `ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا`.
