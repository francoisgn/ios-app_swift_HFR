# App Store: listing texts and submission answers (#622)

What App Store Connect holds, or must be given, for « HFR β » (`com.francois-g.hfrbeta`). Images are in
[assets/appstore](../assets/appstore/README.md), the delivery chain in [DELIVERY](../DELIVERY.md), the compliance checklist
of guideline 1.2 in [LOT-159](../lots/LOT-159-app-review-ugc.md). Every answer below was read in the code of `dev-swift` @
`fd4e08a9` (2026-12-23), plus the changes listed below; read it again before each submission. Build 3 also carries #1131 (GIF panel), which
touches `GifPickerModel`, cited as evidence: read again at `b759ec1a` on 2026-12-25, the rating ceiling and
the first-use notice are unchanged. Sending, submitting and releasing are the operator's (AGENTS
§0). No contact detail, key or account goes in this file.

## State on 2026-12-25

HFR β 1.0.0 was submitted by the operator on 2026-12-24 (18:35 UTC). Everything in this section was read through the App Store
Connect API on 2026-12-25 (16:40 UTC, GET requests only), unless a line says otherwise. While the version is `WAITING_FOR_REVIEW` or in
review, nothing is changed on it.

| Part | Where in App Store Connect | State |
|---|---|---|
| Submission | App Review | `WAITING_FOR_REVIEW`; release type **manual**: after approval the operator releases it by hand; no phased release |
| Build | version page | **1.0.0 (3)** attached, `VALID`: Xcode Cloud run 3, workflow « Public Release », commit `b759ec1a` of `master` (#1165, [DELIVERY](../DELIVERY.md) §1 « Builds so far » and §3.1) |
| [`fiche.json`](fiche.json) | version page and App Information, fr-FR | all nine texts and URLs identical to the file; « Nouveautés » empty, as for any first version |
| [Review notes](#app-review-notes) | version page › App Review Information | identical to the text below; sign-in not required, no demo account |
| App Review contact | same place | filled in: name, phone and e-mail (the details stay out of this file) |
| Screenshots | version page | 33, all processed: `iphone-large` 8, `iphone-medium` 8, `ipad-13` 9, `duo-outer` 8; no inner-screen image for the iPhone Duo |
| Creative assets | version page | product page header and search results asset present |
| [App Privacy](#app-privacy) | App Privacy | not in the API; read by the operator in the web interface on 2026-12-29: as [below](#app-privacy) |
| [Age rating](#age-rating) | App Information › Age Ratings | answered, every answer as below |
| [Other fields](#other-fields) | App Information, version page, Pricing and Availability | filled in, as below; read the per-country statuses there |
| [« Nouveautés »](#release-notes-template) | version page, from the second version on | template |
| [« What to Test »](#testflight-notes) | TestFlight › build › Test Details | no record on builds 1, 2 and 3: owed for the next build, see [what is left](#left-for-the-operator-to-confirm) |

The review notes describe four changes that build 1.0.0 (1) lacked. Their commits are ancestors of `b759ec1a` (git), so build 3 has them:

- #1119 (PR #1124): the privacy manifest declares Search History, as App Privacy does.
- #1120 (PR #1125): the privacy policy and support pages open from Plus › Crédits (guideline 5.1.1(i)).
- #1121 (PR #1126): signed out, a tap on an author offers to sign in to block.
- #1123 (PR #1127): « Signaler » on an Alerte Qualitay (guideline 1.2).

### Answered by the operator

Asked on #622, answered on 2026-12-28 and, for App Privacy, 2026-12-29.

- **Trader status** (EU Digital Services Act): **not a trader**. Not found in the API on 2026-12-25: `traderStatus`,
  `traderStatuses`, `digitalServicesAct` and `appCompliance` under the app answer 404. Apple's OpenAPI specification (4.6.1) names traders
  only in three per-country statuses (`TRADER_STATUS_NOT_PROVIDED`, `TRADER_STATUS_VERIFICATION_FAILED`,
  `TRADER_STATUS_VERIFICATION_STATUS_MISSING`); none is returned for the 175 countries and regions.
- **Content rights** (guideline 5.2.2): the forum is publicly accessible, and the client apps are developed in coordination and
  cooperation with the forum's developers and maintainers. No written agreement is recorded in the repository: if App Review asks for a
  proof, it comes from the operator.
- **App Privacy**: the published answer shows « Search History » only, not linked to the user, as [below](#app-privacy).
- **iPhone Duo inner screen**: screenshots (2007 × 2853) come with the next version, before April 2027; the version in review stays as it
  is. Apple's [specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/), read on
  2026-12-25: iPhone Duo screenshots are required from April 2027 for an app using the iOS 27.1 SDK or later. The page does not say
  whether one screen is enough.

### Left for the operator to confirm

- **Before the release by hand**: look at Pricing and Availability, and at Business › Agreements, in the web interface. The API returns
  `CANNOT_SELL` for every country ([Other fields](#other-fields)), and what it means here is not established.
- **Age rating**: the rating the web interface shows, expected to be 16+ ([Age rating](#age-rating)).
- **« What to Test »**: for the next TestFlight build, from the [text below](#testflight-notes), brought up to date. No build has a record,
  so it is created, not edited. It is not part of the version in review.

### For the next version

- **Keywords**, a proposal, not decided: replace `pc` and `mp` (very short) and `hfr` (already in the app's name). The operator decides,
  and Apple's rules on keywords are to be read first.
- **iPhone Duo inner screen**: the screenshots above.

## App Review notes

« Sign-in required »: unticked. No demo account (operator, 2026-12-22): the notes say what works without one. Guideline
2.1(a) asks for demo account information when an app has a login, so App Review may still ask for it.

```text
HFR β is an independent client for the French forum forum.hardware.fr (HFR), made by a member of the forum. It is not published by HardWare.fr. The interface and the content are in French. The "β" is part of the app's name. This is a final version, not a beta.

NO ACCOUNT IS NEEDED TO READ
Open the "Catégories" tab, choose a category, then a topic. Categories, topic lists, topics, images and videos all work signed out. The app does not create accounts: a user signs in with an existing account of the forum. We do not provide a demo account. The features below marked (account) need a forum account; the "Favoris" and "Messages" tabs show a sign-in prompt without one.
(account): replying, quoting, editing, creating a topic, private messages, favourites, the moderator alert form, the block list.

USER-GENERATED CONTENT
Topics, messages and private messages belong to the forum, which has its own rules and its own moderation team; the app posts them only through the forum's own forms. One list comes from elsewhere: Plus > "Alertes Qualitay", short public notes by members that point to noteworthy forum messages, held by a separate community service. Opening one leads to the forum message, which can be reported as below. To report the text of the note itself: long press it, then "Signaler" and "Ouvrir l’assistance"; the app copies a reference to the note and opens our support page, where a request (public, GitHub account needed) reaches us; we pass it on to that service.
- Report: tap "+" on a message, then "Alerter". Signed out, the app prepares an email to the forum's moderators with a link to the message, which the user sends from their mail app. Signed in, it opens the forum's moderator alert form ("Alerte Modération"): write a reason, then "Envoyer".
- Block (account): tap the author of a message to open their profile, then "Ajouter à la liste noire". That member's messages are then collapsed behind "Message masqué". Signed out, the same tap offers "Connecte-toi pour bloquer", which opens the sign-in screen. The list is managed in Plus > Réglages > "Liste noire".
- Rules: Plus > "Charte du forum" shows the forum's rules, which every member accepts on registration.
- Contact: Plus > "Crédits" > "Assistance" opens our support page, also linked from the App Store listing. The privacy policy is in the same place ("Politique de confidentialité").
- Account: Plus > "Supprimer mon compte" links to the forum's own procedure and erases the account's data from the device.

EXTERNAL SERVICES
We run no server. There is no analytics, advertising, tracking or in-app purchase.
- forum.hardware.fr: all content. The password is sent only there, over HTTPS, and is never stored.
- Image hosts chosen by the forum's members: images load with the page. Videos: YouTube thumbnails load with the page and a tap opens the YouTube app or the browser; Vimeo and Streamable players load in the app only after a tap.
- Giphy (account): trending GIFs and GIF search in the message editor, after a first-use notice. The search words are sent, without the user's name or cookies.
- A community image host (account): only for an image the user chooses to attach; metadata is removed first.
- "Alertes Qualitay" service (aq.super-h.fr): the public list is read at launch. Creating or supporting an alert (account), after a notice, publishes the user's forum name, the topic, the link to the message and the text typed.
- iCloud Keychain (optional, off by default): copies the forum session, never the password, to the user's other devices.
Web links open in Safari's in-app view or in the default browser.

NOTIFICATIONS
New private message notifications (account) are local: the app checks the forum in the background. There is no push server.
```

To update in App Store Connect and in the block above, with the first build that has #1171 (operator's call): the iCloud Keychain line,
which says « optional, off by default » of the only use it names. Proposed: « iCloud Keychain: keeps the links that delete the images the
user uploaded. Optional, off by default: copies the forum session, never the password, to the user's other devices. » The public
privacy policy has the same point: it calls the uploader an option of « Réglages › Expérimental », off by default, and says that images
can wait for Wi-Fi or a tap under « Réglages › Expérimental › « Chargement des images » ». The page is gone (#1226): the erase of the upload
history is in « Réglages › Rédaction », the images choice in « Réglages › Sujets › « Images » ».

Name (operator, 2026-12-23, #1103): the notes say that « β » is part of it. The icon family named « Beta » stays, in the app and in the
screenshots.

Left out: the App Review configuration of LOT-159 R1 to R8 (a hidden forum category and refused search words), by operator
decision D5, whose risk under guideline 2.3.1 is written there.

## App Privacy

Decision (operator, 2026-12-22, #622). Policy URL: the one in `fiche.json`.

1. « Get Started »: "Do you or your third-party partners collect data from this app?": **Yes**.
2. Data types: tick **Search History** only.
3. Search History › purpose: **App Functionality** only.
4. Linked to the user's identity: **No**.
5. Used for tracking: **No**.
6. Check the preview (« Data Not Linked to You: Search History »), then **Publish**: an unpublished answer blocks the submission.

These answers cannot be read in the API (2026-12-25: `dataUsages`, `appDataUsages` and `appPrivacy` under the app answer 404, and Apple's OpenAPI
specification 4.6.1 has only the privacy policy fields). The operator read the published ones in App Store Connect on 2026-12-29: « Search History » only,
not linked to the user.

Evidence: `GiphyClient` sends the search text, paging, a rating ceiling and the app's API key, with no cookie, pseudo or device
identifier, and nothing before the first-use notice is accepted (`GifPickerModel`). The project runs no server, and SwiftSoup,
an HTML parser, is its only dependency. The other destinations (the forum, the image host, Alertes Qualitay) are services the
user chooses to send to: reasoning in [LOT-160](../lots/LOT-160-privacy-manifest.md). The privacy manifest declares the same data
type (`PrivacyInfo.xcprivacy`, #1119). « Synchro des comptes dans iCloud », off by default, uses the user's own iCloud Keychain, which the
project cannot read. The delete links of uploaded images are kept there too, for everyone since #1171 (ADR 0013 Amendment 9): not
collected either, and what the image host receives gains only the chosen duration, so the answers above do not change. The app uses
no other iCloud storage.

## Age rating

Definitions read on 2026-12-23 on
[Apple's page](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions).
Expected result: **16+**, from unrestricted web access. The code settles the first table; how often a theme appears in a
forum's messages cannot be read in the code, so the second table was confirmed by the operator (2026-12-23).
Read on 2026-12-25: every answer in App Store Connect is the one below, and the API returns the ratings `SEVENTEEN_PLUS`, and `EIGHTEEN` for
France and Brazil. The 16+ was not seen anywhere. A possible reason, not confirmed: the API returns the scale used before iOS 26.

| Question | Answer | Evidence |
|---|---|---|
| Parental controls, age assurance | No | none in the app |
| Unrestricted web access | **Yes** | any `http(s)` link of a message opens in `SFSafariViewController` (`WebLinkAction`, `SafariView`), from where every page can be reached |
| User-generated content | **Yes** | the whole app: forum topics, replies, images |
| Social media | **Yes**, the cautious reading | public topics, listed by activity, are how members' messages reach many people; there is no share, repost or follow of a member. No effect on the result (13+) |
| Social media disabled under 13 | No | no Declared Age Range call |
| Messaging and chat | **Yes** | private messages (tab Messages) |
| Shared location | No | no location API; attached photos lose their metadata |
| Advertising | No | no advertising SDK; the forum's pages are parsed and only their messages shown |
| Gambling, simulated gambling, contests, loot boxes | No / None | no such feature |
| Dating and relationships | No | no such feature |

| Theme, from members' messages and GIFs | Answered | Rating |
|---|---|---|
| Profanity or crude humor | Frequent | 13+ |
| Horror or fear | Infrequent | 9+ |
| Alcohol, tobacco or drug use or references | Infrequent | 13+ |
| Medical or treatment information | Infrequent | 13+ |
| Health or wellness topics | Yes | 9+ |
| Mature or suggestive themes | Frequent | 16+ |
| Sexual content or nudity | Infrequent: GIF search asks Giphy for its ceiling `r` (`GifPickerModel`) | 13+ |
| Graphic sexual content and nudity | None: the forum's rules require decency; any other answer makes the app « Unrated » | |
| Cartoon or fantasy violence | Infrequent | 9+ |
| Realistic violence | Infrequent | 13+ |
| Prolonged graphic or sadistic realistic violence | None; any other answer makes the app « Unrated » | |
| Guns or other weapons | Infrequent | 9+ |

« Frequent » for alcohol and drugs, sexual content or realistic violence gives 18+.

## Other fields

Read in App Store Connect on 2026-12-25.

| Field | Value |
|---|---|
| Primary category | Social Networking |
| Secondary category | News |
| Copyright | filled in, in the form `2026 <name of the rights holder>` (no © sign: Apple adds it) |
| Content rights | declared: the app uses third-party content (`USES_THIRD_PARTY_CONTENT`). The right to show it (guideline 5.2.2): [the operator's answer](#answered-by-the-operator) |
| Price | free (base region: United States) |
| Countries and regions | all 175 selected (`available` true), and new ones added automatically; no pre-order |
| Per-country status | the same two for all 175: `CANNOT_SELL` and `AVAILABLE_FOR_SALE_UNRELEASED_APP` (read again at 17:08 UTC). Apple's reference lists `CANNOT_SELL` without saying what it means. It may be normal before a first release, but nothing confirms it: a released app of the same account returns `AVAILABLE` alone, and no other unreleased app was there to compare |
| Export compliance | nothing to answer: `ITSAppUsesNonExemptEncryption` is NO in the build, and App Store Connect reads it so (`usesNonExemptEncryption` false on build 3) |

## Release notes template

Not accepted by Apple for a first version. From the second one, in `fiche.json` (`whatsNew`), at most 4000 characters. Keep what
a member of the forum notices, one line each, in the present tense; leave out empty sections, internal work and issue numbers.

```text
HFR β X.Y.Z

NOUVEAU
• …

AMÉLIORÉ
• …

CORRIGÉ
• …

Une remarque, un bug ? La page d'assistance est dans Plus › Crédits › Assistance.
```

## TestFlight notes

Field « What to Test », written for build 1.0.0 (1) and never pasted (no record on the three builds on 2026-12-25): the base for the next build. French, at most 4000 characters. It starts from the draft of #1093.

```text
HFR β 1.0.0 : première version TestFlight

HFR β est une app iOS native, écrite en Swift, pour le forum HardWare.fr. Merci de tester vos usages de tous les jours et de signaler ce qui coince, avec une capture d'écran si possible (masquez les pseudos et les MP).

ATTENTION : l'app parle au vrai forum. Vos messages, MP, alertes à la modération et Alertes Qualitay sont réels. N'envoyez pas d'alerte pour essayer.

À TESTER EN PRIORITÉ
- Se connecter, lire ses favoris et répondre sur un sujet.
- Citer un message et envoyer une image.
- Lire un MP et y répondre.
- Changer de thème, en clair et en sombre.
- Utiliser l'app sur iPad ou en écran partagé.

COMPTE
- Connexion, déconnexion, plusieurs comptes et passage de l'un à l'autre.
- Lecture sans compte : catégories, sujets, images.

LECTURE
- Catégories, sous-forums, listes de sujets, favoris, drapeaux et sujets lus.
- Dans un sujet : changement de page, reprise au premier message non lu, citations, images, liens et vidéos.
- Appui long sur un sujet dans une liste : « Page numéro… ».

ÉCRITURE
- Réponse, citation simple ou multiple, « Fractionner la citation », édition, nouveau sujet, smileys.
- Envoi d'images, recherche de GIF.
- Brouillons : fermez l'app pendant la rédaction, puis rouvrez-la.

MESSAGES PRIVÉS
- Liste, lecture, réponse, nouveau MP, repère « non lu ».
- Notifications de nouveaux MP (Plus › Réglages › Notifications MP).

INTERFACE
- Thèmes : Swift (quatre teintes), OG clair, OG gris, Rétro 5250, et les thèmes de saison.
- Icônes de l'app, taille du texte, mode compact.
- Colonnes sur iPad et sur grand écran.
- Plus › Réglages : options à activer et à commenter (Lignes denses, Recherche dans la barre, Images, Pastille de page, MP multiples → dark topic).

LIMITES CONNUES
- HFR β est une app à part : les réglages, comptes et brouillons d'une autre app HFR ne sont pas repris.
- Sans compte, le profil d'un membre ne s'affiche pas : le forum le réserve aux membres connectés.
```
