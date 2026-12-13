# DermaCheckerBD — Page-by-Page Design Specification (Flutter)

Source of truth: the DermaCheckerBD website source (`templates/`,
`static/css/`, `static/js/i18n/`) and the two reference screenshots
(`home (1).jpg`, `3line.jpg`). Every value below is taken from the website's
CSS custom properties or templates — nothing is invented.

## 1. Global design language

- **Background**: white `#ffffff`; soft sections `#f8fafc`; cards white.
- **Brand**: teal `#0d9488` (primary) + blue `#2563eb` (secondary) +
  success green `#16a34a`; wordmark "DermaChecker" ink `#0f172a`,
  **B** `#16a34a`, **D** `#dc2626`.
- **No dark backgrounds** anywhere; dark ink is used for text and the demo
  chip only.
- **Typography**: Inter 15px/1.6 (mobile body), Plus Jakarta Sans 700/800
  with −0.02em tracking for headings, JetBrains Mono for class codes /
  reference ids / numbers, Noto Sans Bengali 1.7 line-height for বাংলা.
- **Shape**: radii 8 (buttons/inputs), 12 (cards on mobile), 18 (cards),
  24 (auth cards/panels); pill 999 for badges.
- **Shadows**: subtle sm (cards), lg (hero panel/auth), xl (overlays);
  primary buttons carry a teal `0 6px 14px rgba(13,148,136,.28)` glow.
- **Motion**: 200ms default; hero scanline 6s cycle; FAB pulse 2s;
  typing dots 1.2s; conf-bar 600ms.

## 2. App chrome

- **App bar** (all main screens): white 92% + blur, 1px bottom border,
  brand row (42px white logo circle + wordmark) left, 44px bordered
  hamburger right; dashboard shortcut when signed in.
- **Menu panel** (bottom sheet, from `3line.jpg`): Home, How It Works,
  Features (highlighted primary-soft row, chevron) with the 11 feature
  items as teal-bullet rows, divider, About, (Sign In | Dashboard+Profile+
  Sign out), EN/বাংলা pill group, full-width primary Start Scan.
- **Bottom navigation** (the single intentional addition): 5 fixed items —
  Home (house), Scan (camera), History (clock), Library (book),
  Profile (person). White bar, 1px top border, 62px + safe area. Active:
  teal icon + teal 32×3px top indicator + teal 12px/700 label; inactive:
  navy-blue `#2563eb`.

## 3. Screens

### Splash
White→soft gradient, 88px logo, wordmark, tagline, spinner.
Session bootstrap via `GET /api/auth/me/`; routes to onboarding (first
launch) or Home.

### Onboarding (3 slides)
Site How-It-Works figures (`hiw_1/3/7.jpg`) + site copy: upload → analysis →
tracking. Skip / dots / Next / Get started. Persisted flag
(`dc_onboarding_seen`).

### Login / Signup (`registration/login.html`, `signup.html`)
`.auth-card` 460px white r24 shadow-lg: logo 56, badge ("Welcome back"/
"New account"), h2, sub, Google button (white/border/G logo), divider
"or continue with email", labeled fields with 8px radius inputs + eye
toggle on passwords, primary w-100 button, forgot link, divider,
create-account row. Errors: red-soft box. Field errors mirrored from DRF.

### Forgot password (3 stages)
Auth card + 3-segment progress bar. (1) email → send; (2) six 44×52 mono
OTP boxes + verify + resend (60s countdown); (3) new password + confirm.
Same copy as the site (`verify-otp`, `reset-password` pages).

### Home (`core/home.html`)
1. **Hero**: badge "AI-ASSISTED SKIN LESION ANALYSIS" (sparkles icon), title
   "A Smarter Way to" ink + gradient-accent "Understand Your Skin"
   (teal→blue ShaderMask), lead with bold "not a medical diagnosis",
   primary CTA "Start Skin Scan" + outline "Explore How It Works ›",
   shield privacy line, **scan demo card**.
2. **Scan demo card**: white r24 border shadow-lg, 1:1 media, 5 demo images
   crossfading every 6s (synced with scanline), 24px teal corner brackets,
   3px glowing teal→blue scanline + trail, "DEMO · no live scan" chip,
   "AI analysis ready" status pill.
