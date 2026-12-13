# Tri des 307 issues ouvertes de francoisgn/ios-app_swift_HFR : retours à legacy venus d'ezzz

Lecture seule, 2026-12-13. Rien n'a été posté, modifié, étiqueté ni fermé. Sources : corps et commentaires des issues (API GitHub), `origin/plan` (TRIAGE-ezzz-issues.md, ROLLBACKS-ezzz.md), code `origin/dev-swift`.

## Décompte

| Verdict | Nombre |
|---|---|
| CLOSE-EZZZ-LEGACY (Fermer : vient d'ezzz, UI, retour à legacy) | 3 |
| CLOSE-COVERED (Fermer : couverte par une décision (#1026 / #1034)) | 9 |
| ASK (À trancher par l'opérateur) | 2 |
| KEEP (Garder) | 293 |
| **Total** | **307** |

## Points d'attention

- **Le compte `ezzz` n'est pas toujours ezzz en personne.** Les commentaires et issues de ce compte sont souvent écrits par des sessions d'agent « pour le PO (Bruno) » ou « pour l'opérateur » (ex. `/claim mac/ux11-sonnet` sur #401, « For the steward » sur #132). « Ouverte par ezzz » reste la preuve demandée, mais #977, #978 et #980 portent aussi un feu vert écrit par francoisgn le 2026-12-09.
- **Le testeur du 2026-12-06 est ezzz** (checklist #916 ouverte par lui ; commentaires « Tester feedback, 2026-12-06 » du compte ezzz sur #458 et #496). La plupart de ses issues filles sont déjà fermées : il reste #917, #458, #496, #977, #978, #980.
- **Retours sur l'iPhone Duo = francoisgn** : le PO a répondu « no real iPhone Duo » (réponse D5 sur #394). #989 et #996 (« as legacy », `beta-test finding`) viennent donc de l'opérateur : gardées.
- **Issues « as legacy » qui ne viennent pas d'ezzz** : la porte de parité LOT-164 (#254) a ouvert #923 à #945 et le balayage #655 a ouvert #421 à #428 et #784. Aucune trace d'ezzz, donc gardées ; certaines sont purement visuelles (#923, #926, #939, #941, #944, aussi #718 et #937) et méritent un regard de l'opérateur pour la direction HFR β.
- **Issues de release bâties sur la fiche HFR+ d'ezzz** (#216, #220, #621, #622, #744) et suites de bascule qui attendent ezzz (#109) : gardées par la règle, mais probablement caduques depuis l'identité propre de HFR β (#1019, #1023).
- **Aucune issue ouverte ne relève de #1034** (chemin du composer legacy) : les issues du composer ouvertes concernent le composer moderne ou le comportement commun.

## CLOSE-EZZZ-LEGACY (3)

| # | Titre | Ouverte par | Origine ezzz/HFRnow | Raison et preuve |
|---|---|---|---|---|
| #496 | Tables: legacy row height, grey chevrons, no chevron on action rows (M4) | ezzz | #825 | Hauteur de ligne, chevrons gris et lignes d'action « comme legacy » (tableaux, Plus) — Ouverte par ezzz (ezzz/HFRnow#825) ; commentaires ezzz du 2026-11-14 et « Tester feedback, 2026-12-06 : rows taller, as in legacy » ; cloud/orch (#529) : « ezzz asked for 1:1 legacy parity in M4 (… #825) » |
| #916 | Tester feedback 2026-12-06: checklist of every point | ezzz | #1687 | Liste de contrôle des retours testeur, presque tous « as legacy » (polices, marges, haptique, smileys, Thème…) — Ouverte par ezzz (ezzz/HFRnow#1687) ; ses lignes encore ouvertes ici sont triées à part (#917 garder, #458 ASK, #977, #978, #980) |
| #977 | Reader end of page: « Page suivante » and « Actualiser » prominent, as legacy… | ezzz | #1830 | Boutons « Page suivante » / « Actualiser » en accent en fin de page, retour au style legacy (annule #965) — Ouverte par ezzz (ezzz/HFRnow#1830), « after reviewing what was merged for the tester feedback (checklist #1687) » ; feu vert de francoisgn le 2026-12-09 sous le régime de parité |

## CLOSE-COVERED (9)

| # | Titre | Ouverte par | Origine ezzz/HFRnow | Raison et preuve |
|---|---|---|---|---|
| #691 | Reader: night accent and links under 4.5:1 on the legacy grey for many slider… | francoisgn | #1216 | Contraste de l'accent de nuit selon la teinte du curseur, sur le gris legacy — Le curseur de teinte et le gris #2E2F33 n'existent que sous Legacy (`themeVariants == nil`) → #1026 ; Swift passe à 4 teintes fixes (#1027) |
| #692 | Reader: the default light accent (cyan) is under 4.5:1 on the light surfaces,… | francoisgn | #1220 | Accent cyan par défaut (formule legacy `dayTint`) sous 4,5:1 — Accent du curseur legacy, propre au thème Legacy → #1026 / #1027 |
| #756 | « Thème » preview: the dark quote in the accent is below 4.5:1 (2.24:1 at 240°) | francoisgn | #1399 | Aperçu « Thème » : citation dans l'accent du curseur sous 4,5:1 — Aperçu du curseur de teinte du thème Legacy → #1026 / #1027 |
| #980 | Thème screen too complicated: theme choice first, essential options below, cl… | ezzz | #1833 | Écran Thème trop compliqué : la complexité vient des seuls thèmes Legacy (curseur d'accent, style sombre) — Ouverte par ezzz (ezzz/HFRnow#1833) ; décision 2026-12-09 : « only ezzz's Legacy themes bring complexity » → #1026, #1027, #1028 |
| #982 | Legacy theme: no « Style du thème clair » and no seasonal overlay | francoisgn | #1842 | Thème Legacy sans « Style du thème clair » ni décor saisonnier — Travail du thème Legacy (« as bare as ezzz's app ») → #1026 |
| #983 | Legacy theme: audit every screen against legacy look (ezzz retrouve son thème) | francoisgn | #1843 | Audit de chaque écran sous le thème Legacy — « Go pour toutes les modifications pour que ezzz retrouve son thème » (2026-12-09) → #1026 |
| #984 | Legacy reader: dark brightness adjusts the classic header grey, as legacy | francoisgn | #1845 | Lecteur Legacy : luminosité sombre sur le gris d'en-tête classique — Sous-issue de l'audit Legacy (« ezzz retrouve son thème ») → #1026 |
| #985 | Legacy theme: dark brightness slider reaches Catégories, Favoris and topic-li… | francoisgn | #1846 | Thème Legacy : curseur de luminosité sombre sur Catégories, Favoris, listes — Sous-issue de #983 (« As ezzz using the Legacy theme… ») → #1026 |
| #987 | Legacy theme: pin colour and unread-pages capsule as legacy | francoisgn | #1848 | Thème Legacy : couleur de l'épingle et capsule des pages non lues — Sous-issue de #983 (« As ezzz using the Legacy theme… ») → #1026 |

## ASK (2)

| # | Titre | Ouverte par | Origine ezzz/HFRnow | Raison et preuve |
|---|---|---|---|---|
| #458 | iPhone: picking Plus sombre / Noir OLED pops Réglages › Thème back to the Plu… | francoisgn | #753 | Bug : choisir un style sombre ramène Réglages › Thème à la racine de Plus — Rapport d'ezzz (« Reconfirmed 2026-11-14 », « Still seen, tester feedback 2026-12-06 ») ; c'est un bug, pas un retour legacy, mais son déclencheur (style sombre) est propre au thème Legacy : fermer après #1026 ou garder pour les autres réglages ? |
| #978 | Reader title: legacy « Page x / y » line, and a tap on the title opens the pa… | ezzz | #1831 | Ligne « Page x / y » legacy sous le titre du lecteur + tap sur le titre qui ouvre la feuille de page — Ouverte par ezzz (ezzz/HFRnow#1831), suite des retours testeur ; mais le tap sur le titre est un ajout de francoisgn (2026-12-09) et remplace la bulle retirée : garder pour HFR β ? |

## KEEP (293)

| # | Titre | Ouverte par | Origine ezzz/HFRnow | Raison et preuve |
|---|---|---|---|---|
| #71 | check and fix: AQ RSS: decode HTML entities in titles, authors and comments | francoisgn | #105 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #76 | Capture (Mac): Maintenance page (home, lists) | francoisgn | #110 | Capture / fixtures, moteur — Pas d'UI legacy |
| #77 | Capture (Mac): Poll: multi-choice | francoisgn | #111 | Capture / fixtures, moteur — Pas d'UI legacy |
| #78 | Capture (Mac): Poll: plain "already voted" without the multipseudo notice | francoisgn | #112 | Capture / fixtures, moteur — Pas d'UI legacy |
| #79 | Capture (Mac): div.sondageFooter | francoisgn | #113 | Capture / fixtures, moteur — Pas d'UI legacy |
| #81 | Capture (Mac): MP list row of a one-to-one thread whose interlocutor was dele… | francoisgn | #115 | Capture / fixtures, moteur — Pas d'UI legacy |
| #84 | Capture (Mac): MP list row with the ignore icon in its other state (ignore1.gif) | francoisgn | #118 | Capture / fixtures, moteur — Pas d'UI legacy |
| #85 | Capture (Mac): MP pseudos containing a comma ([non lu] tooltip, group tooltip) | francoisgn | #119 | Capture / fixtures, moteur — Pas d'UI legacy |
| #87 | Capture (Mac): Topic list: MP list logged out, cross-category search results,… | francoisgn | #121 | Capture / fixtures, moteur — Pas d'UI legacy |
| #89 | Capture (Mac): Deleted message wrapper messagetabledel; in-topic search prefi… | francoisgn | #123 | Capture / fixtures, moteur — Pas d'UI legacy |
| #90 | Capture (Mac): Profile: logged in, banned/deleted member, real birth date and… | francoisgn | #124 | Capture / fixtures, moteur — Pas d'UI legacy |
| #97 | Capture (Mac): Reply form of a locked topic, and of a topic where the account… | francoisgn | #131 | Capture / fixtures, moteur — Pas d'UI legacy |
| #105 | Capture (Mac): Login refused for flood or lockout (several wrong passwords in… | francoisgn | #139 | Capture / fixtures, moteur — Pas d'UI legacy |
| #106 | Capture (Mac): Login with the pseudo typed in another case, and with a pseudo… | francoisgn | #140 | Capture / fixtures, moteur — Pas d'UI legacy |
| #109 | Cutover follow-ups: ADR 0010 Accepted, learnings in AGENTS.md §11, delete the… | francoisgn | #143 | Suites de la bascule ADR 0010 — Outillage ; attend des actions d'ezzz, probablement caduque après la sortie |
| #110 | Analyze App/ with CodeQL once a CodeQL-compatible Xcode 27 runner exists | francoisgn | #144 | Outillage / CI / docs / process — Pas d'UI legacy |
| #111 | FEAT-001: Home / À suivre | francoisgn | #145 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #112 | FEAT-002: Page navigator | francoisgn | #146 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #113 | FEAT-003: Honest list paging | francoisgn | #147 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #114 | FEAT-004: Page scrubber | francoisgn | #148 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #115 | FEAT-005: Vérifier HFR App Intent | francoisgn | #149 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #116 | FEAT-006: Quote tray and quick-reply bar | francoisgn | #150 | Fonction HFR β : barre de réponse rapide — Décision PO (compte ezzz) : bac de citations retiré, barre gardée ; pas un retour legacy |
| #117 | FEAT-007: Nouveau banner | francoisgn | #151 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #118 | FEAT-008: Uniform swipes | francoisgn | #152 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #119 | FEAT-009: Session expiry sheet | francoisgn | #153 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #120 | FEAT-010: Appearance | francoisgn | #154 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #122 | FEAT-012: Emoji refusal with smiley suggestion | francoisgn | #156 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #123 | FEAT-013: Preview before send | francoisgn | #157 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #125 | FEAT-015: State restoration | francoisgn | #159 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #126 | FEAT-016: iPhone Duo / iPad columns | francoisgn | #160 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #127 | FEAT-017: Continuous scrolling | francoisgn | #161 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #128 | FEAT-018: On t'a cité | francoisgn | #162 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #130 | FEAT-020: Opening HFR links in the app | francoisgn | #164 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #131 | FEAT-021: iPad keyboard shortcuts | francoisgn | #165 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #132 | Roadmap: SwiftHFR M1 · MVP (first usable build, login, reading, reply, TestFl… | francoisgn | #166 | Feuille de route / suivi — Pas d'UI legacy |
| #166 | LOT-110: Page navigator | francoisgn | #201 | Fonction HFR β : navigateur de pages — Commentaire d'ezzz renvoyant la feuille « Page numéro » à #823 (fermée) ; le lot lui-même est une évolution |
| #168 | LOT-112: Page scrubber | francoisgn | #203 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #193 | LOT-138: Universal links, share and clipboard | francoisgn | #228 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #196 | LOT-141: 'Vérifier HFR' App Intent | francoisgn | #231 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #197 | LOT-142: Session expiry sheet | francoisgn | #232 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #198 | LOT-143: Home 'À suivre' (MPs, super favourites, favourites, flags) | francoisgn | #233 | Fonction HFR β : accueil « À suivre » (iPad) — Décision PO (compte ezzz) : iPad seulement ; évolution |
| #199 | LOT-144: Home: AQ section, sidebar entry and start-screen setting | francoisgn | #234 | Fonction HFR β : accueil, section AQ — Décision PO (compte ezzz) ; évolution |
| #200 | LOT-145: State restoration per scene | francoisgn | #235 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #203 | LOT-148: Continuous scrolling (option) | francoisgn | #238 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #204 | LOT-149: Keyboard shortcuts | francoisgn | #239 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #205 | LOT-150: Spotlight for read topics | francoisgn | #240 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #206 | LOT-151: Emoji refusal with smiley suggestion | francoisgn | #241 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #207 | LOT-152: Preview before send | francoisgn | #242 | Fonction HFR β : aperçu avant envoi — Décision PO (compte ezzz) ; évolution |
| #208 | LOT-153: Quote tray and quick-reply bar | francoisgn | #243 | Fonction HFR β : barre de réponse rapide — Décision PO (compte ezzz) sur le bac ; évolution |
| #209 | LOT-154: 'On t'a cité' (posts quoting me) | francoisgn | #244 | Fonction HFR β : « On t'a cité » — Décision PO (compte ezzz) proposant de fermer : à voir hors de ce tri |
| #216 | LOT-161: Release pipeline: archive and TestFlight upload | francoisgn | #251 | Pipeline de release TestFlight — Release ; texte bâti sur la fiche HFR+ d'ezzz, à réécrire (#1023) |
| #220 | LOT-165: App Store submission | francoisgn | #255 | Soumission App Store — Release ; à réécrire pour HFR β (#1019, #1023) |
| #226 | Oracle re-run: LOT-003 with display_sig=yes, display_images=no, embedded_vide… | francoisgn | #268 | Capture / fixtures, moteur — Pas d'UI legacy |
| #227 | Capture (Mac): MPStorage document with other clients' data, pseudos, near 64 … | francoisgn | #272 | Capture / fixtures, moteur — Pas d'UI legacy |
| #229 | Capture (Mac): quote or edit link printed in clear (not md_noclass_cryptlink) | francoisgn | #274 | Capture / fixtures, moteur — Pas d'UI legacy |
| #231 | Capture (Mac): MP list row of a thread closed for the member | francoisgn | #276 | Capture / fixtures, moteur — Pas d'UI legacy |
| #240 | Capture (Mac): nested authored quote (citation inside a citation) | francoisgn | #287 | Capture / fixtures, moteur — Pas d'UI legacy |
| #241 | Capture (Mac): quote of a deleted or unknown account | francoisgn | #288 | Capture / fixtures, moteur — Pas d'UI legacy |
| #242 | Capture (Mac): quote header link whose fragment is not t<n> | francoisgn | #289 | Capture / fixtures, moteur — Pas d'UI legacy |
| #243 | Capture (Mac): oldcitation on a public topic page (with legacy oracle) | francoisgn | #290 | Capture / fixtures, moteur — Pas d'UI legacy |
| #255 | Shared MPStorage namespace spec with the Android app: allowlist (and super-fa… | francoisgn | #310 | Outillage / CI / docs / process — Pas d'UI legacy |
| #261 | Roadmap: SwiftHFR post-MVP (M2 read & reply complete, M3 engine complete, M4 … | francoisgn | #324 | Feuille de route / suivi — Pas d'UI legacy |
| #264 | Post-capture review: LOT-120 (About links) against capture #​298 | francoisgn | #329 | Capture / fixtures, moteur — Pas d'UI legacy |
| #270 | Mac capture backlog for the quota reset (ordered, with what each capture unbl… | francoisgn | #337 | Capture / fixtures, moteur — Pas d'UI legacy |
| #271 | After M4: return to a standard contribution and PR process, remove the M1–M4 … | francoisgn | #338 | Outillage / CI / docs / process — Pas d'UI legacy |
| #278 | Capture (Mac): smiley search as the app sends it (%20, %2B), accents, standar… | ezzz | #360 | Capture moteur (recherche de smileys) — Ouverte par ezzz ; capture, hors UI |
| #282 | Roadmap M5: UX evolutions (proposal, needs contributors' agreement) | francoisgn | #379 | Feuille de route M5 des évolutions — Évolutions HFR β (cadre « M1–M4 = legacy » caduc) |
| #284 | Follow-up of capture #​109: favourites poll differential on the defaut theme … | francoisgn | #384 | Capture / fixtures, moteur — Pas d'UI legacy |
| #285 | Capture (Mac): private message link naming a message (cat=prive + numreponse) | francoisgn | #388 | Capture / fixtures, moteur — Pas d'UI legacy |
| #291 | Follow-up of capture #​114: test the MP list past its last page (R96a), drop … | francoisgn | #402 | Capture / fixtures, moteur — Pas d'UI legacy |
| #294 | LOT-175: Delete the first post of a topic (M5) | francoisgn | #415 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #296 | LOT-177: Uniform swipe set in every list (FEAT-008) (M5) | francoisgn | #417 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #297 | LOT-178: 'Nouveau' banner (M5) | francoisgn | #418 | Fonction HFR β : marqueur « Nouveau » — Décision PO (compte ezzz) : marqueur discret ; évolution |
| #299 | LOT-180: Theme selection sub-menu with live preview; accent hue slider kept f… | francoisgn | #420 | Sous-menu Thème avec aperçu — Fonction HFR β ; retirer la partie « curseur du thème Legacy » avec #1026 |
| #300 | LOT-181: MP group members (M5) | francoisgn | #421 | Fonction HFR β : membres d'un MP de groupe — Demande (compte ezzz) ; évolution |
| #301 | LOT-182: MP: several recipients and entries from profiles (M5) | francoisgn | #422 | Fonction HFR β : MP à plusieurs destinataires — Revue d'équipe (compte ezzz) ; évolution |
| #302 | LOT-183: AQ first-use notice (M5) | francoisgn | #423 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #307 | Composer: dismissing by swipe-down saves the draft (UXD-15, M2) | francoisgn | #429 | Composer : swipe-down garde le brouillon — UXD-15 décidée par francoisgn (2026-11-02), pas par ezzz ; évite la perte de texte |
| #312 | Follow-up of capture #​301: image host table, https support and the reho.st R… | francoisgn | #436 | Capture / fixtures, moteur — Pas d'UI legacy |
| #313 | Composer: block keyboard emoji while typing (UXD-16, M2) | francoisgn | #437 | Composer : bloquer les emoji à la frappe — UXD-16 décidée par francoisgn ; évite un texte coupé par HFR |
| #314 | Capture (Mac): AQ RSS item whose reporter comment holds an HTML entity | francoisgn | #438 | Capture / fixtures, moteur — Pas d'UI legacy |
| #317 | MessageContentNormalizer: superlinear parse time on repeated crossed tags | francoisgn | #445 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #318 | App: use the iCloud-synced settings store (LOT-172 wiring) | ezzz | #447 | Câblage iCloud des réglages (stockage) — Ouverte par ezzz ; moteur/stockage, hors UI legacy |
| #320 | LOT-184: On-demand « aperçu HFR » through POST /apercu.php (HFRClient flow, M5) | francoisgn | #449 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #322 | Smiley picker: "Smileys du forum" section (GAP-087 remainder of LOT-104) | francoisgn | #461 | Section « Smileys du forum » — Parité fonctionnelle, aucune trace d'ezzz |
| #326 | Re-capture R50b: a member name survives in a search-hit excerpt | francoisgn | #476 | Capture / fixtures, moteur — Pas d'UI legacy |
| #329 | LOT-113 follow-up: in-topic search filter toggle and `transsearch.php` captures | francoisgn | #491 | Recherche dans le sujet : filtre et captures — Parité fonctionnelle + captures, aucune trace d'ezzz |
| #331 | Quote selection: match a selection that spans formatting tags in QuoteSelecti… | francoisgn | #501 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #333 | M5: fine-grained MP notifications (global / one-to-one / group MP) and mute a… | francoisgn | #509 | Fonction HFR β : notifications MP fines — Retours d'équipe (compte ezzz) ; évolution |
| #336 | M5: image viewer, hi-res behind thumbnails on more hosts, progressive load, "… | francoisgn | #513 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #338 | Fixture kit aliasing drops the empty-slug topic links of R121e | francoisgn | #520 | Capture / fixtures, moteur — Pas d'UI legacy |
| #342 | Fix: a drag with a text selection turns the page (found by the Mac check of #… | francoisgn | #534 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #343 | M4 · Liquid Glass and iOS 27 HIG (incl. iPhone Duo): umbrella | francoisgn | #545 | Liquid Glass et HIG iOS 27 — Ombrelle HIG, pas un retour legacy |
| #344 | M5 study: Live Activities and Dynamic Island (MP, offline save, live topic) | francoisgn | #546 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #345 | M5 study: Home Screen / Lock Screen widgets and Control Center controls (MP, … | francoisgn | #547 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #350 | Reset the third-party notices (N1) in Settings | francoisgn | #561 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #369 | Capture (Mac): AQ addition answer after the flood limit (local instance) | francoisgn | #591 | Capture / fixtures, moteur — Pas d'UI legacy |
| #383 | Capture (Mac): smiley page with all slots filled, filtered list with a sticky… | francoisgn | #613 | Capture smileys et listes filtrées — Capture |
| #385 | Fixture kit: an unknown XML encoding prints its value in a traceback | francoisgn | #616 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #388 | M5 study: native macOS version of the app (SwiftUI, shared HFRKit engine) | ezzz | #619 | Étude : version macOS native — Ouverte par ezzz ; évolution HFR β |
| #390 | M5: Reader, highlight posts that carry a quality alert (AQ) | ezzz | #624 | Évolution M5 : surligner les posts avec AQ — Ouverte par ezzz ; évolution, pas un retour legacy |
| #391 | M5: Reply at the bottom of a topic, messaging-app style | ezzz | #625 | Évolution M5 : réponse en bas du sujet — Ouverte par ezzz ; évolution |
| #393 | M5: Filter posts, easier to find and trigger | ezzz | #627 | Évolution M5 : filtrer les posts plus facilement — Ouverte par ezzz ; évolution |
| #394 | UX survey: umbrella and tracking board | ezzz | #628 | Suivi de l'enquête UX — Ouverte par ezzz (PO) ; pas un retour legacy (à rattacher ou non à HFR β : voir rapport) |
| #401 | UX-11: Survey form, security and privacy review, restricted launch | ezzz | #635 | Enquête UX : revue sécurité du formulaire — Ouverte par ezzz (PO) ; sécurité, pas un retour legacy |
| #420 | Legacy oracle exporter: move to the 2fe43da3 reference (keep 2440d79 reproduc… | francoisgn | #673 | Oracle legacy : outillage — Outillage de test |
| #421 | Favoris: "Lu" also marks the topic read on the forum, as legacy 4.0.1 does (M4) | francoisgn | #675 | « Lu » marque aussi lu sur le forum — Comportement fonctionnel (balayage #655), pas d'ezzz |
| #422 | MP list: "Marquer non lu" and "Supprimer" in a row's context menu, as legacy … | francoisgn | #676 | Menu MP : non lu, supprimer — Fonction utile (balayage #655), pas d'ezzz |
| #423 | Reader: "Editer" first in the message menu on one's own messages, as legacy 4… | francoisgn | #677 | « Editer » en tête sur ses messages — Fonction (balayage #655), pas d'ezzz |
| #424 | Image viewer: SVG images open (rendered), as legacy 4.0.2 (M4) | francoisgn | #678 | Visionneuse : images SVG — Bug/fonction (balayage #655) |
| #428 | Poll: "Voir les résultats" with its confirmation (forfeits the vote), as lega… | francoisgn | #684 | Sondage : « Voir les résultats » — Fonction (balayage #655) |
| #431 | LOT-187: Cache clearing in the settings (M5) | francoisgn | #689 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #434 | M4 · UX behaviour consistency across sections: matrix, shared state component… | francoisgn | #693 | Cohérence des comportements entre sections — Qualité UX, pas un retour legacy |
| #435 | M5 · Cross-cutting components: unified search, haptics, Phase 5 design document | francoisgn | #694 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #438 | Remove the legacy import code and pending lists (LOT-067) after the in-place … | francoisgn | #708 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #442 | VoiceOver: announce a failed list load | francoisgn | #722 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #444 | App instability on device: collect crash and hang reports (operator testing, … | francoisgn | #724 | Plantages sur appareil — Stabilité |
| #464 | LOT-173 follow-up: full rollback of a failed switch-on, test of the check fence | francoisgn | #765 | Tests / fiabilité CI — Pas d'UI legacy |
| #466 | Fixture tooling: anonymize check must refuse markup inside a redacted signatu… | francoisgn | #768 | Capture / fixtures, moteur — Pas d'UI legacy |
| #470 | Clean-up after the 2026-11-10 capture wave: MANIFEST check, corpus.json confl… | francoisgn | #773 | Capture / fixtures, moteur — Pas d'UI legacy |
| #475 | MP avatar lookup: cap retries of permanent failures, retry rows left on scree… | francoisgn | #791 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #477 | LOT-097 renderer: gaps left by the batch 2 previews (quote shape, quotemsg, e… | francoisgn | #796 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #480 | Build warnings: unused update result in NotificationLedgerStore, non-Sendable… | francoisgn | #800 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #486 | Capture (Mac): reply refusal on a locked topic | francoisgn | #814 | Capture / fixtures, moteur — Pas d'UI legacy |
| #487 | Capture (Mac): refusal for a banned account | francoisgn | #815 | Capture / fixtures, moteur — Pas d'UI legacy |
| #500 | Read the account's posts per page (`topicpp`, profile page 3) for page counts… | francoisgn | #833 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #506 | Offline reading by topic: flag to end, page and size caps, 72 h expiry, manag… | francoisgn | #846 | Lecture hors ligne par sujet — Fonction HFR β (remplace le retrait demandé en #822) |
| #507 | Adopt the harness CI rules on slow and hung jobs at the next harness sync (ti… | francoisgn | #851 | Tests / fiabilité CI — Pas d'UI legacy |
| #516 | ADR 0013 and SettingKey docs: app_lock_* rows, icon_previous wording (follow-… | francoisgn | #863 | Outillage / CI / docs / process — Pas d'UI legacy |
| #525 | GIF panel: use the system search field (.searchable), as the smiley picker does | francoisgn | #880 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #527 | Fixture kit: REST checks refuse an empty flag bucket and the logged-in sub-ca… | francoisgn | #885 | Capture / fixtures, moteur — Pas d'UI legacy |
| #529 | Orchestrator cloud/orch: coordination thread (from 2026-11-14) | francoisgn | #893 | Feuille de route / suivi — Pas d'UI legacy |
| #541 | Backup restore test: a script that restores the tracker from the mirror's tra… | francoisgn | #907 | Tests / fiabilité CI — Pas d'UI legacy |
| #550 | Compare the image/video halves of the LOT-003-settings oracles (LOT-070 gate … | francoisgn | #933 | Capture / fixtures, moteur — Pas d'UI legacy |
| #551 | Flaky reader web tests: a scroll report is lost after a scroll back to the to… | francoisgn | #934 | Tests / fiabilité CI — Pas d'UI legacy |
| #552 | Changelog: parity rows in « Nouveautés » (rows 96, 594), stale header and export | francoisgn | #941 | Outillage / CI / docs / process — Pas d'UI legacy |
| #560 | Legacy import: the old rehostImages.plist upload history (capture first) | francoisgn | #967 | Capture / fixtures, moteur — Pas d'UI legacy |
| #572 | Docs: align MAC-SESSIONS and AGENTS §7 wording with checks sent to the genera… | francoisgn | #982 | Outillage / CI / docs / process — Pas d'UI legacy |
| #574 | Capture (Mac): AQ feed holding a category-25 item | francoisgn | #1002 | Capture / fixtures, moteur — Pas d'UI legacy |
| #582 | LOT-131 follow-up: blocklist reconcile, stale plan and held changes when the … | francoisgn | #1024 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #583 | LOT-166 follow-up: a held packing should survive its scene leaving the foregr… | francoisgn | #1025 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #590 | [Legacy 4.0.x + SwiftHFR] Composer: delete an uploaded image from the host (C… | ezzz | #1050 | Fonction composer : suppression sur l'hébergeur — Ouverte par ezzz, « Operator request » ; fonction nouvelle, pas un retour legacy |
| #608 | Fixture anonymizer redacts the forum image host inside color_key as an e-mail | francoisgn | #1090 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #610 | Capture (Mac): poll writes not captured yet: new poll topic (nouveau_sondage.… | francoisgn | #1100 | Capture des écritures de sondage — Capture |
| #611 | LOT-100 follow-up: poll-specific form error only for a poll field; spec and t… | francoisgn | #1104 | Suite LOT-100 : erreur de sondage — Bug/tests |
| #613 | LOT-132 follow-up: Bookmarks iPad selection, detail closed before the forum a… | francoisgn | #1108 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #621 | Release access: operator invited to the HFR+ app in App Store Connect (LOT-16… | francoisgn | #1134 | Accès App Store Connect HFR+ — Release ; attend une invitation d'ezzz, probablement caduque (#1019) |
| #622 | Store listing and screenshots for the first TestFlight and App Store releases | francoisgn | #1135 | Fiche et captures App Store — Release ; dépend de #621 (fiche HFR+), à réécrire |
| #626 | GlassLeftoversTests: device- and setting-independent switch sample (follow-up… | francoisgn | #1144 | Test GlassLeftoversTests — Tests |
| #628 | iPad sidebar root: account button in the pushed category topic list, as legac… | francoisgn | #1147 | iPad : bouton compte dans la liste poussée — Parité, aucune trace d'ezzz |
| #630 | Report deck: one slide for the end-of-M4 audits (status, findings, closure rate) | francoisgn | #1149 | Outillage / CI / docs / process — Pas d'UI legacy |
| #640 | Topic lists (default row): the flag type (Favori / Drapeau / Lu) is shown by … | francoisgn | #1159 | HIG / accessibilité HFR β — Revue M4 HIG, pas un retour legacy |
| #645 | Experimental Recherche tab: an ordinary tab left of Plus, not the system sear… | francoisgn | #1164 | HIG / accessibilité HFR β — Revue M4 HIG, pas un retour legacy |
| #646 | Forum search screen: a plain text field (no search icon, no clear button, pla… | francoisgn | #1165 | HIG / accessibilité HFR β — Revue M4 HIG, pas un retour legacy |
| #647 | Account menu: the current account is marked by an item icon, so one row has a… | francoisgn | #1166 | Menu comptes : coche système (HIG) — HIG, pas un retour legacy |
| #651 | Reader: the message « + » button is a fixed 16 px glyph that ignores Dynamic … | francoisgn | #1170 | HIG / accessibilité HFR β — Revue M4 HIG, pas un retour legacy |
| #652 | Reduce Motion: the reader's end-of-page bar change and the composer's sliding… | francoisgn | #1171 | HIG / accessibilité HFR β — Revue M4 HIG, pas un retour legacy |
| #690 | Theme engine: remove the dead `readerAlternate` contrast pair (the reader no … | francoisgn | #1215 | Moteur de thèmes : paire morte — Nettoyage moteur |
| #695 | accounts: a session that expires in place is not always reflected in the list… | francoisgn | #1235 | Bug de qualité (moteur/app) — Revue M4 qualité |
| #697 | reader: a composer open during a root swap (Duo fold, iPad resize) can leave … | francoisgn | #1242 | Bug de qualité (moteur/app) — Revue M4 qualité |
| #701 | Sheets with typed text: answer a swipe-down attempt with the discard question… | francoisgn | #1264 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #703 | [Legacy 4.0.x + SwiftHFR] Composer: pick and upload several photos at once (u… | ezzz | #1274 | Fonction composer : plusieurs photos d'un coup — Ouverte par ezzz, « Operator request » ; fonction nouvelle |
| #709 | Report deck: « since the previous report » deltas undercount (PRs +8 shown, 5… | francoisgn | #1288 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #715 | AQ report and own-report check use the raw account key, legacy sends the disp… | francoisgn | #1302 | AQ : pseudo envoyé comme legacy — Bug moteur (identité envoyée) |
| #717 | ComposerTouchTargetTests: assert the poll ⊖ glyph stays centred in its 44 pt … | francoisgn | #1308 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #718 | Lists, profile, reader: loading / empty / error states vs legacy's inline row… | francoisgn | #1309 | États chargement / vide / erreur — Décision de parité, aucune trace d'ezzz (à revoir, voir rapport) |
| #722 | ListLookHostedTests: the dense test hard-codes a 402 pt width and fails on th… | francoisgn | #1313 | Tests / fiabilité CI — Pas d'UI legacy |
| #725 | Hosted test: tapping the selected sidebar row re-selects (state leaks between… | francoisgn | #1323 | Test hébergé sidebar — Tests |
| #728 | App tests: replace count-capped polls (1–5 s budgets) with the shared until d… | francoisgn | #1331 | Tests / fiabilité CI — Pas d'UI legacy |
| #730 | Shared destructive buttons in themed rows keep the system red (follow-up of #… | francoisgn | #1352 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #736 | Reader: an MP link naming a message of a later page shows page 1 as current (… | francoisgn | #1368 | Lien MP vers une page ultérieure — Bug |
| #737 | Themes Swift and Rétro 5250: engine tokens, unbuilt look and the AX5/reader c… | francoisgn | #1370 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #739 | MPStorage search marks another member's storage-subject MP read without the m… | francoisgn | #1373 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #742 | Modern composer: the six-line floor of the card's cap can make it taller than… | francoisgn | #1378 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #744 | App Store visuals for ezzz: screenshots, captions and preview set before the … | francoisgn | #1381 | Visuels App Store « pour ezzz » — Release ; destinataire ezzz caduc, visuels utiles à HFR β |
| #745 | Capture (Mac): profile request with a stale or refused session (403 or stale-… | francoisgn | #1383 | Capture profil session périmée — Capture |
| #748 | Session-change reloads are not coalesced: every `currentSessionChanges` bump … | francoisgn | #1391 | Performance, à garder — Revue M4 performance |
| #753 | Blocklist sync: reconcile and MPStorage edit can call each other without end … | francoisgn | #1396 | Performance, à garder — Revue M4 performance |
| #757 | hygiene.py: a PR's « Refs #N » is read as a claim of #N | francoisgn | #1402 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #760 | LOT-161 follow-ups: run the release-script safety tests in CI, three details … | francoisgn | #1407 | Tests / fiabilité CI — Pas d'UI legacy |
| #763 | Avatars downloaded twice on a page read; forum images not shared between readers | francoisgn | #1415 | Performance, à garder — Revue M4 performance |
| #770 | A reader, profile or category load in flight at a lock ends timedOut on retur… | francoisgn | #1422 | Performance, à garder — Revue M4 performance |
| #772 | Account sync: the shared copy can end with no main account, and a newer login… | francoisgn | #1425 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #773 | Category lists opened by id (`forum1.php?cat=…`) pay a 301 on a new connectio… | francoisgn | #1428 | Performance, à garder — Revue M4 performance |
| #774 | UX survey: a rights erasure leaves the pseudo in the database file, in earlie… | francoisgn | #1430 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #775 | UX survey: refuse to start with a weak UX_CODE_ACCES and log whether access i… | francoisgn | #1431 | Enquête UX (sécurité/vie privée) — Pas un retour legacy |
| #776 | UX survey: the relay's own logs can hold respondents' addresses, align the de… | francoisgn | #1432 | Enquête UX (sécurité/vie privée) — Pas un retour legacy |
| #777 | UX survey: warn when the trusted proxy sends no usable client address | francoisgn | #1433 | Enquête UX (sécurité/vie privée) — Pas un retour legacy |
| #778 | Duo tests: the Plus Bookmarks fold case spins an Observation feedback loop on… | francoisgn | #1435 | Tests / fiabilité CI — Pas d'UI legacy |
| #781 | Noël art: derive.swift crops one row too low (bottom outline lost) | francoisgn | #1440 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #782 | Tests: root hosted tests watch their "nothing happened" checks instead of sle… | francoisgn | #1446 | Tests / fiabilité CI — Pas d'UI legacy |
| #784 | iPad split: « Masquer la liste » button collapses the list column while a top… | francoisgn | #1449 | iPad : « Masquer la liste » — Fonction (inventaire #655), pas d'ezzz |
| #787 | Topic lists: a final removal failure keeps another row's « Réessayer » | francoisgn | #1454 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #790 | Fête nationale: the 1.5 pt dark-scheme rim is under 3:1 past 0.33 pt | francoisgn | #1461 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #795 | Device test session: every on-device check owed by merged work (checklist) | francoisgn | #1471 | Tests / fiabilité CI — Pas d'UI legacy |
| #797 | Grouped lists: 1 px unpainted seam between rows at fractional heights (visibl… | francoisgn | #1476 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #798 | Flaky test: QualityAlertActionModelTests.aDoubleTapOnCreateSendsOneReport (po… | francoisgn | #1481 | Tests / fiabilité CI — Pas d'UI legacy |
| #799 | Flaky test: AppThemeStabilityTests « style off is pixel identical » fails onc… | francoisgn | #1490 | Tests / fiabilité CI — Pas d'UI legacy |
| #800 | Themes: backdrop geometry follow-ups (Noël abusé unknown insets, probe polling) | francoisgn | #1491 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #803 | Reader: a topic page is parsed 3 to 4 times and each message up to 4 more; th… | francoisgn | #1497 | Performance, à garder — Revue M4 performance |
| #804 | Reader: the page's HTML document is built on the main actor, with one SwiftSo… | francoisgn | #1498 | Performance, à garder — Revue M4 performance |
| #806 | Settings: no-op UserDefaults writes at every activation, and observers that r… | francoisgn | #1500 | Performance, à garder — Revue M4 performance |
| #807 | Themed lists: the theme's colours are rebuilt about five times per row evalua… | francoisgn | #1501 | Performance, à garder — Revue M4 performance |
| #808 | MP avatars: no decoded-image cache, one global refresh counter re-reads every… | francoisgn | #1502 | Performance, à garder — Revue M4 performance |
| #809 | Smiley and GIF pickers: GIF frames decoded at full size on the main thread, a… | francoisgn | #1503 | Performance, à garder — Revue M4 performance |
| #811 | Network: two URLSessions per transport, so a write POST never reuses the conn… | francoisgn | #1505 | Performance, à garder — Revue M4 performance |
| #813 | Time to first message: the web view's content process starts only after the p… | francoisgn | #1507 | Performance, à garder — Revue M4 performance |
| #814 | Root: a whole RootModel is built and discarded at every RootView pass (each s… | francoisgn | #1508 | Performance, à garder — Revue M4 performance |
| #815 | Image viewer: each picture is decoded twice, the second time on the main thre… | francoisgn | #1509 | Performance, à garder — Revue M4 performance |
| #816 | Topic and MP lists: any model change regroups the page and rebuilds every row… | francoisgn | #1510 | Performance, à garder — Revue M4 performance |
| #817 | Themed rows: only .primary/.secondary are themed; document it and fix the Arc… | francoisgn | #1512 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #818 | Fixtures: anonymize.py check should scan topic titles for extra_pseudos names | francoisgn | #1516 | Capture / fixtures, moteur — Pas d'UI legacy |
| #819 | Settings sync: harden the once-only merge of newly synced keys (#​1513 follow… | francoisgn | #1517 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #820 | Session-check window: close it on every logged-out answer (search, list pages… | francoisgn | #1521 | Performance, à garder — Revue M4 performance |
| #824 | HFR forum code migration (PHP 8.4, API next): follow the « évolutions forum /… | francoisgn | #1532 | Outillage / CI / docs / process — Pas d'UI legacy |
| #836 | Edit my forum profile in the app: avatar, signature, configuration, personal … | francoisgn | #1545 | Fonction / évolution HFR β — origin: deliberate-gap, pas un retour legacy |
| #837 | Capture: HFR profile edit form, every page and each write (user2), for #​1545 | francoisgn | #1546 | Capture / fixtures, moteur — Pas d'UI legacy |
| #844 | Duplicates · Bookmarks and Alertes Qualitay on the shared list pieces (`Conte… | francoisgn | #1553 | Dédoublonnage de code — Revue M4 doublons |
| #848 | Flaky test: AccessibilitySizeRowTests.aMessageRowIsSpokenInTheSameOrderAtEver… | francoisgn | #1560 | Tests / fiabilité CI — Pas d'UI legacy |
| #854 | Flaky app tests on CI: ComposerPlacementTests (docked) and ReaderCoverRailHos… | francoisgn | #1570 | Tests / fiabilité CI — Pas d'UI legacy |
| #856 | Modern composer on the iPhone Duo: ComposerCardLayout assumes a 54 pt navigat… | francoisgn | #1575 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #857 | Reader test: the footer edge probe does not cover an opened blocked message | francoisgn | #1579 | Tests / fiabilité CI — Pas d'UI legacy |
| #858 | Modern composer: a pushed reader can be swiped away under its docked composer… | francoisgn | #1580 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #860 | Hosted tests for TitlePromptSheet: « Créer » off on a problem, discard questi… | francoisgn | #1583 | Tests hébergés TitlePromptSheet — Tests |
| #861 | Composer tool row overflows at accessibility sizes when the GIF tool is shown… | francoisgn | #1586 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #863 | Composer: a bare-link image chip matches inside another chip's BBCode (two ch… | francoisgn | #1589 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #864 | Reader: a topic opened again from a list can stay blank (no spinner, no messa… | francoisgn | #1590 | Performance, à garder — Revue M4 performance |
| #865 | Reader: the first open of a row that carries the canonical path (logged-out l… | francoisgn | #1591 | Performance, à garder — Revue M4 performance |
| #866 | Performance: one device session for the scenarios that need a hand on the scr… | francoisgn | #1592 | Performance, à garder — Revue M4 performance |
| #871 | App Store upload: check ITMS-90892 (iPad 152 px) for the 33 alternate icons | francoisgn | #1605 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #882 | CI: hosted tests hang on the xcode-27 runner (TopicListRowsHostedTests #​1510… | francoisgn | #1629 | Tests / fiabilité CI — Pas d'UI legacy |
| #888 | CI: follow-ups of the Mac CI gate hardening (#​1645 round 3 Lows) | francoisgn | #1647 | Outillage / CI / docs / process — Pas d'UI legacy |
| #893 | Split TopicReaderView.swift: it sits at SwiftLint's 400-line limit | francoisgn | #1655 | Outillage / CI / docs / process — Pas d'UI legacy |
| #894 | CI: mac-ci.sh --post re-runs the failed gate jobs of the head, so a Mac valid… | francoisgn | #1656 | Outillage / CI / docs / process — Pas d'UI legacy |
| #899 | Theme « OG gris »: system secondary text under 4.5:1 on the mid-grey rows and… | francoisgn | #1664 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #900 | Themes: a flagged row's secondary text under 4.5:1 on its tint pill (Swift, O… | francoisgn | #1665 | Bug à corriger — Aucune trace d'ezzz ni de retour legacy |
| #902 | iPhone 17e (390 pt): composer floating buttons off-screen at accessibility5; … | francoisgn | #1669 | Tests / fiabilité CI — Pas d'UI legacy |
| #905 | Test the screen fill across a split collapse/expand after a theme change; LOT… | francoisgn | #1676 | Tests / fiabilité CI — Pas d'UI legacy |
| #917 | Lower the minimum iOS to 26.0 (operator compromise; today 27.0) | ezzz | #1688 | Compatibilité iOS 26, pas un retour UI — Ouverte par ezzz (ezzz/HFRnow#1688), mais c'est la cible de déploiement, décision de compromis de l'opérateur |
| #923 | Reader and topic list: « N / M » page subtitle under the title, as legacy | francoisgn | #1699 | Sous-titre « N / M » des pages — Porte de parité LOT-164, pas d'ezzz (UI « as legacy », voir rapport) |
| #924 | Reader: a refresh at the end of the last page finds a new page (legacy refres… | francoisgn | #1700 | Actualiser trouve une nouvelle page — Fonction (porte de parité LOT-164) |
| #925 | Filtered posts: « Voir dans le sujet non filtré – page N » link on each post,… | francoisgn | #1701 | Lien « Voir dans le sujet non filtré » — Fonction (porte de parité LOT-164) |
| #926 | Poll button: votable vs results-only style and VoiceOver labels, as legacy | francoisgn | #1702 | Bouton sondage votable / résultats — Porte de parité LOT-164, pas d'ezzz (UI, voir rapport) |
| #927 | In-topic search: keep the last query and add « Effacer » buttons to the field… | francoisgn | #1703 | Recherche dans le sujet : garder la requête — Porte de parité LOT-164, pas d'ezzz |
| #928 | Profile: « Favori » / « Retirer » on a member's personal smileys, as legacy | francoisgn | #1704 | Profil : smileys perso en favori — Fonction (porte de parité LOT-164) |
| #932 | Composer image panel: tap an uploaded image to view it full screen, as legacy | francoisgn | #1708 | Image envoyée en plein écran — Fonction (porte de parité LOT-164) |
| #936 | Launch: load Favoris then the MP list in the background, as legacy's cold-lau… | francoisgn | #1712 | Préchargement Favoris puis MP — Performance perçue (porte de parité LOT-164) |
| #937 | Themes: honour stored love and super-favourite colours (theme_*_color_love, t… | francoisgn | #1713 | Couleurs « love » et super favori enregistrées — Porte de parité LOT-164, pas d'ezzz ; à revoir avec #1026 si ces couleurs ne valent que sous Legacy |
| #938 | Lists: a read topic opens at its last post, as legacy's TopicOpenPolicy (pend… | francoisgn | #1715 | Sujet lu ouvert au dernier post — Comportement de navigation (porte de parité LOT-164) |
| #939 | Forum search: result row with « Dernier message correspondant » and « N pages… | francoisgn | #1716 | Ligne de résultat de recherche — Porte de parité LOT-164, pas d'ezzz (UI, voir rapport) |
| #940 | MP storage: an unreadable storage message turns the storage off with legacy's… | francoisgn | #1717 | Stockage MP illisible : avertir — Robustesse du stockage MP |
| #941 | Account menu: each account's avatar in the menu rows, as legacy | francoisgn | #1718 | Avatars dans le menu comptes — Porte de parité LOT-164, pas d'ezzz (UI, voir rapport) |
| #942 | Image viewer: double-tap zoom checked by hand and by a test | francoisgn | #1719 | Zoom double tap, test — Test de la visionneuse |
| #943 | Composer: live « N/70 » subject counter and truncation, as legacy | francoisgn | #1720 | Compteur « N/70 » du sujet — Évite un envoi refusé (porte de parité LOT-164) |
| #944 | Composer: header titles as legacy (« MP à <pseudo> », « Éditer ») | francoisgn | #1721 | Titres du composer (« MP à … ») — Porte de parité LOT-164, pas d'ezzz (libellés, voir rapport) |
| #945 | Reader: « Réessayer » after a failed quote, as legacy | francoisgn | #1722 | « Réessayer » après une citation ratée — Robustesse réseau |
| #946 | accounts audit follow-up: tests for the erase generation and the loading-list… | francoisgn | #1725 | Tests / fiabilité CI — Pas d'UI legacy |
| #947 | Account deletion: HFR « Données personnelles » page and a mail to HFR, plus a… | francoisgn | #1726 | Suppression de compte HFR — Conformité App Store / vie privée |
| #949 | Docs: finish the M4 umbrellas #​545 and #​693 (M5 rows, parity-gate matrix ro… | francoisgn | #1729 | Outillage / CI / docs / process — Pas d'UI legacy |
| #950 | Favoris swipe (M5): bring back the super favourite as a second swipe action | francoisgn | #1732 | Swipe Favoris à deux actions — Évolution M5, pas un retour legacy |
| #954 | CI: PR app checks on macos-26 runners (Xcode 26, iOS 26 simulator); iOS 27 on… | francoisgn | #1740 | Outillage / CI / docs / process — Pas d'UI legacy |
| #955 | Mixed-kind deep quote nesting: renderer pair through apercu.php, and quote co… | francoisgn | #1742 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #960 | Mac gate: name the dev-swift command on a push run | francoisgn | #1757 | Outillage / CI / docs / process — Pas d'UI legacy |
| #961 | CI: scripts/mac-ci.sh validates on iOS 27 while the PR job moved to iOS 26 (#… | francoisgn | #1760 | Outillage / CI / docs / process — Pas d'UI legacy |
| #962 | Reader header: avatar tap area, wrapped "+" and its test (follow-up of #​1766) | francoisgn | #1767 | Tests / fiabilité CI — Pas d'UI legacy |
| #963 | Smiley picker: resolve the cell look once, and the missing-image code's contrast | francoisgn | #1781 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #965 | Flaky engine test: HFRBBCodeWriterTests.linearWork wall-clock ratio (8–9x vs … | francoisgn | #1789 | Tests / fiabilité CI — Pas d'UI legacy |
| #969 | Move the default group-MP ⚑ flag code out of Experimental/MPDarkTopic and upd… | francoisgn | #1806 | Code du drapeau ⚑ MP hors Expérimental — Nettoyage de code |
| #971 | Merge discipline: no merge without an APPROVED verdict on the head (measured) | francoisgn | #1813 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #972 | Belayline: upgrade the harness from 0.3.0 to the latest release, fix the upda… | francoisgn | #1814 | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #973 | Docs: parity matrix cells stale after #​1790 (refresh haptics), and legacy's … | francoisgn | #1818 | Docs : matrice de parité — Docs (peut-être caduque) |
| #975 | Favoris: « Non lus » filter follows pages behind while the row weight follows… | francoisgn | #1827 | Favoris : « Non lus » et graisse — Bug de cohérence |
| #989 | Duo portrait: tapping a topic in the Favoris column closes the column, as legacy | francoisgn | #1852 | Duo portrait : fermer la colonne au tap — Retour de francoisgn sur appareil Duo (ezzz n'a pas de Duo, réponse PO D5 sur #394) |
| #990 | SectionFoldChevron follow-ups: legacy pointer differences, ternary chevrons i… | francoisgn | #1854 | Suites SectionFoldChevron — Outillage / tests |
| #991 | Favoris: VoiceOver does not say « Non lu » on a row flagged on its last page | francoisgn | #1858 | VoiceOver « Non lu » sur Favoris — Accessibilité |
| #992 | Experimental dense rows: Favoris rows never bold while « Non lus » keeps them | francoisgn | #1857 | Lignes denses : graisse des Favoris — Bug |
| #996 | Split screen: never show « Choisis une conversation » full width with the lis… | francoisgn | #1872 | Écran scindé : pas de détail vide plein écran — Retour de francoisgn sur appareil, ergonomie |
| #999 | Capture mode: the upload-history eraser still reaches the real history and Ke… | francoisgn | #1880 | Capture / fixtures, moteur — Pas d'UI legacy |
| #1001 | NoelTitleArtTests: rendered-title pixel test fails on the hosted iOS 27 runner | francoisgn | #1885 | Tests / fiabilité CI — Pas d'UI legacy |
| #1003 | Swift 6: two main-actor isolation warnings in MessageRowInfoLine and PagerToo… | francoisgn | #1143 | Outillage / CI / docs / process — Pas d'UI legacy |
| #1004 | Flaky: LegacyImporterErasedTests « forget waits for the run in progress » on … | francoisgn | #1891 | Tests / fiabilité CI — Pas d'UI legacy |
| #1009 | Tooling: target francoisgn/ios-app_swift_HFR instead of ezzz/HFRnow (roadmap … | ici (fork) | — | Outillage / CI / docs / process — Pas d'UI legacy |
| #1019 | One app identity for the fork: com.francois-g.hfrbeta on team 6CG7VUW5Q9 in e… | ici (fork) | — | Outillage / CI / docs / process — Pas d'UI legacy |
| #1021 | Tool: move a user's data container to the app's new bundle id (operator's iPh… | ici (fork) | — | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #1023 | HFR β: first TestFlight and App Store pipeline (handoff) | ici (fork) | — | Moteur / app / release, hors retour legacy — Aucune trace d'ezzz |
| #1026 | C1: remove the Legacy theme (ezzz's look) from the fork | ici (fork) | — | Décision C1 — Décision de l'opérateur |
| #1027 | C2: Swift theme in four fixed accent tints | ici (fork) | — | Décision C2 — Décision de l'opérateur |
| #1028 | C3: OG theme as one theme with Light, Dark and System | ici (fork) | — | Décision C3 — Décision de l'opérateur |
| #1029 | C4: drop the « Envie de proposer un thème ? » note, keep the THEMES.md link | ici (fork) | — | Décision C4 — Décision de l'opérateur |
| #1030 | Changelog: HFR β vs the legacy app (B12) | ici (fork) | — | Changelog HFR β vs legacy — Plan B12 |
| #1031 | Settings audit: legacy's Réglages vs HFR β | ici (fork) | — | Audit des réglages — Plan B7 |
| #1032 | Plan: steps and status (A, B, C) | ici (fork) | — | Plan de l'opérateur — Suivi |
| #1033 | Local AQ instance (php -S) sends mail through macOS sendmail: bounces land in… | ici (fork) | — | Outillage / CI / docs / process — Pas d'UI legacy |
