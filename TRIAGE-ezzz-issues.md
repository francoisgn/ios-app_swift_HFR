# Revue des issues ouvertes après le reset de parité

Lecture seule, 2026-12-13 : 304 issues ouvertes classées contre la feuille de route du reset (#1911). Rien n'a été modifié sur GitHub.

## 1. Décompte

| Verdict | Nombre |
|---|---|
| KEEP | 165 |
| KEEP-REWORK | 20 |
| CLOSE-COVERED | 45 |
| CLOSE-OUT | 73 |
| ASK | 1 |
| **Total** | **304** |

Issues écrites par quelqu'un d'autre que `francoisgn` (auteur `ezzz`, 18) : les fermer demande le feu vert de l'opérateur. Elles sont marquées **ezzz** dans les tables. Celles proposées à la fermeture : #447, #619, #624, #625, #627, #635, #1833.

## 2. Par verdict

### KEEP — À garder (165)

| # | Titre | Auteur | Raison |
|---|---|---|---|
| #105 | check and fix: AQ RSS: decode HTML entities in titles, authors and com… | francoisgn | Bug de portage (AQ RSS, LOT-028) dans un comportement qui reste. |
| #110 | Capture (Mac): Maintenance page (home, lists) | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #111 | Capture (Mac): Poll: multi-choice | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #112 | Capture (Mac): Poll: plain "already voted" without the multipseudo not… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #113 | Capture (Mac): div.sondageFooter | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #115 | Capture (Mac): MP list row of a one-to-one thread whose interlocutor w… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #118 | Capture (Mac): MP list row with the ignore icon in its other state (ig… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #119 | Capture (Mac): MP pseudos containing a comma ([non lu] tooltip, group … | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #121 | Capture (Mac): Topic list: MP list logged out, cross-category search r… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #123 | Capture (Mac): Deleted message wrapper messagetabledel; in-topic searc… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #124 | Capture (Mac): Profile: logged in, banned/deleted member, real birth d… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #131 | Capture (Mac): Reply form of a locked topic, and of a topic where the … | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #139 | Capture (Mac): Login refused for flood or lockout (several wrong passw… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #140 | Capture (Mac): Login with the pseudo typed in another case, and with a… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #143 | Cutover follow-ups: ADR 0010 Accepted, learnings in AGENTS.md §11, del… | francoisgn | Suites de l'ADR 0010 ; attend des actions d'ezzz, l'ADR reste. La suppression du runbook peut se faire dans #1909. |
| #144 | Analyze App/ with CodeQL once a CodeQL-compatible Xcode 27 runner exists | francoisgn | CodeQL reste. |
| #255 | LOT-165: App Store submission | francoisgn | LOT-165, soumission App Store (portage, initial-port). |
| #268 | Oracle re-run: LOT-003 with display_sig=yes, display_images=no, embedd… | francoisgn | Oracle legacy sur d'autres réglages, voulu par LOT-034/035. |
| #272 | Capture (Mac): MPStorage document with other clients' data, pseudos, n… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #274 | Capture (Mac): quote or edit link printed in clear (not md_noclass_cry… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #276 | Capture (Mac): MP list row of a thread closed for the member | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #287 | Capture (Mac): nested authored quote (citation inside a citation) | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #288 | Capture (Mac): quote of a deleted or unknown account | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #289 | Capture (Mac): quote header link whose fragment is not t<n> | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #290 | Capture (Mac): oldcitation on a public topic page (with legacy oracle) | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #329 | Post-capture review: LOT-120 (About links) against capture #298 | francoisgn | Revue post-capture de LOT-120 (portage). |
| #338 | After M4: return to a standard contribution and PR process, remove the… | francoisgn | Processus après la version finale ; reste déclenché par #255. |
| #360 | Capture (Mac): smiley search as the app sends it (%20, %2B), accents, … | **ezzz** | Capture de la recherche de smileys (LOT-053, portage). |
| #373 | [Legacy] Mac check: iPhone Duo PR #372 (inner and cover screens) | francoisgn | Vérification Mac de la PR legacy Duo (app legacy). |
| #384 | Follow-up of capture #109: favourites poll differential on the defaut … | francoisgn | Suite de capture côté moteur (parsing des favoris). |
| #388 | Capture (Mac): private message link naming a message (cat=prive + numr… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #402 | Follow-up of capture #114: test the MP list past its last page (R96a),… | francoisgn | Suite de capture côté moteur (liste MP). |
| #429 | Composer: dismissing by swipe-down saves the draft (UXD-15, M2) | francoisgn | Composer : swipe-down qui garde le brouillon comme legacy (UXD-15, parité). |
| #436 | Follow-up of capture #301: image host table, https support and the reh… | francoisgn | Table des hôtes d'images (moteur LOT-056). |
| #437 | Composer: block keyboard emoji while typing (UXD-16, M2) | francoisgn | Composer : emoji bloqués à la frappe comme legacy (UXD-16, parité). |
| #438 | Capture (Mac): AQ RSS item whose reporter comment holds an HTML entity | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #445 | MessageContentNormalizer: superlinear parse time on repeated crossed t… | francoisgn | Performance du normaliseur (moteur). |
| #461 | Smiley picker: "Smileys du forum" section (GAP-087 remainder of LOT-104) | francoisgn | Section « Smileys du forum » (GAP-087, parité). |
| #476 | Re-capture R50b: a member name survives in a search-hit excerpt | francoisgn | Ré-anonymisation du corpus (sécurité des fixtures). |
| #491 | LOT-113 follow-up: in-topic search filter toggle and `transsearch.php`… | francoisgn | Recherche dans le sujet : filtre et « Résultats suivants » de legacy (GAP-13x, parité). |
| #520 | Fixture kit aliasing drops the empty-slug topic links of R121e | francoisgn | Kit de fixtures. |
| #534 | Fix: a drag with a text selection turns the page (found by the Mac che… | francoisgn | Bug du changement de page par swipe (GAP-071 a, legacy). |
| #591 | Capture (Mac): AQ addition answer after the flood limit (local instance) | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #613 | Capture (Mac): smiley page with all slots filled, filtered list with a… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #616 | Fixture kit: an unknown XML encoding prints its value in a traceback | francoisgn | Kit de fixtures. |
| #663 | [Legacy 4.0.x] iPad / iPhone Duo split view: the right column stays on… | **ezzz** | Issue de l'app legacy (iPad/Duo). |
| #671 | [Legacy 4.0.x] iPhone Duo and large screens: thumb-reach study of the … | **ezzz** | Issue de l'app legacy (iPad/Duo). |
| #675 | Favoris: "Lu" also marks the topic read on the forum, as legacy 4.0.1 … | francoisgn | Comportement legacy présent à la référence (évolution legacy 2fe43da3). |
| #676 | MP list: "Marquer non lu" and "Supprimer" in a row's context menu, as … | francoisgn | Comportement legacy présent à la référence (évolution legacy 2fe43da3). |
| #677 | Reader: "Editer" first in the message menu on one's own messages, as l… | francoisgn | Comportement legacy présent à la référence (évolution legacy 2fe43da3). |
| #678 | Image viewer: SVG images open (rendered), as legacy 4.0.2 (M4) | francoisgn | Comportement legacy présent à la référence (évolution legacy 2fe43da3). |
| #684 | Poll: "Voir les résultats" with its confirmation (forfeits the vote), … | francoisgn | Comportement legacy présent à la référence (évolution legacy 2fe43da3). |
| #708 | Remove the legacy import code and pending lists (LOT-067) after the in… | francoisgn | Nettoyage du code d'import legacy (stockage). |
| #724 | App instability on device: collect crash and hang reports (operator te… | francoisgn | Plantages et blocages sur appareil. |
| #768 | Fixture tooling: anonymize check must refuse markup inside a redacted … | francoisgn | Kit de fixtures. |
| #773 | Clean-up after the 2026-11-10 capture wave: MANIFEST check, corpus.jso… | francoisgn | Outillage du corpus de captures. |
| #791 | MP avatar lookup: cap retries of permanent failures, retry rows left o… | francoisgn | Avatars MP (GAP-230 a, legacy). |
| #800 | Build warnings: unused update result in NotificationLedgerStore, non-S… | francoisgn | Avertissements de compilation. |
| #814 | Capture (Mac): reply refusal on a locked topic | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #815 | Capture (Mac): refusal for a banned account | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #825 | Tables: legacy row height, grey chevrons, no chevron on action rows (M4) | **ezzz** | Tables : hauteur de ligne et chevrons de legacy (parité). |
| #833 | Read the account's posts per page (`topicpp`, profile page 3) for page… | francoisgn | Messages par page du compte (moteur). |
| #851 | Adopt the harness CI rules on slow and hung jobs at the next harness s… | francoisgn | Règles CI du harnais ; le harnais reste. |
| #885 | Fixture kit: REST checks refuse an empty flag bucket and the logged-in… | francoisgn | Kit de fixtures. |
| #893 | Orchestrator cloud/orch: coordination thread (from 2026-11-14) | francoisgn | Fil de coordination de l'orchestrateur (processus gardé). |
| #933 | Compare the image/video halves of the LOT-003-settings oracles (LOT-07… | francoisgn | Oracles images/vidéos (portage). |
| #934 | Flaky reader web tests: a scroll report is lost after a scroll back to… | francoisgn | Tests web du lecteur instables (CI). |
| #967 | Legacy import: the old rehostImages.plist upload history (capture first) | francoisgn | Import legacy de l'historique d'envois (stockage). |
| #1002 | Capture (Mac): AQ feed holding a category-25 item | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #1024 | LOT-131 follow-up: blocklist reconcile, stale plan and held changes wh… | francoisgn | Réconciliation de la liste noire MPStorage (GAP-182 a). |
| #1052 | [Legacy 4.0.x] Security: img3 upload API key hard-coded in the public … | **ezzz** | Sécurité de l'app legacy (clé d'API). |
| #1090 | Fixture anonymizer redacts the forum image host inside color_key as an… | francoisgn | Kit de fixtures. |
| #1100 | Capture (Mac): poll writes not captured yet: new poll topic (nouveau_s… | francoisgn | Sondage : écritures à capturer (LOT-100, comportement legacy 2fe43da3). |
| #1104 | LOT-100 follow-up: poll-specific form error only for a poll field; spe… | francoisgn | Suites de LOT-100 (sondage, legacy 2fe43da3). |
| #1108 | LOT-132 follow-up: Bookmarks iPad selection, detail closed before the … | francoisgn | Suites de LOT-132 Signets (GAP-040 a). |
| #1134 | Release access: operator invited to the HFR+ app in App Store Connect … | francoisgn | Accès App Store Connect pour publier la bêta. |
| #1144 | GlassLeftoversTests: device- and setting-independent switch sample (fo… | francoisgn | Test Liquid Glass (GAP-220/221 a, legacy l'a). |
| #1147 | iPad sidebar root: account button in the pushed category topic list, a… | francoisgn | Bouton compte dans la colonne iPad comme legacy (parité). |
| #1235 | accounts: a session that expires in place is not always reflected in t… | francoisgn | Bug de session (audit qualité). |
| #1242 | reader: a composer open during a root swap (Duo fold, iPad resize) can… | francoisgn | Composer ouvert pendant un pli Duo (Duo dans legacy, audit). |
| #1302 | AQ report and own-report check use the raw account key, legacy sends t… | francoisgn | Signalement AQ avec le nom affiché comme legacy (parité). |
| #1308 | ComposerTouchTargetTests: assert the poll ⊖ glyph stays centred in its… | francoisgn | Test de cible tactile du sondage dans le composer. |
| #1323 | Hosted test: tapping the selected sidebar row re-selects (state leaks … | francoisgn | Tests hébergés (Duo, sidebar). |
| #1331 | App tests: replace count-capped polls (1–5 s budgets) with the shared … | francoisgn | Tests hébergés (Duo, sidebar). |
| #1349 | [Legacy 4.0.x] Profile sheet: « Profil impossible à lire » — forum now… | **ezzz** | Issue de l'app legacy (profil 403). |
| #1368 | Reader: an MP link naming a message of a later page shows page 1 as cu… | francoisgn | Lien MP vers une page ultérieure (moteur, parité). |
| #1373 | MPStorage search marks another member's storage-subject MP read withou… | francoisgn | Effet de bord du moteur MPStorage ; la décision reste à prendre. |
| #1383 | Capture (Mac): profile request with a stale or refused session (403 or… | francoisgn | Capture pour un lot de portage gardé (corpus, oracle). |
| #1391 | Session-change reloads are not coalesced: every `currentSessionChanges… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1396 | Blocklist sync: reconcile and MPStorage edit can call each other witho… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1415 | Avatars downloaded twice on a page read; forum images not shared betwe… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1422 | A reader, profile or category load in flight at a lock ends timedOut o… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1428 | Category lists opened by id (`forum1.php?cat=…`) pay a 301 on a new co… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1435 | Duo tests: the Plus Bookmarks fold case spins an Observation feedback … | francoisgn | Tests hébergés (Duo, sidebar). |
| #1446 | Tests: root hosted tests watch their "nothing happened" checks instead… | francoisgn | Tests hébergés (Duo, sidebar). |
| #1449 | iPad split: « Masquer la liste » button collapses the list column whil… | francoisgn | « Masquer la liste » de legacy (MainWindow.swift:2032-2043 @ 87fe0d1c). |
| #1454 | Topic lists: a final removal failure keeps another row's « Réessayer » | francoisgn | Bug des listes de sujets. |
| #1481 | Flaky test: QualityAlertActionModelTests.aDoubleTapOnCreateSendsOneRep… | francoisgn | Test instable (AQ). |
| #1497 | Reader: a topic page is parsed 3 to 4 times and each message up to 4 m… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1498 | Reader: the page's HTML document is built on the main actor, with one … | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1500 | Settings: no-op UserDefaults writes at every activation, and observers… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1502 | MP avatars: no decoded-image cache, one global refresh counter re-read… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1503 | Smiley and GIF pickers: GIF frames decoded at full size on the main th… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1505 | Network: two URLSessions per transport, so a write POST never reuses t… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1507 | Time to first message: the web view's content process starts only afte… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1508 | Root: a whole RootModel is built and discarded at every RootView pass … | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1509 | Image viewer: each picture is decoded twice, the second time on the ma… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1510 | Topic and MP lists: any model change regroups the page and rebuilds ev… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1516 | Fixtures: anonymize.py check should scan topic titles for extra_pseudo… | francoisgn | Kit de fixtures. |
| #1517 | Settings sync: harden the once-only merge of newly synced keys (#1513 … | francoisgn | Durcissement du store de réglages synchronisé (moteur HFRStorage, qui reste). |
| #1521 | Session-check window: close it on every logged-out answer (search, lis… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1532 | HFR forum code migration (PHP 8.4, API next): follow the « évolutions … | francoisgn | Suivre la migration du code du forum. |
| #1560 | Flaky test: AccessibilitySizeRowTests.aMessageRowIsSpokenInTheSameOrde… | francoisgn | Test instable. |
| #1579 | Reader test: the footer edge probe does not cover an opened blocked me… | francoisgn | Tests hébergés (Duo, sidebar). |
| #1586 | Composer tool row overflows at accessibility sizes when the GIF tool i… | francoisgn | Barre d'outils du composer en grande taille avec GIF (GAP-089, legacy). |
| #1589 | Composer: a bare-link image chip matches inside another chip's BBCode … | francoisgn | Bug des puces d'image du composer. |
| #1590 | Reader: a topic opened again from a list can stay blank (no spinner, n… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1591 | Reader: the first open of a row that carries the canonical path (logge… | francoisgn | Performance (audit M4) sur du code qui reste. |
| #1592 | Performance: one device session for the scenarios that need a hand on … | francoisgn | Mesures de performance sur appareil. |
| #1629 | CI: hosted tests hang on the xcode-27 runner (TopicListRowsHostedTests… | francoisgn | Blocage des tests hébergés en CI. |
| #1655 | Split TopicReaderView.swift: it sits at SwiftLint's 400-line limit | francoisgn | TopicReaderView à la limite SwiftLint. |
| #1688 | Lower the minimum iOS to 26.0 (operator compromise; today 27.0) | **ezzz** | iOS 26 minimum (décision opérateur). |
| #1699 | Reader and topic list: « N / M » page subtitle under the title, as leg… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1700 | Reader: a refresh at the end of the last page finds a new page (legacy… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1701 | Filtered posts: « Voir dans le sujet non filtré – page N » link on eac… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1702 | Poll button: votable vs results-only style and VoiceOver labels, as le… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1703 | In-topic search: keep the last query and add « Effacer » buttons to th… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1704 | Profile: « Favori » / « Retirer » on a member's personal smileys, as l… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1708 | Composer image panel: tap an uploaded image to view it full screen, as… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1712 | Launch: load Favoris then the MP list in the background, as legacy's c… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1713 | Themes: honour stored love and super-favourite colours (theme_*_color_… | francoisgn | Couleurs love et super favori stockées par legacy (parité). |
| #1715 | Lists: a read topic opens at its last post, as legacy's TopicOpenPolic… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1716 | Forum search: result row with « Dernier message correspondant » and « … | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1717 | MP storage: an unreadable storage message turns the storage off with l… | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1718 | Account menu: each account's avatar in the menu rows, as legacy | francoisgn | Avatar de chaque compte dans le menu comme legacy ; à faire avec #1166. |
| #1719 | Image viewer: double-tap zoom checked by hand and by a test | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1720 | Composer: live « N/70 » subject counter and truncation, as legacy | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1721 | Composer: header titles as legacy (« MP à <pseudo> », « Éditer ») | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1722 | Reader: « Réessayer » after a failed quote, as legacy | francoisgn | Parité avec legacy à 87fe0d1c. |
| #1725 | accounts audit follow-up: tests for the erase generation and the loadi… | francoisgn | Tests de l'audit des comptes. |
| #1740 | CI: PR app checks on macos-26 runners (Xcode 26, iOS 26 simulator); iO… | francoisgn | CI des PR sur macos-26 (iOS 26 minimum). |
| #1753 | [Legacy + img3] Ask the img3 operator about a delete endpoint and rete… | francoisgn | Question img3 pour l'app legacy (ezzz). |
| #1767 | Reader header: avatar tap area, wrapped "+" and its test (follow-up of… | francoisgn | En-tête du lecteur (suite de parité). |
| #1781 | Smiley picker: resolve the cell look once, and the missing-image code'… | francoisgn | Sélecteur de smileys (legacy). |
| #1789 | Flaky engine test: HFRBBCodeWriterTests.linearWork wall-clock ratio (8… | francoisgn | Test instable. |
| #1813 | Merge discipline: no merge without an APPROVED verdict on the head (me… | francoisgn | Discipline de fusion (processus gardé). |
| #1814 | Belayline: upgrade the harness from 0.3.0 to the latest release, fix t… | francoisgn | Mise à jour du harnais (gardé). |
| #1843 | Legacy theme: audit every screen against legacy look (ezzz retrouve so… | francoisgn | Audit du thème Legacy, cœur de la parité (le seul rendu après #1900). |
| #1845 | Legacy reader: dark brightness adjusts the classic header grey, as leg… | francoisgn | Luminosité sombre de legacy (GAP-144 a). |
| #1854 | SectionFoldChevron follow-ups: legacy pointer differences, ternary che… | francoisgn | Suites de SectionFoldChevron (parité). |
| #1880 | Capture mode: the upload-history eraser still reaches the real history… | francoisgn | Mode capture (gardé par #1909). |
| #1891 | Flaky: LegacyImporterErasedTests « forget waits for the run in progres… | francoisgn | Test instable. |
| #1898 | Remove the Expérimental menu and every option behind it | francoisgn | Issue du reset de parité. |
| #1899 | Remove the seasonal themes | francoisgn | Issue du reset de parité. |
| #1900 | Remove the theme picker and every theme but Legacy | francoisgn | Issue du reset de parité. |
| #1901 | Remove the additional app icons, back to legacy's icon picker | francoisgn | Issue du reset de parité. |
| #1902 | One stylesheet: legacy's, and no custom-theme rules | francoisgn | Issue du reset de parité. |
| #1903 | Remove every setting legacy's Réglages does not have | francoisgn | Issue du reset de parité. |
| #1904 | Remove gestures legacy does not have | francoisgn | Issue du reset de parité. |
| #1905 | Remove the README header and publication images | francoisgn | Issue du reset de parité. |
| #1906 | Triage the issues: close what is not 1:1 parity | francoisgn | Issue du reset de parité. |
| #1907 | Open the rollback-to-parity issues from the gap registers | francoisgn | Issue du reset de parité. |
| #1909 | Documentation and diagrams after the reset | francoisgn | Issue du reset de parité. |
| #1910 | Copyright headers and authorship notes in the engine | francoisgn | Issue du reset de parité. |
| #1911 | Parity reset: back to HFR+ 1:1 for the first beta | francoisgn | Parapluie du reset de parité. |

### KEEP-REWORK — À garder, périmètre à revoir (20)

| # | Titre | Auteur | Raison |
|---|---|---|---|
| #251 | LOT-161: Release pipeline: archive and TestFlight upload | francoisgn | Le script Mac de publication part avec #1909 ; garder le lot pour la numérotation et la publication TestFlight de la bêta (Xcode Cloud, #1134). |
| #337 | Mac capture backlog for the quota reset (ordered, with what each captu… | francoisgn | Retirer de la liste les captures des lots fermés (ex. #1546). |
| #673 | Legacy oracle exporter: move to the 2fe43da3 reference (keep 2440d79 r… | francoisgn | Viser la référence 87fe0d1c, plus 2fe43da3. |
| #722 | VoiceOver: announce a failed list load | francoisgn | Annoncer l'échec sur la ligne d'erreur de legacy (#1309), pas sur le bandeau actuel. |
| #880 | GIF panel: use the system search field (.searchable), as the smiley pi… | francoisgn | Champ du panneau GIF : viser le champ de legacy (GAP-089), pas l'alignement sur .searchable. |
| #1050 | [Legacy 4.0.x + SwiftHFR] Composer: delete an uploaded image from the … | **ezzz** | Garder pour l'app legacy ; la moitié SwiftHFR est une évolution, après la bêta. |
| #1135 | Store listing and screenshots for the first TestFlight and App Store r… | francoisgn | Fiche et captures du 1:1 seulement (sans thèmes ni nouveautés). |
| #1166 | Account menu: the current account is marked by an item icon, so one ro… | francoisgn | Viser la ligne de legacy (avatar en icône, coche après le nom, AccountMenuViews.swift:15-25), pas un Picker HIG ; à faire avec #1718. |
| #1274 | [Legacy 4.0.x + SwiftHFR] Composer: pick and upload several photos at … | **ezzz** | Garder pour l'app legacy ; la moitié SwiftHFR est une évolution, après la bêta. |
| #1309 | Lists, profile, reader: loading / empty / error states vs legacy's inl… | francoisgn | La décision est prise : les lignes en ligne de legacy (MainWindow.swift:160-169 @ 87fe0d1c). |
| #1381 | App Store visuals for ezzz: screenshots, captions and preview set befo… | francoisgn | Visuels du 1:1 pour ezzz, sans thèmes, hors ligne ni bannière du README (#1905). |
| #1471 | Device test session: every on-device check owed by merged work (checkl… | francoisgn | Rayer les vérifications des fonctions retirées par #1898–#1904. |
| #1501 | Themed lists: the theme's colours are rebuilt about five times per row… | francoisgn | Retirer la partie couleurs des thèmes galerie (#1900) ; garder le coût du format de date par ligne. |
| #1553 | Duplicates · Bookmarks and Alertes Qualitay on the shared list pieces … | francoisgn | Viser les états en ligne de legacy (#1309) sur les composants partagés. |
| #1570 | Flaky app tests on CI: ComposerPlacementTests (docked) and ReaderCover… | francoisgn | Garder le test Duo ; le cas « docked » part avec #1898. |
| #1669 | iPhone 17e (390 pt): composer floating buttons off-screen at accessibi… | francoisgn | Garder les cas 390 pt ; le cas modern: true part avec #1898. |
| #1687 | Tester feedback 2026-12-06: checklist of every point | **ezzz** | Rayer les points qui sont des évolutions ; garder les points de parité. |
| #1726 | Account deletion: HFR « Données personnelles » page and a mail to HFR,… | francoisgn | Garder la voie de legacy seulement : « Supprimer mon compte » ouvre un mail (GAP-166). |
| #1742 | Mixed-kind deep quote nesting: renderer pair through apercu.php, and q… | francoisgn | Garder la vérification du code de citation ; retirer la paire du moteur de rendu (aperçu M5). |
| #1806 | Move the default group-MP ⚑ flag code out of Experimental/MPDarkTopic … | francoisgn | Sortir le drapeau ⚑ MP de groupe par défaut d'Experimental avant ou dans #1898. |

### CLOSE-COVERED — À fermer, couvert par une issue de suppression (45)

| # | Titre | Auteur | Couvert par | Raison |
|---|---|---|---|---|
| #561 | Reset the third-party notices (N1) in Settings | francoisgn | #1903 | Réinitialiser les avis tiers dans Réglages : réglage absent de legacy. |
| #635 | UX-11: Survey form, security and privacy review, restricted launch | **ezzz** | #1909 | Outil d'enquête UX dans tooling/ux-survey, retiré par #1909 (sauf si #628 la garde). |
| #753 | iPhone: picking Plus sombre / Noir OLED pops Réglages › Thème back to … | francoisgn | #1903 | « Plus sombre / Noir OLED » absents de legacy (GAP-145 : Clair/Sombre seulement). |
| #765 | LOT-173 follow-up: full rollback of a failed switch-on, test of the ch… | francoisgn | #1903 | Synchro des comptes dans iCloud (LOT-173, GAP-168 b·operator), réglage absent de legacy. |
| #863 | ADR 0013 and SettingKey docs: app_lock_* rows, icon_previous wording (… | francoisgn | #1903 | Lignes app_lock_* (verrou, GAP-169 b·operator) et icône précédente (#1901) : code retiré. |
| #907 | Backup restore test: a script that restores the tracker from the mirro… | francoisgn | #1909 | Test de restauration depuis l'archive du miroir, retirée par #1909. |
| #941 | Changelog: parity rows in « Nouveautés » (rows 96, 594), stale header … | francoisgn | #1909 | « Nouveautés » et CHANGELOG-LEGACY (ledger) retirés par #1909 ; à 1:1 il n'y a plus d'écart à annoncer. |
| #982 | Docs: align MAC-SESSIONS and AGENTS §7 wording with checks sent to the… | francoisgn | #1909 | MAC-SESSIONS fait partie des docs retirées par #1909. |
| #1025 | LOT-166 follow-up: a held packing should survive its scene leaving the… | francoisgn | #1899 | Emballage Noël (LOT-166, saisonnier). |
| #1149 | Report deck: one slide for the end-of-M4 audits (status, findings, clo… | francoisgn | #1909 | Deck de rapport (tooling/roadmap/weekly), retiré par #1909. |
| #1164 | Experimental Recherche tab: an ordinary tab left of Plus, not the syst… | francoisgn | #1898 | Onglet Recherche expérimental. |
| #1215 | Theme engine: remove the dead `readerAlternate` contrast pair (the rea… | francoisgn | #1900 | Paire de contraste du moteur de thèmes. |
| #1288 | Report deck: « since the previous report » deltas undercount (PRs +8 s… | francoisgn | #1909 | Deck de rapport (tooling/roadmap/weekly), retiré par #1909. |
| #1313 | ListLookHostedTests: the dense test hard-codes a 402 pt width and fail… | francoisgn | #1898 | Test du look « Lignes denses » (réglage expérimental). |
| #1352 | Shared destructive buttons in themed rows keep the system red (follow-… | francoisgn | #1900 | Boutons destructifs dans les thèmes galerie. |
| #1370 | Themes Swift and Rétro 5250: engine tokens, unbuilt look and the AX5/r… | francoisgn | #1900 | Thèmes Swift et Rétro 5250. |
| #1378 | Modern composer: the six-line floor of the card's cap can make it tall… | francoisgn | #1898 | Composer moderne (expérimental). |
| #1399 | « Thème » preview: the dark quote in the accent is below 4.5:1 (2.24:1… | francoisgn | #1900 | Aperçu de l'écran « Thème ». |
| #1402 | hygiene.py: a PR's « Refs #N » is read as a claim of #N | francoisgn | #1909 | hygiene.py est dans tooling/roadmap, retiré par #1909. |
| #1407 | LOT-161 follow-ups: run the release-script safety tests in CI, three d… | francoisgn | #1909 | Tests du script de publication, retiré par #1909. |
| #1425 | Account sync: the shared copy can end with no main account, and a newe… | francoisgn | #1903 | Synchro des comptes dans iCloud (LOT-173, GAP-168 b·operator), réglage absent de legacy. |
| #1430 | UX survey: a rights erasure leaves the pseudo in the database file, in… | francoisgn | #1909 | Outil d'enquête UX dans tooling/ux-survey, retiré par #1909 (sauf si #628 la garde). |
| #1431 | UX survey: refuse to start with a weak UX_CODE_ACCES and log whether a… | francoisgn | #1909 | Outil d'enquête UX dans tooling/ux-survey, retiré par #1909 (sauf si #628 la garde). |
| #1432 | UX survey: the relay's own logs can hold respondents' addresses, align… | francoisgn | #1909 | Outil d'enquête UX dans tooling/ux-survey, retiré par #1909 (sauf si #628 la garde). |
| #1433 | UX survey: warn when the trusted proxy sends no usable client address | francoisgn | #1909 | Outil d'enquête UX dans tooling/ux-survey, retiré par #1909 (sauf si #628 la garde). |
| #1440 | Noël art: derive.swift crops one row too low (bottom outline lost) | francoisgn | #1899 | Décor saisonnier. |
| #1461 | Fête nationale: the 1.5 pt dark-scheme rim is under 3:1 past 0.33 pt | francoisgn | #1899 | Décor saisonnier. |
| #1476 | Grouped lists: 1 px unpainted seam between rows at fractional heights … | francoisgn | #1900 | Joint visible avec les thèmes plats et le contour de groupe. |
| #1490 | Flaky test: AppThemeStabilityTests « style off is pixel identical » fa… | francoisgn | #1900 | Test de stabilité du modificateur de thème. |
| #1491 | Themes: backdrop geometry follow-ups (Noël abusé unknown insets, probe… | francoisgn | #1899 | Décor saisonnier. |
| #1512 | Themed rows: only .primary/.secondary are themed; document it and fix … | francoisgn | #1900 | Lignes des thèmes galerie. |
| #1575 | Modern composer on the iPhone Duo: ComposerCardLayout assumes a 54 pt … | francoisgn | #1898 | Composer moderne (expérimental). |
| #1580 | Modern composer: a pushed reader can be swiped away under its docked c… | francoisgn | #1898 | Composer moderne (expérimental). |
| #1605 | App Store upload: check ITMS-90892 (iPad 152 px) for the 33 alternate … | francoisgn | #1901 | ITMS-90892 pour les 33 icônes alternatives retirées. |
| #1647 | CI: follow-ups of the Mac CI gate hardening (#1645 round 3 Lows) | francoisgn | #1909 | mac-ci.sh et la porte Mac, retirés par #1909. |
| #1656 | CI: mac-ci.sh --post re-runs the failed gate jobs of the head, so a Ma… | francoisgn | #1909 | mac-ci.sh et la porte Mac, retirés par #1909. |
| #1664 | Theme « OG gris »: system secondary text under 4.5:1 on the mid-grey r… | francoisgn | #1900 | Contraste des thèmes OG gris / Swift / Rétro. |
| #1665 | Themes: a flagged row's secondary text under 4.5:1 on its tint pill (S… | francoisgn | #1900 | Contraste des thèmes OG gris / Swift / Rétro. |
| #1676 | Test the screen fill across a split collapse/expand after a theme chan… | francoisgn | #1900 | Remplissage d'écran après changement de thème. |
| #1757 | Mac gate: name the dev-swift command on a push run | francoisgn | #1909 | mac-ci.sh et la porte Mac, retirés par #1909. |
| #1760 | CI: scripts/mac-ci.sh validates on iOS 27 while the PR job moved to iO… | francoisgn | #1909 | mac-ci.sh et la porte Mac, retirés par #1909. |
| #1818 | Docs: parity matrix cells stale after #1790 (refresh haptics), and leg… | francoisgn | #1907 | Matrice de GAP-LEGACY : les écarts restants deviennent des issues de #1907. |
| #1833 | Thème screen too complicated: theme choice first, essential options be… | **ezzz** | #1900 | Écran « Thème » : plus de sélecteur de thème. |
| #1885 | NoelTitleArtTests: rendered-title pixel test fails on the hosted iOS 2… | francoisgn | #1899 | Décor saisonnier. |
| #1888 | Docs: the mirror is now private | francoisgn | #1909 | Doc sur le miroir, retiré par #1909. |

### CLOSE-OUT — À fermer, hors parité 1:1 (73)

| # | Titre | Auteur | Raison |
|---|---|---|---|
| #145 | FEAT-001: Home / À suivre | francoisgn | Évolution FEAT-001 (Accueil « À suivre », GAP-016 b·operator), hors 1:1 ; doublon de son lot M5. |
| #146 | FEAT-002: Page navigator | francoisgn | Évolution FEAT-002 (navigateur de pages, GAP-061 b), hors 1:1 ; doublon de son lot M5. |
| #147 | FEAT-003: Honest list paging | francoisgn | Évolution FEAT-003 (pagination « honnête »), hors 1:1 ; doublon de son lot M5. |
| #148 | FEAT-004: Page scrubber | francoisgn | Évolution FEAT-004 (scrubber, GAP-062 b), hors 1:1 ; doublon de son lot M5. |
| #149 | FEAT-005: Vérifier HFR App Intent | francoisgn | Évolution FEAT-005 (App Intent, GAP-193 b), hors 1:1 ; doublon de son lot M5. |
| #150 | FEAT-006: Quote tray and quick-reply bar | francoisgn | Évolution FEAT-006 (plateau de citations, GAP-073 b), hors 1:1 ; doublon de son lot M5. |
| #151 | FEAT-007: Nouveau banner | francoisgn | Évolution FEAT-007 (bandeau « Nouveau »), hors 1:1 ; doublon de son lot M5. |
| #152 | FEAT-008: Uniform swipes | francoisgn | Évolution FEAT-008 (swipes uniformes, GAP-029 b), hors 1:1 ; doublon de son lot M5. |
| #153 | FEAT-009: Session expiry sheet | francoisgn | Évolution FEAT-009 (feuille d'expiration, GAP-101 b), hors 1:1 ; doublon de son lot M5. |
| #154 | FEAT-010: Appearance | francoisgn | Évolution FEAT-010 (apparence, OLED, compact), hors 1:1 ; doublon de son lot M5. |
| #156 | FEAT-012: Emoji refusal with smiley suggestion | francoisgn | Évolution FEAT-012 (refus d'emoji, GAP-095 b), hors 1:1 ; doublon de son lot M5. |
| #157 | FEAT-013: Preview before send | francoisgn | Évolution FEAT-013 (aperçu, GAP-094 b), hors 1:1 ; doublon de son lot M5. |
| #159 | FEAT-015: State restoration | francoisgn | Évolution FEAT-015 (restauration d'état, GAP-013 b·operator), hors 1:1 ; doublon de son lot M5. |
| #160 | FEAT-016: iPhone Duo / iPad columns | francoisgn | Évolution FEAT-016 (colonnes Duo/iPad au-delà du split legacy), hors 1:1 ; doublon de son lot M5. |
| #161 | FEAT-017: Continuous scrolling | francoisgn | Évolution FEAT-017 (défilement continu, GAP-072 b), hors 1:1 ; doublon de son lot M5. |
| #162 | FEAT-018: On t'a cité | francoisgn | Évolution FEAT-018 (« On t'a cité », GAP-195 b), hors 1:1 ; doublon de son lot M5. |
| #164 | FEAT-020: Opening HFR links in the app | francoisgn | Évolution FEAT-020 (liens universels, GAP-012 b), hors 1:1 ; doublon de son lot M5. |
| #165 | FEAT-021: iPad keyboard shortcuts | francoisgn | Évolution FEAT-021 (raccourcis, Spotlight, GAP-014/015 b), hors 1:1 ; doublon de son lot M5. |
| #166 | Roadmap: SwiftHFR M1 · MVP (first usable build, login, reading, reply,… | francoisgn | Tableau M1 à 100 %, remplacé par #1911. |
| #201 | LOT-110: Page navigator | francoisgn | LOT-110, lot M5 en attente (GAP-061 b) : évolution, hors 1:1. |
| #203 | LOT-112: Page scrubber | francoisgn | LOT-112, lot M5 en attente (GAP-062 b) : évolution, hors 1:1. |
| #228 | LOT-138: Universal links, share and clipboard | francoisgn | LOT-138, lot M5 en attente (GAP-012 b) : évolution, hors 1:1. |
| #231 | LOT-141: 'Vérifier HFR' App Intent | francoisgn | LOT-141, lot M5 en attente (GAP-193 b) : évolution, hors 1:1. |
| #232 | LOT-142: Session expiry sheet | francoisgn | LOT-142, lot M5 en attente (GAP-101 b) : évolution, hors 1:1. |
| #233 | LOT-143: Home 'À suivre' (MPs, super favourites, favourites, flags) | francoisgn | LOT-143, lot M5 en attente (GAP-016 b·operator) : évolution, hors 1:1. |
| #234 | LOT-144: Home: AQ section, sidebar entry and start-screen setting | francoisgn | LOT-144, lot M5 en attente (GAP-016 b·operator) : évolution, hors 1:1. |
| #235 | LOT-145: State restoration per scene | francoisgn | LOT-145, lot M5 en attente (GAP-013 b·operator) : évolution, hors 1:1. |
| #238 | LOT-148: Continuous scrolling (option) | francoisgn | LOT-148, lot M5 en attente (GAP-072 b) : évolution, hors 1:1. |
| #239 | LOT-149: Keyboard shortcuts | francoisgn | LOT-149, lot M5 en attente (GAP-014 b) : évolution, hors 1:1. |
| #240 | LOT-150: Spotlight for read topics | francoisgn | LOT-150, lot M5 en attente (GAP-015 b) : évolution, hors 1:1. |
| #241 | LOT-151: Emoji refusal with smiley suggestion | francoisgn | LOT-151, lot M5 en attente (GAP-095 b) : évolution, hors 1:1. |
| #242 | LOT-152: Preview before send | francoisgn | LOT-152, lot M5 en attente (GAP-094 b) : évolution, hors 1:1. |
| #243 | LOT-153: Quote tray and quick-reply bar | francoisgn | LOT-153, lot M5 en attente (GAP-073 b) : évolution, hors 1:1. |
| #244 | LOT-154: 'On t'a cité' (posts quoting me) | francoisgn | LOT-154, lot M5 en attente (GAP-195 b) : évolution, hors 1:1. |
| #310 | Shared MPStorage namespace spec with the Android app: allowlist (and s… | francoisgn | Espace MPStorage partagé avec une autre app et liste blanche en iCloud KVS (GAP-184 b·operator) : évolution. |
| #324 | Roadmap: SwiftHFR post-MVP (M2 read & reply complete, M3 engine comple… | francoisgn | Tableau M2–M4 remplacé par #1911 ; ses lots M5 sont fermés. |
| #379 | Roadmap M5: UX evolutions (proposal, needs contributors' agreement) | francoisgn | Feuille de route M5 : les évolutions viennent après la bêta, rien ne reste planifié. |
| #415 | LOT-175: Delete the first post of a topic (M5) | francoisgn | LOT-175, lot M5 en attente (GAP-097 b) : évolution, hors 1:1. |
| #417 | LOT-177: Uniform swipe set in every list (FEAT-008) (M5) | francoisgn | LOT-177, lot M5 en attente (GAP-029 b, UXD-08) : évolution, hors 1:1. |
| #418 | LOT-178: 'Nouveau' banner (M5) | francoisgn | LOT-178, lot M5 en attente (UXD-11) : évolution, hors 1:1. |
| #420 | LOT-180: Theme selection sub-menu with live preview; accent hue slider… | francoisgn | LOT-180, lot M5 en attente (GAP-146 b, thèmes) : évolution, hors 1:1. |
| #421 | LOT-181: MP group members (M5) | francoisgn | LOT-181, lot M5 en attente (GAP-118 b) : évolution, hors 1:1. |
| #422 | LOT-182: MP: several recipients and entries from profiles (M5) | francoisgn | LOT-182, lot M5 en attente (UXD-20) : évolution, hors 1:1. |
| #423 | LOT-183: AQ first-use notice (M5) | francoisgn | LOT-183, lot M5 en attente (moitié (b) de LOT-134) : évolution, hors 1:1. |
| #447 | App: use the iCloud-synced settings store (LOT-172 wiring) | **ezzz** | Branchement de la synchro iCloud des réglages, jamais livré (GAP-141/184 b·operator) : évolution. |
| #449 | LOT-184: On-demand « aperçu HFR » through POST /apercu.php (HFRClient … | francoisgn | LOT-184, lot M5 en attente (aperçu HFR, M5) : évolution, hors 1:1. |
| #501 | Quote selection: match a selection that spans formatting tags in Quote… | francoisgn | Amélioration optionnelle M5 ; l'issue dit le comportement à parité. |
| #509 | M5: fine-grained MP notifications (global / one-to-one / group MP) and… | francoisgn | Étude/évolution M5. |
| #513 | M5: image viewer, hi-res behind thumbnails on more hosts, progressive … | francoisgn | Étude/évolution M5. |
| #545 | M4 · Liquid Glass and iOS 27 HIG (incl. iPhone Duo): umbrella | francoisgn | Parapluie M4 rempli sauf ses docs M5 (#1729), devenues sans objet. |
| #546 | M5 study: Live Activities and Dynamic Island (MP, offline save, live t… | francoisgn | Étude/évolution M5. |
| #547 | M5 study: Home Screen / Lock Screen widgets and Control Center control… | francoisgn | Étude/évolution M5. |
| #619 | M5 study: native macOS version of the app (SwiftUI, shared HFRKit engi… | **ezzz** | Étude M5 (version macOS) : évolution. |
| #624 | M5: Reader, highlight posts that carry a quality alert (AQ) | **ezzz** | Évolution M5 en attente. |
| #625 | M5: Reply at the bottom of a topic, messaging-app style | **ezzz** | Évolution M5 en attente. |
| #627 | M5: Filter posts, easier to find and trigger | **ezzz** | Évolution M5 en attente. |
| #689 | LOT-187: Cache clearing in the settings (M5) | francoisgn | LOT-187, lot M5 en attente (moitié (b) de LOT-120) : évolution, hors 1:1. |
| #693 | M4 · UX behaviour consistency across sections: matrix, shared state co… | francoisgn | Parapluie M4 rempli sauf docs ; la matrice de parité passe aux issues de #1907. |
| #694 | M5 · Cross-cutting components: unified search, haptics, Phase 5 design… | francoisgn | Étude/évolution M5. |
| #796 | LOT-097 renderer: gaps left by the batch 2 previews (quote shape, quot… | francoisgn | Moteur de rendu LOT-097 pour l'aperçu LOT-152 (M5, GAP-094 b). |
| #846 | Offline reading by topic: flag to end, page and size caps, 72 h expiry… | francoisgn | Lecture hors ligne par sujet, M5 en attente : évolution. |
| #1159 | Topic lists (default row): the flag type (Favori / Drapeau / Lu) is sh… | francoisgn | Amélioration HIG en attente qui s'écarte de legacy. |
| #1165 | Forum search screen: a plain text field (no search icon, no clear butt… | francoisgn | Amélioration HIG en attente qui s'écarte de legacy. |
| #1170 | Reader: the message « + » button is a fixed 16 px glyph that ignores D… | francoisgn | Amélioration HIG en attente qui s'écarte de legacy. |
| #1171 | Reduce Motion: the reader's end-of-page bar change and the composer's … | francoisgn | Legacy anime pareil (aucun Reduce Motion à 87fe0d1c) ; le composer moderne part avec #1898. |
| #1216 | Reader: night accent and links under 4.5:1 on the legacy grey for many… | francoisgn | Contraste de l'accent : changer les couleurs s'écarterait du rendu legacy (GAP-146). |
| #1220 | Reader: the default light accent (cyan) is under 4.5:1 on the light su… | francoisgn | Accent cyan par défaut de legacy ; le thème Doux part avec #1900. |
| #1264 | Sheets with typed text: answer a swipe-down attempt with the discard q… | francoisgn | Question d'abandon au swipe-down sur les feuilles : évolution (deliberate-gap). |
| #1545 | Edit my forum profile in the app: avatar, signature, configuration, pe… | francoisgn | Édition du profil forum, M5 : évolution. |
| #1546 | Capture: HFR profile edit form, every page and each write (user2), for… | francoisgn | Capture pour #1545 (M5). |
| #1583 | Hosted tests for TitlePromptSheet: « Créer » off on a problem, discard… | francoisgn | Teste une feuille que legacy n'a pas (alerte à champ, GAP-068 b·operator) ; le retour relève de #1907. |
| #1729 | Docs: finish the M4 umbrellas #545 and #693 (M5 rows, parity-gate matr… | francoisgn | Docs des parapluies #545/#693 : leurs lignes M5 n'ont plus d'objet. |
| #1732 | Favoris swipe (M5): bring back the super favourite as a second swipe a… | francoisgn | Super favori en swipe, M5 : évolution (cf. #417). |

### ASK — À trancher (1)

| # | Titre | Auteur | Raison |
|---|---|---|---|
| #628 | UX survey: umbrella and tracking board | **ezzz** | Enquête UX (outil dans tooling/ux-survey, retiré par #1909) : continue-t-elle après le reset ? |

## 3. Doublons et recouvrements

- FEAT-001 à FEAT-021 (#145–#165) doublent leurs lots M5 : #145↔#233/#234, #146↔#201, #148↔#203, #149↔#231, #150↔#243, #151↔#418, #152↔#417, #153↔#232, #154↔#420, #156↔#241, #157↔#242, #159↔#235, #161↔#238, #162↔#244, #164↔#228, #165↔#239/#240. Tous fermés ensemble.
- #1732 recoupe #417 (super favori en swipe).
- #1166 et #1718 portent sur le même menu des comptes : un seul PR.
- #1309, #1553 et #722 visent les mêmes états de liste (lignes en ligne de legacy).
- #1135 et #1381 recoupent la matière de publication (fiche, captures).
- #105 (bug) et #438 (capture) portent sur le même décodage d'entités AQ RSS ; #131 (formulaire) et #814 (réponse) sur le sujet verrouillé ; #1349 (legacy) et #1383 (capture) sur le profil 403 : liés, pas doublons.

## 4. Trackers et parapluies

| # | Titre | Auteur | À faire |
|---|---|---|---|
| #166 | Roadmap M1 · MVP | francoisgn | Fermer : M1 à 100 %, remplacé par #1911. |
| #324 | Roadmap post-MVP (M2–M4) | francoisgn | Fermer : #1911 devient le tableau ; ses lots M5 sont fermés. |
| #379 | Roadmap M5 | francoisgn | Fermer : rien d'évolution ne reste planifié. |
| #545 | Parapluie M4 Liquid Glass | francoisgn | Fermer : critères remplis sauf docs M5 (#1729), sans objet. |
| #693 | Parapluie M4 cohérence | francoisgn | Fermer : la matrice passe aux issues de #1907 ; #1309 et #1553 restent. |
| #628 | Enquête UX (parapluie) | **ezzz** | À trancher avec ezzz (voir ASK) ; ses lots suivent. |
| #893 | Fil de l'orchestrateur | francoisgn | Garder (coordination, processus gardé). |
| #1687 | Retours testeurs 2026-12-06 | **ezzz** | Garder, rayer les points qui sont des évolutions. |
| #1471 | Vérifications sur appareil | francoisgn | Garder, rayer celles des fonctions retirées. |
| #337 | Captures Mac à faire | francoisgn | Garder, retirer les captures des lots fermés (#1546). |
| #1911 | Reset de parité | francoisgn | Garder : c'est la feuille de route. |