3. **Capabilities**: eyebrow "Capabilities", title, lead; 2×2 feature cards.
4. **How it works** (bg-soft): 3 numbered gradient-circle step cards + CTA.
5. **Feature showcase**: 2×2 + row of 2 feature cards with links.
6. **Interactive preview** (bg-soft): 3 stat blocks (87/100 primary,
   83% ink, nv warning) + demo note.
7. **Responsible AI**: two medical-disclaimer boxes with site copy.
8. **FAQ** (bg-soft): 4 accordion items, first open.

### Dashboard (`registration/dashboard.html`)
Badge, "Welcome back, {username}", subtitle; 2×2 stat cards (icons in
tinted tiles, big numbers); "7-day prediction activity" bar chart (teal
bars, 6px radius); "Predictions by class" pie with the Chart.js palette
(akiec #0f766e, bcc #e11d48, bkl #f59e0b, df #7c3aed, mel #dc2626,
nv #2563eb, vasc #0891b2); quick actions wrap; recent activity rows with
36px icon tiles + time-ago.

### Scan (`predictor/upload.html`)
Badge + h1 "Upload a skin lesion image" + subtitle; error box; upload card:
dashed drop area (2px, r18, soft bg, 60px white icon circle), selected
state (132px preview + green "Image selected" chip + Replace/Remove row),
optional image name field, privacy chip, upload progress, full-width
primary "Check image quality & analyze"; "The seven classes" card with
7 mono badges + names; medical disclaimer.
Source sheet: camera / gallery. Submit → **prediction overlay**: dark
blur backdrop, white r24 card, 240×150 scan box (image + 2s moving line),
"Analyzing your skin image", 4-stage stepper (1.5s cadence), spinner +
honest note.

### Result (`predictor/result.html` + predictor-result.css)
Report canvas `#f3f7f6`; eyebrow "SAVED ANALYSIS · SINGLE IMAGE"; h1;
"Reference {id} · date" mono meta; Download PDF / Delete toolbar; **image
card** (heading + quality chip, #eaf0ef frame, caption); **summary card**:
category chip, 30px mono class code, name, 22px mono confidence +
"MODEL CONFIDENCE", note box, [<50% → amber low-confidence box],
[malignant/pre → "Professional review recommended"], 7 probability rows
(mono code + name + % + gradient tracks, top row solid teal) + doughnut
(210px, 55% cutout) + legend; backend footer.
**Quality card**: 60px conic gauge (score/100), pass line, 6 checks with
pass/fail icons + messages + suggestions, heuristic footnote.
**Stability card**: agreement % (26px mono), 6px track, 3 stat tiles,
flips list or consistent note, footnote.
**Important limitations** box; Next steps: Analyze another image (primary),
Disease details / Reliability (outline row), Compare images (outline).

### History (`predictor/history.html`)
Badge + h1 + "signed in as {username}" sub; Clear all / New scan row;
filter card (search, class dropdown, From/To date pickers, Filter +
Clear filters); "{n} matches" line; rows: 48px thumbnail, name,
class-code badge + name, datetime + ref, category pill + "conf x%" +
delete icon. Empty state. Guest state with sign-in CTA.

### Reliability check (`reliability/check.html`)
Badge + h1 + subtitle; upload card + "Run reliability check"; explainer
card (transforms list + stability disclaimer); report: 3 stat blocks,
original result banner, transform table (Yes/No badges + confidences),
unstable disclaimer.

### Reliability dashboard (`reliability/dashboard.html`)
"Documented model metrics" card (badge ResNet50/HAM10000, 73.49% /
61.67% / 95.77% stat blocks + honesty disclaimer); "Your saved prediction
stability" (3 stat blocks + teal line chart, up to 20 checks); two
explainer cards (Confidence ≠ accuracy, Stability ≠ correctness).

### Multi-image (`multi_image/compare.html`)
Badge + h1 + subtitle; error box; dashed select area (layers icon,
"Select multiple images…", hint), numbered selected-file rows with remove,
primary "Compare predictions"; explainer card (4 bullets); report:
3 stat blocks, per-image rows (name, class · resolved name, conf,
"disagrees" pill), recommendation card, significant-disagreement box.

### Tracker (`tracker/index|new|detail.html`)
Index: badge + h1 + privacy sub; primary create; record cards (label,
mono reference, photo-count pill, location, created date, chevron);
tracker disclaimer.
Create: fields Label / Body location / Notes / Photo note, photo picker,
privacy chip, Create/Cancel.
Detail: badge (lesion_id), h1 timeline header, created · location meta,
PDF / Delete row; add-photo card (date picker, photo picker, note,
check submit); timeline (teal dots + halo rail, cards with date, note,
200px image, delete); side-by-side (First vs Latest 130px images +
comparison disclaimer); notes card.

### Library (`education/index|detail|article.html`)
Index: badge "ত্বক স্বাদ্ধ্য লাইব্রেরি" (site Bengali), h1 "ত্বকের অবস্থা
তথ্য", 7 class cards (1.45 image panel, code + category chips, name +
bangla name, 22-word overview, caption + "আরও পড়ুন"), articles section
(feature cards), Bengali disclaimer.
Class detail: breadcrumb, category badge, h1 name, code — full name ·
bangla, category result banner, figure, 6 Bengali section cards, references,
bottom actions (Bengali labels as the site).
Article: badge "নিবন্ধ", h1 + summary, body section cards, references,
Bengali reminder disclaimer.

### Warning signs (`questionnaire/questionnaire.html`)
Badge "Self-assessment", h1, ABCDE subtitle, cannot-rule-out disclaimer;
form card: 10 rows (letter tile A/B/C/D/E/UD/RF, question, Yes/No/Unsure
segmented buttons — red/green/gray), "{n}/10 answered", primary evaluate;
result: "Concern: LEVEL" pill (danger/warning/success), scored line +
red flags, recommendations list.

### Doctors (`doctors/finder.html`)
Badge, h1, honesty subtitle, not-configured disclaimer (if Geoapify off);
controls card ("Use my location" primary, manual search field, radius
dropdown 1/3/5/10, dermatologists-only switch, Search); 300px map
(OSM tiles, user marker blue, facilities teal/green, scanning overlay
with radar); "Map data: © OpenStreetMap contributors"; results card
(numbered rows, name, distance, address, type badges, italic
"Confirm dermatology services by phone.", directions button); disclaimer.

### Chatbot (global, chatbot.css)
FAB 60px teal gradient circle + 2s pulse halo; panel = 88vh bottom sheet:
teal gradient header (38px avatar circle, "DermaCheckerBD Assistant",
online dot + scope, clear + close), bg-soft messages, bot bubbles white
r14/bl-4, user bubbles teal r14/br-4 (80% max width), typing dots,
offline note (blue), FAQ chips row (teal-soft pills), rounded input
(maxlength 600) + 36px send circle.

### Profile (`registration/profile.html`)
Hero card: 72px gradient band, 104px gradient avatar ring with initials,
name + @username + chips (email/location), 2 quick-stat tiles; Dashboard/
Settings access row; details card with edit mode (Name, Email, Phone,
Sex dropdown, Age, Location → Save/Cancel); sign-out outline-danger.

### Settings
Language pills (English/বাংলা), server card (base URL + security note),
information links (privacy/about/how-it-works/website), research
disclaimer.

### About / Privacy (`core/about.html`, `core/privacy.html`)
About: badge, h1, lead, CTAs, what/offers/responsible sections, teal-blue
privacy note, medical disclaimer, project-info card (ID chip 2023-1-60-066,
tiles with mono values).
Privacy: badge, h1, "Last updated: December 2026…", at-a-glance card
(5 rows), medical disclaimer, 9 sections (site copy), contact card +
copyright line.

### Photo guide (`photo_guide/quality_check.html`)
Badge, h1, extension-missing explainer (what we check list + scan CTA),
upload card with inline check spinner, report card (gauge + suitable
line + 6 checks + continue-to-prediction), heuristic disclaimer.

### PDF viewer
AppBar with title + "n / m" counter, PDFView render, error state.
