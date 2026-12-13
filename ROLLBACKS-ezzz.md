# Retours à legacy : tri des lignes du registre des écarts

Source : `docs/migration/GAP-LEGACY-VS-SWIFT.md` (dev-swift @ f310e28d), complété par `docs/CHANGELOG-LEGACY.md` et les issues ouvertes du 2026-12-13. Périmètre : les 188 lignes dont l'écart n'est pas `same` (UX change 77, ported with changes 76, new 30, dropped 3, not planned 2). Référence legacy : `87fe0d1c` sauf mention ; les références sont celles du registre (fourchettes parfois approximatives, à revérifier avant de citer).

Rappel : le registre décrit SwiftHFR « final » selon ses specs, pas le code ; une ligne marquée NON LIVRÉ a été vérifiée sur le lot (issue en attente) ou sur `App/`.

## Décisions

| Décision | Sens | Lignes |
|---|---|---|
| ROLLBACK | SwiftHFR revient au comportement legacy (pas un simple retrait déjà couvert) | 79 |
| MISSING | legacy l'a, SwiftHFR non : à porter | 2 |
| ALREADY-OPEN | une issue ouverte couvre déjà le retour | 5 |
| COVERED | retiré par l'une des issues #1898–#1905 | 21 |
| KEEP-NEEDED | écart nécessaire (sécurité, vie privée, App Review, fait HFR, accessibilité invisible) ; trois « à confirmer par ezzz » | 14 |
| NON LIVRÉ | évolution prévue (M5, en attente) mais absente de l'app : rien à défaire, son issue relève du tri #1906 | 19 |
| SANS ÉCART | ligne `dropped` / `not planned` dont la fonction legacy est inactive (code commenté, masqué) | 5 |
| CONFORME | `ported with changes` sans différence visible (H.1 a / a·master) : hors périmètre, listé pour être complet | 43 |
| **Total** | | **188** |

## Issues proposées

Difficulté : trivial / easy / medium / difficult. Priorité : high = visible sur les écrans principaux (listes, lecteur, compositeur, Messages).

| # | Titre | GAP | Réf. legacy | Ce qui change | Diff. | Prio. | Impact UI/UX |
|---|---|---|---|---|---|---|---|
| P01 | [SwiftHFR] Navigation: tab bar, titles, account menu and empty detail column as legacy | 008, 009, 978, 218, 007 | `Favorites.swift:807`, `MessagesView.swift:3256, 3909` (barre) ; `MainWindow.swift:803-818` (menu compte) ; `Common.swift:377-387`, `PhoneDisplayPolicy.swift:80-83` (titres) ; `MainWindow.swift:893-900` @ 87fe0d1c | Barre d'onglets masquée seulement dans les trois chemins legacy ; menu du compte sans « Gérer les comptes » ; titres `.inline` sur téléphone ; textes de la colonne de détail vide ; re-sélection de Catégories qui recharge la catégorie poussée sur Favoris. | medium | high | Le cadre de chaque écran principal redevient celui de HFR+. |
| P02 | [SwiftHFR] Lists: « Actualiser » buttons and system refresh as legacy, iPhone Duo cover screen included | 025, 713 | `MainWindow.swift:206-218, 712-723, 791, 835-846` ; `Favorites.swift:747-756, 799-805` ; `MPListView.swift:625-634, 669-676` ; `CoverScreenThumbActions.swift:1-35` @ 87fe0d1c | Bouton « Actualiser » sur Catégories, liste de sujets, Favoris, Messages (en bas de la colonne sur l'écran externe du Duo, avec « Retour ») ; `.refreshable` système là où legacy l'a (le tirage maison part avec #1904). | medium | high | Rafraîchir se fait comme dans HFR+ sur les quatre listes. |
| P03 | [SwiftHFR] Forum list pager as legacy (first / previous / N / last / next, page sheet) | 024 | `MainWindow.swift:926-1000` @ 2440d79 | Barre de pagination legacy toujours visible et feuille de page ; garder « y+ » quand HFR ne donne qu'une borne basse. | medium | high | Pagination des listes identique à HFR+. |
| P04 | [SwiftHFR] Lists look: legacy list styles, margins, selected row, flag tint and compact mode scope | 799, 1073, 1107, 1347, 1848, 027, 201 | `Favorites.swift:429, 666, 744-745` ; `MainWindow.swift:663, 789-790, 1878-1903` ; `Common.swift:702-722, 3371-3392, 3669-3676` ; `Common.swift:204-206` @ 87fe0d1c | Pas de style inset-grouped imposé, marges larges, barre latérale système, ligne sélectionnée pleine en `actionTintColor` texte blanc, teinte de drapeau sur toute la ligne (0,12 / 0,18), mode compact limité à Favoris et Réglages. | medium | high | Les listes retrouvent les marges, teintes et sélection de HFR+. |
| P05 | [SwiftHFR] Favoris as legacy: « Lu », visited rows, super favourites, no unread filter, fold menu | 033, 034, 1058, 1450, 1711 | `Favorites.swift:44-47, 102-137, 581-594, 796-846, 922-940, 1091-1094, 1129-1131, 1181-1188` @ 87fe0d1c / 2fe43da3 | « Lu » retire la ligne sans « Annuler » (écriture forum : #675) ; ligne visitée gardée au rechargement avec sa capsule ; super favoris teintés sans section ; retrait de « Non lus seulement » ; « Tout replier / déplier » en appui long ; le choix du mode dans le menu de l'onglet (CHANGELOG 73). | medium | high | L'écran Favoris se comporte comme celui de HFR+. |
| P06 | [SwiftHFR] Topic row menus as legacy (Page numéro sheet, labels, no added entries) | 028, 035 (+ libellé de 029) | `Common.swift:3050-3093, 3557-3600` @ 2440d79 ; `Favorites.swift:848-872` ; `Common.swift:3212` @ 87fe0d1c | « Page numéro… » en feuille ; pas d'annonce « Lien copié » ; retrait de « Ajouter aux favoris » des menus ; libellé « Supprimer » au lieu de « Retirer des favoris ». | easy | medium | Menus contextuels des lignes identiques à HFR+. |
| P07 | [SwiftHFR] Reader rendering under Legacy: message header, « cité N fois » bubble, link colour, avatar border | 051, 055, 1039, 1374, 1678 (+ reste de 1832) | `templatev2.htm:2-8` ; `style-liste-light.css:153-243, 339-341, 505-509, 577-582, 631-633` ; `LinkItem.m:237-241` @ 87fe0d1c | En-tête du message selon le gabarit legacy ; bulle « cité N fois » au lieu de la pilule ; liens à l'accent du thème ; bordure d'avatar 1 px ; date à 9 px fixe ; note « édité par » de legacy (CHANGELOG 1470). | medium | high | Chaque message s'affiche comme dans HFR+. |
| P08 | [SwiftHFR] Reader media and links as legacy: plain video links, no YouTube card, posted thumbnails, no external-link warning, WebKit link menu | 058, 1037, 1035, 912, 596 | `LinkItem.m:149-158` @ 2440d79 et `d645f525` ; `MessagesView.swift:1150-1235, 2646` ; `Common.swift:2243-2272` @ 87fe0d1c ; `MessagesView.swift:1241-1278` @ 2440d79 | Lien vidéo = lien simple ; pas de carte YouTube ; miniatures img3 telles que postées ; un lien externe s'ouvre sans avertissement ; appui long = menu WebKit avec aperçu. Garder : chargement sans cookie, pas d'hôte privé (sécurité). | medium | medium | Images, vidéos et liens des messages se comportent comme dans HFR+. |
| P09 | [SwiftHFR] Image viewer as legacy (one image, legacy dismiss) | 057 | `Common.swift:2161` ; `MessagesView.swift:1255-1275` @ 2440d79 | Une image en plein écran, sans galerie ni balayage, fermeture comme legacy ; enregistrer et copier le lien gardés. | easy | medium | Visionneuse identique à HFR+. |
| P10 | [SwiftHFR] Reader chrome as legacy: page buttons, title, refresh anchor, timeout, « + » button, « … » menu | 060, 1831, 1207, 750, 102, 225 | `MessagesView.swift:3274-3279, 3668-3704, 4722, 4963-5100, 5483-5488, 5575-5600, 5664-5676, 5832-5842` @ 87fe0d1c ; `Common.swift:261-280` @ 2fe43da3 | Boutons « Page suivante » / « Actualiser » en accent comme legacy ; titre inerte ; actualiser garde la place par ancre de message ; délai de 10 s ; « Bouton + » par défaut réponse rapide, « Répondre » dans « … » dans tous les modes, caché en paysage iPhone ; « … » en `ellipsis`. | medium | high | Le lecteur se pilote comme celui de HFR+. |
| P11 | [SwiftHFR] Message menu as legacy: share sheet, delete rule, filter entry, AQ | 064, 097, 036, 069 | `MessagesView.swift:111-135, 196-307, 252-256, 325-340, 1965-1971, 1993-2030` @ 87fe0d1c / 2440d79 ; `Favorites.swift:743-780` | « Link » ouvre la feuille de partage ; « Supprimer » masqué sur le premier message de chaque page ; « Filtrer les posts » seulement depuis Favoris ; AQ sans « Plussoyer » ni notice ; bascule « Citer ☐/☑ » sans confirmation (CHANGELOG 79). | easy | medium | Le menu « + » d'un message est celui de HFR+. |
| P12 | [SwiftHFR] Dialogs as legacy: no added discard questions, legacy alert titles and buttons | 068, 070, 085, 091, 093, 097, 099 | `MessagesView.swift:2059-2085, 5521-5523` ; `AnswerView.swift:1909, 1936-1941` ; `MPStorage.m:91`, `AppSettingsView.swift:735` @ 87fe0d1c | Retirer les questions d'abandon et glissements refusés de #1169 (Bookmark, AQ, alerte, sondage), la confirmation de « Vider » et de la suppression d'historique ; titres d'alerte et boutons Non / Oui de legacy (#1151, #1180, #1333). | easy | medium | Fenêtres et alertes disent la même chose que dans HFR+. |
| P13 | [SwiftHFR] Composer flow as legacy: after-send reload, iPad cover, drafts, archived drafts import | 080, 653, 096, 098, 114, 703 | `MessagesView.swift:5120-5150, 5429-5443` ; `AnswerView.swift:30-37, 137-272, 678-705` @ 87fe0d1c / 2fe43da3 | Après un envoi, recharger la page seulement si c'était la dernière, place gardée ; couverture plein écran sur iPad ; pas de brouillon pour l'édition, le nouveau MP (et nouveau sujet selon 87fe0d1c) ; importer les brouillons archivés legacy ; tailles des boutons du compositeur (CHANGELOG 1129). | medium | high | Écrire et envoyer se passe comme dans HFR+. |
| P14 | [SwiftHFR] Composer: « Fractionner la citation » and BBCode in the text edit menu, as legacy | 084 | `AnswerView.swift:3343-3362` @ 87fe0d1c ; `ReplyComposer.swift:59-175` | Actions dans le menu d'édition du texte (vue texte UIKit enveloppée, `TextEditor` n'a pas ce point d'accroche). | difficult | low | Mise en forme accessible là où HFR+ la met. |
| P15 | [SwiftHFR] Smileys and GIFs as legacy: panel sections, keyword switch, GIF recents | 087, 088, 089 | `AnswerView.swift:1061-1064, 1280-1317, 2294-2340` ; `ReplySmileyCatalog.swift:110-153` | Retirer « Mes smileys » ; « Tous les mots clés » désactivé par défaut (valeur stockée gardée) ; porter les GIF récents. | easy | low | Panneaux smileys et GIF identiques à HFR+. |
| P16 | [SwiftHFR] MP list as legacy: one list, page 1, unread look, storage thread | 110, 112, 227, 1074 | `MPListView.swift:154-173, 313-325, 406-483, 440-450, 775-793` @ 87fe0d1c / 2440d79 ; `MPStorage.m:713` | Une seule liste avec « Interlocuteurs multiples » ; page 1 (`ObjCMPTopicsLoaderWorker.m:9-21`) rechargée après 30 s ; non lu = titre semi-gras et capsule grise, sans point ni pilule ; fil MPStorage visible (à confirmer). | medium | high | L'onglet Messages redevient celui de HFR+. |
| P17 | [SwiftHFR] Forum search screen as legacy | 131 | `ForumSearchView.swift:167-232, 360-376` @ 2440d79 / 87fe0d1c | Bouton « Annuler » et loupe comme legacy, recherche annulée en quittant, pas d'aide sous 4 lettres (CHANGELOG 72) ; ligne de résultat : #1716. | easy | medium | Recherche identique à HFR+. |
| P18 | [SwiftHFR] Réglages layout as legacy: sections, theme menu, text size picker | 140, 1686, 1213, 200 | `AppSettingsView.swift:351-355, 376, 422, 494-503` @ 87fe0d1c ; `Common.swift:212-243` | Sections et ordre de legacy (« Général », « Thème », icône en dernier) ; « Thème » en menu dans la page ; taille du texte en choix 100 / 110 / 120 / 130 % (une valeur de curseur stockée ramenée au cran le plus proche). | medium | medium | Réglages présentés comme dans HFR+ (après le tri de #1903). |
| P19 | [SwiftHFR] Wording as legacy: « vous » and legacy labels everywhere | 1178, 161 (+ textes de 218) | `AppSettingsView.swift:260` ; `Favorites.swift:669` ; `MPListView.swift:583` ; `AddAccountView.swift:10-97` @ 87fe0d1c | Tous les textes de l'app en « vous » ; « Ajouter un pseudo », « Valider » ; textes de la colonne vide de legacy. | medium | high | L'app parle comme HFR+. |
| P20 | [SwiftHFR] Accounts and profile as legacy: logout, manage list, session date, list toggle | 163, 246, 209 | `Favorites.swift:869-904` ; `MainWindow.swift:242-248, 291` ; `AccountMenuViews.swift:11-26` ; `MessagesView.swift:3663-3694` @ 87fe0d1c | « Déconnexion » sans confirmation ; pas de date d'expiration de session ; après liste noire/blanche depuis la fiche, la fiche se ferme et la page se recharge ; avatars des comptes : #1718. | easy | medium | Gestion des comptes identique à HFR+. |
| P21 | [SwiftHFR] No iCloud sync legacy lacks: settings, super favourites, smiley favourites, reading position, upload history | 141, 184, 185, 091 (synchro) | `AppSettingsView.swift:86-109` ; `MessagesView.swift:796-801` ; `ReplyService.swift:1812-1918` @ 2440d79 | Données et réglages sur l'appareil seulement ; position de lecture en mémoire ; valeurs déjà synchronisées gardées localement, rien d'effacé. La synchro des comptes (réglage) est #1903. | medium | low | Invisible pour qui n'a qu'un appareil ; plus de reprise entre appareils. |
| P22 | [SwiftHFR] MP notifications as legacy: tap, text, permission prompt | 011, 191, 1172 | `Common.swift:32-48` ; `MainWindow.swift:1218-1221` ; `MPBackgroundService.swift:98-101, 140-157` ; `HFRswiftApp.swift:27-29` @ 87fe0d1c | Le toucher ouvre l'onglet Messages et le recharge ; texte unique « Vous avez un nouveau message privé » ; autorisation demandée au lancement. | easy | medium | Notifications identiques à HFR+. |
| P23 | [SwiftHFR] Liquid Glass surfaces as legacy | 222, 223, 226 | `LiquidGlass.swift:12-77` ; `AddAccountView.swift:67-70` ; `ForumSearchView.swift:379` ; `PollView.swift:162` ; `AnswerView.swift:1162, 1951` ; `MessagesView.swift:4356, 4849, 5061` @ 2440d79 | Verre sur la carte d'ajout de compte, sa touche, la carte de recherche, le panneau de sondage ; `.thinMaterial` sur les cinq feuilles. | easy | low | Matières identiques à HFR+. |

Contrôle : lignes rattachées par issue — P01 : 007, 008, 009, 218, 978 ; P02 : 025, 713 ; P03 : 024 ; P04 : 027, 799, 1073, 1107, 1347, 1848, 201 ; P05 : 033, 034, 1058, 1450, 1711 ; P06 : 028, 035 ; P07 : 051, 055, 1039, 1374, 1678 ; P08 : 058, 596, 1035, 1037, 912 ; P09 : 057 ; P10 : 060, 750, 1207, 1831, 102, 225 ; P11 : 036, 064, 069, 097 ; P12 : 068, 085, 091, 093, 099 ; P13 : 080, 096, 098, 703, 653, 114 ; P14 : 084 ; P15 : 087, 088, 089 ; P16 : 110, 112, 1074, 227 ; P17 : 131 ; P18 : 140, 1213, 1686, 200 ; P19 : 1178, 161 ; P20 : 209, 163, 246 ; P21 : 141, 184, 185 ; P22 : 011, 191, 1172 ; P23 : 222, 223, 226.

### Compléments du CHANGELOG (écarts sans ligne GAP propre)

| CHANGELOG | Écart | Issue proposée |
|---|---|---|
| 72 | Aide pour les mots de moins de 4 lettres dans la recherche | P17 |
| 73 | Choix « Drapeaux & Favoris » / « Favoris uniquement » dans le menu de l'onglet | P05 |
| 79 | Confirmation après chaque bascule « Citer ☐/☑ » | P11 |
| 1129 | Taille des boutons fermer / brouillons / envoyer du compositeur | P13 |
| 1261, 1263, 1265, 1333 | Boutons nommés, glissement refusé, question du presse-papiers, titres d'alerte | P12 |
| 1342 | Feuille « Page numéro » agrandissable | P06 |
| 1470 | Note « édité par » en italique sans « Message » | P07 |
| 1751 | Lignes Bookmarks et AQ en densité et couleurs du thème | P04 |

### Issues ouvertes liées (à ne pas doublonner)

#429 (glissement qui enregistre le brouillon), #437 (emoji bloqués à la frappe), #676 (menu de ligne MP), #1845 (luminosité du gris classique), #675 (« Lu » côté forum, P05), #677 (« Éditer » en premier, P11), #1699 (sous-titre « N / M », P10), #1700 (sonde d'actualisation, P10), #1703 (« Effacer » recherche dans le sujet), #1716 (ligne de résultat de recherche, P17), #1718 et #1147 (menu du compte, P01/P20), #1309 (états chargement / vide / erreur, décision), #1312 (tirage sur profil, Bookmarks, AQ, décision), #1722, #1721, #1720, #1708, #1704, #1702, #1701 (autres retours « as legacy » déjà ouverts, hors registre).

### À confirmer par ezzz

GAP-065 (routage des liens du forum), GAP-1297 (liste noire déconnecté), GAP-1650 (bouton répondre d'un sujet fermé) : legacy y a un défaut (lien ouvert comme un sujet, faux succès, compositeur qui échoue) ; gardés en KEEP-NEEDED sauf avis contraire. GAP-1074 (fil MPStorage visible) : ROLLBACK proposé, l'écart masque un fil technique.

## Ligne par ligne

| GAP | Fonction | Écart / H.1 | Décision | Issue proposée ou couvrante | Raison |
|---|---|---|---|---|---|
| GAP-002 | Start tab | ported with changes / a·master | CONFORME | — | Réglage d'écran de départ repris du `master` legacy, défaut Favoris ; #1903 vérifie qu'il est dans les Réglages @ 87fe0d1c. |
| GAP-004 | MP badge on Messages tab | ported with changes / a | CONFORME | — | Source du compteur différente, badge identique à l'écran. |
| GAP-005 | AQ badge on Plus tab | ported with changes / a | CONFORME | — | Même badge AQ ; ajout mineur sur la ligne Alertes Qualitay. |
| GAP-007 | Tab reselect refreshes | ported with changes / a | MISSING | P01 | La re-sélection de Catégories ne recharge pas une catégorie poussée sur la pile Favoris (`Favorites.swift:357`, `MainWindow.swift:893-900` @ 87fe0d1c). |
| GAP-008 | Tab bar in the reader | UX change / b | ROLLBACK | P01 | Barre d'onglets masquée dès qu'un sujet est ouvert ; legacy ne la masque que dans trois chemins. |
| GAP-009 | Account menu | UX change / b | ROLLBACK | P01 | Entrée « Gérer les comptes » ajoutée, position et présence par écran différentes ; voir aussi #1147, #1718, #1166. |
| GAP-010 | Home-screen quick actions | not planned / — | SANS ÉCART | — | Actions rapides déclarées mais sans effet dans legacy (UXD-23). |
| GAP-011 | MP notification tap | ported with changes / b·operator | ROLLBACK | P22 | Le toucher ouvre la conversation ; legacy ouvre l'onglet Messages et le recharge. |
| GAP-012 | Universal links | new / b | NON LIVRÉ | #228 | LOT-138 en attente (M5) : rien à retirer ; #1906. |
| GAP-013 | State restoration | new / b·operator | NON LIVRÉ | #235 | LOT-145 en attente (M5). |
| GAP-014 | Keyboard shortcuts | new / b | NON LIVRÉ | #239 | LOT-149 en attente (M5). |
| GAP-015 | Spotlight | new / b | NON LIVRÉ | #240 | LOT-150 en attente (M5). |
| GAP-016 | Home "À suivre" | new / b·operator | NON LIVRÉ | #233, #234 | LOT-143/144 en attente (M5). |
| GAP-020 | Catégories list | ported with changes / a | CONFORME | — | Liste plate rétablie par #427. |
| GAP-021 | Category icons | ported with changes / a | CONFORME | — | Mêmes icônes (#427). |
| GAP-022 | Sub-forum choice | ported with changes / a | CONFORME | — | Menu sous-forum comme legacy (#427). |
| GAP-023 | Topic filter Tous / Favoris / Suivis / Lus | ported with changes / a | CONFORME | — | Filtre segmenté rétabli (#427, #875). |
| GAP-024 | Forum list paging | UX change / b·needed | ROLLBACK | P03 | Pagineur pilule visible seulement en fin de liste ; legacy : barre première / précédente / N / dernière / suivante + feuille de page. Garder « y+ » (KEEP-NEEDED, fait HFR : fenêtre du pager). |
| GAP-025 | Refresh | UX change / b·operator | ROLLBACK | P02 | Plus de bouton « Actualiser » ; tirage haut et bas maison. Le tirage par le bas est couvert par #1904 ; le bouton et le `.refreshable` système reviennent ici. |
| GAP-026 | Topic row layout | ported with changes / a | COVERED | #1898 | Ligne par défaut comme legacy ; la ligne dense est derrière Expérimental. |
| GAP-027 | Flag row tint | ported with changes / a | ROLLBACK | P04 | Teinte de drapeau en pilule arrondie à 0,6 de `RowTint` ; legacy : ligne entière, alphas 0,12 / 0,18. |
| GAP-028 | Topic context menu | ported with changes / b | ROLLBACK | P06 | « Page numéro… » en alerte (legacy : feuille), annonce « Lien copié » ajoutée. |
| GAP-029 | Swipes | UX change / b | COVERED | #1904 | Balayages ajoutés (« Ajouter aux favoris »…) retirés par #1904 ; le libellé « Supprimer » de legacy va dans P06. |
| GAP-032 | Flags and favourites together | ported with changes / a | CONFORME | — | Mêmes libellés (#824). |
| GAP-033 | Super favourites | ported with changes / a | ROLLBACK | P05 | Les super favoris forment une section en tête ; legacy ne fait que teinter la ligne (CHANGELOG 73). |
| GAP-034 | Mark read (Lu) | UX change / b | ROLLBACK | P05 | « Lu » avec « Annuler », ligne gardée jusqu'au rechargement ; legacy @ 2fe43da3 retire la ligne. L'écriture côté forum est #675. |
| GAP-035 | Remove favourite | ported with changes / a | ROLLBACK | P06 | « Ajouter aux favoris » dans le menu de toute ligne et « Retirer des favoris » : absents de legacy (« Supprimer »). |
| GAP-036 | Filter posts from favourites | UX change / b·needed | ROLLBACK | P11 | « Filtrer les posts » ajouté au « … » du lecteur ; legacy : lignes de Favoris seulement. L'alerte par mail seule reste (lecture sans cookie, KEEP-NEEDED). |
| GAP-037 | Logged-out lists | ported with changes / a | CONFORME | — | Invite déconnectée de legacy. |
| GAP-038 | Apple category for App Review | ported with changes / a | KEEP-NEEDED | — | Catégorie 25 masquée pour App Review. |
| GAP-040 | Bookmarks list | ported with changes / a | CONFORME | — | Même liste ; écarts invisibles (copie locale). |
| GAP-799 | Side margins of the card lists | UX change / b·operator | ROLLBACK | P04 | Marges latérales compactes 10 / 7 pt ; legacy : marges larges fixes (`Favorites.swift:429`). |
| GAP-1058 | Favoris unread filter | new / b·operator | ROLLBACK | P05 | Filtre « Non lus seulement » absent de legacy (retrait non couvert par #1898–#1905). |
| GAP-1073 | List style in an iPad column | UX change / b | ROLLBACK | P04 | Style inset-grouped explicite ; legacy ne fixe aucun style de liste. |
| GAP-1107 | List look | UX change / b | ROLLBACK | P04 | Look carte unique, barre latérale en cartes ; legacy : pas de style, barre latérale système. La variante dense est #1898. |
| GAP-1347 | Selected row in an iPad split | UX change / b·operator | ROLLBACK | P04 | Ligne sélectionnée en teinte d'accent 20–30 % ; legacy : rectangle plein `actionTintColor`, texte blanc. |
| GAP-1450 | Favoris: categories on demand | ported with changes / a·master | ROLLBACK | P05 | « Tout replier / Tout déplier » seulement dans « Options » ; legacy : menu d'appui long du bouton. |
| GAP-1711 | Favoris visited state | ported with changes / b·operator | ROLLBACK | P05 | Ligne ouverte en poids normal sans capsule jusqu'au rechargement ; legacy la garde visitée au rechargement, capsule comprise. |
| GAP-1848 | Pin and unread-pages capsule under Legacy | ported with changes / b·operator | ROLLBACK | P04 | Sous Legacy, la ligne sélectionnée garde les couleurs non sélectionnées ; revient avec le fond plein de GAP-1347 (pin et capsule blancs). Autres thèmes : #1900. |
| GAP-050 | Page rendering | ported with changes / a | CONFORME | — | WKWebView sans script de page (sécurité), rendu identique. |
| GAP-051 | Message header | UX change / b | ROLLBACK | P07 | En-tête sur une ligne, « + » en accent : à aligner sur `templatev2.htm:2-8` (pseudo, date, « + »). |
| GAP-053 | Body text size | ported with changes / a | CONFORME | — | Même calcul de taille. |
| GAP-054 | Signatures | ported with changes / a | CONFORME | — | Même réglage ; séparateur de signature seul retiré. |
| GAP-055 | Quote blocks | ported with changes / a | ROLLBACK | P07 | « Cité N× » en pilule ; legacy : bulle avec le nombre (`LinkItem.m:237-238`). Voir GAP-1039. |
| GAP-056 | Image loading | UX change / b·needed | KEEP-NEEDED | — | Politique C : sans cookie, pas d'hôte privé (sécurité) ; images toujours chargées comme legacy. Les modes Wi-Fi / toucher sont #1898. |
| GAP-057 | Image viewer | UX change / b | ROLLBACK | P09 | Galerie HD avec balayage, fermeture toujours visible, pas de glisser pour fermer ; legacy : une image en plein écran. |
| GAP-058 | Videos | UX change / b·needed | ROLLBACK | P08 | Legacy @ 87fe0d1c : plus d'intégration, le lien vidéo reste un lien, pas de réglage. Le réglage « Vidéos » part avec #1903. |
| GAP-060 | Page controls | ported with changes / b | ROLLBACK | P10 | Capsule opaque noire/blanche par contraste, ‹ grisé ; legacy : bouton d'accent proéminent (`MessagesView.swift:4971-5017` @ 87fe0d1c). Tirage aux bouts : #1904. |
| GAP-061 | Page navigator | UX change / b | NON LIVRÉ | #201 | LOT-110 en attente (M5). |
| GAP-062 | Page scrubber | new / b | NON LIVRÉ | #203 | LOT-112 en attente (M5). |
| GAP-063 | First unread | UX change / b | NON LIVRÉ | #418 | Bandeau « Nouveau » (LOT-178) en attente ; le séparateur legacy est livré. |
| GAP-064 | Message actions | ported with changes / a | ROLLBACK | P11 | « Link » copie le lien ; legacy ouvre la feuille de partage. « Éditer » en premier : #677. |
| GAP-065 | Link handling | UX change / b·operator | KEEP-NEEDED | — | À confirmer par ezzz : legacy ouvrait listes et profils comme un sujet (défaut, CHANGELOG 19, 53). |
| GAP-067 | Filter posts | ported with changes / a | CONFORME | — | Même filtre. |
| GAP-068 | Bookmark from a message | ported with changes / b·operator | ROLLBACK | P12 | Feuille de titre : glissement refusé et « Annuler » qui demande (#1169), activation MPStorage demandée. |
| GAP-069 | AQ from a message | UX change / b·operator | ROLLBACK | P11 | « Plussoyer » l'AQ d'un autre membre et notice avant création ; legacy refuse (« déjà signalé »). Question d'abandon : P12. |
| GAP-070 | Moderator alert | ported with changes / b·needed | KEEP-NEEDED | — | Succès sur la phrase de HFR, adresse mail hors source (Q-10). La question d'abandon (#1169) va dans P12. |
| GAP-071 | Swipe between pages | ported with changes / a | COVERED | #1902 | L'écart `[code]` vient de `reader.css` (cellules qui défilent) : disparaît avec la feuille legacy ; le réglage « Changer de page en balayant » relève de #1903. |
| GAP-072 | Continuous scrolling | new / b | NON LIVRÉ | #238 | LOT-148 en attente (M5). |
| GAP-073 | Quick-reply bar and quote tray | new / b | NON LIVRÉ | #243 | LOT-153 en attente (M5). |
| GAP-229 | Separation between messages | UX change / b | COVERED | #1900 | Sous Legacy, filet de legacy (GAP-1832) ; le filet renforcé des autres thèmes part avec eux. |
| GAP-596 | Reader link long-press menu | UX change / b·operator | ROLLBACK | P08 | Menu d'appui long maison sans aperçu ; legacy : menu WebKit avec aperçu. |
| GAP-595 | Default avatar in the reader | ported with changes / a | CONFORME | — | Silhouette grise comme legacy. |
| GAP-750 | Topic load timeout | ported with changes / b·operator | ROLLBACK | P10 | Délai 30 s ; legacy : 10 s puis « Le chargement du topic a expiré. Réessayez. » |
| GAP-1035 | Rehosted thumbnails and mediums | UX change / b·operator | ROLLBACK | P08 | Miniatures img3 `.th.`/`.md.` chargées en taille réelle dans la page ; legacy les montre telles que postées. |
| GAP-807 | New-message line | UX change / b·operator | COVERED | #1900 | Sous Legacy, ligne de 2 px de legacy ; la ligne « Nouveau » des autres thèmes part avec eux. |
| GAP-1037 | Plain YouTube link in a message | UX change / b·operator | ROLLBACK | P08 | Carte vignette YouTube sous le lien ; legacy : simple lien. |
| GAP-682 | Stacked-reader count | ported with changes / a·master | CONFORME | — | Même capsule de pile. |
| GAP-1207 | Reader refresh from the page ends | UX change / b·operator | ROLLBACK | P10 | Position gardée par décalage, sans ancre de message ; legacy : ancre (`68f7cf0d`, `3f9a6835`) et bouton du bas. Le tirage part avec #1904 ; sonde de fin : #1700. |
| GAP-1039 | « Message cité N fois » | UX change / b·operator | ROLLBACK | P07 | Pilule « Cité N× » ; legacy : bulle au pied du message. |
| GAP-912 | Image dans un lien | UX change / b | ROLLBACK | P08 | Confirmation avant toute page externe ; legacy suit le lien sans avertir. |
| GAP-1297 | Blocking logged out | UX change / b·operator | KEEP-NEEDED | — | À confirmer par ezzz : legacy affiche « BIM! » sans rien enregistrer (faux succès). |
| GAP-1374 | Couleur des liens du message | UX change / b·operator | ROLLBACK | P07 | Liens à 4,5:1 sous Legacy ; legacy : accent du thème. |
| GAP-1650 | Reply button without an answer form | UX change / b·operator | KEEP-NEEDED | — | À confirmer par ezzz : legacy ouvre un compositeur qui échoue (« URL manquante »). |
| GAP-1678 | Message header and margins at the default size | ported with changes / a | ROLLBACK | P07 | Bordure d'avatar de 1 px absente, date sous 9 px aux petites tailles (plancher #1237). |
| GAP-1681 | Line before the first new message | UX change / b·operator | COVERED | #1900 | Deux lignes sous Legacy ; la ligne unique des autres thèmes part avec eux. |
| GAP-1680 | Modern message header tint | UX change / b·operator | COVERED | #1900 | Aucune teinte sous Legacy ; teintes des autres thèmes. |
| GAP-1682 | Smiley tap in a message | ported with changes / a | CONFORME | — | Même feuille de smiley. |
| GAP-1832 | Reader sheet under the Legacy theme | ported with changes / a | ALREADY-OPEN | #1845 | Luminosité du gris classique sombre : #1845 ; pilule Cité et planchers de contraste : P07. |
| GAP-1831 | Reader title page line and page sheet | UX change / b | ROLLBACK | P10 | Un toucher sur le titre ouvre la feuille de page ; legacy : titre inerte, choix dans « … ». La pastille Duo est #1898 ; sous-titre : #1699. |
| GAP-080 | Reply | ported with changes / a | ROLLBACK | P13 | Après un envoi le lecteur ouvre le dernier message ; legacy recharge la page seulement sur la dernière page, place gardée. |
| GAP-081 | Quote | ported with changes / a | CONFORME | — | Même citation. |
| GAP-082 | Quote a selection | ported with changes / a | CONFORME | — | « Citer extrait », « Citer gras » présents. |
| GAP-083 | Multi-quote | UX change / b | NON LIVRÉ | #243 | Bac de citations (LOT-153) en attente ; bascule par message comme legacy (UXD-17). |
| GAP-084 | Quote splitting | UX change / b·operator | ROLLBACK | P14 | Bouton de la barre de mise en forme ; legacy : menu d'édition du texte (`AnswerView.swift:3343-3362` @ 87fe0d1c). |
| GAP-085 | Formatting | UX change / b | ROLLBACK | P12 | Barre derrière « Aa » comme legacy @ 87fe0d1c ; reste la question du presse-papiers (#1180) et les actions du menu d'édition (P14). |
| GAP-087 | Smileys | ported with changes / a | ROLLBACK | P15 | Section « Mes smileys » absente du panneau legacy (défaut, favoris du forum, favoris de l'app). |
| GAP-088 | Smiley search | UX change / b·operator | ROLLBACK | P15 | « Tous les mots clés » activé par défaut ; legacy : désactivé. |
| GAP-089 | GIFs | ported with changes / b·needed | MISSING | P15 | Pas de GIF récents (legacy les a). Avis N1 et clé injectée : KEEP-NEEDED (vie privée). |
| GAP-090 | Image upload | ported with changes / a | CONFORME | — | Même envoi d'image ; l'uploader V2 est #1898. |
| GAP-091 | Upload history | UX change / b·operator | ROLLBACK | P12 | Suppression confirmée avec phrase « l'image reste en ligne » ; synchro iCloud de l'historique : P21. |
| GAP-092 | Drafts | UX change / b | ALREADY-OPEN | #429 | Brouillons par sujet = legacy @ 2fe43da3 ; le glissement vers le bas qui enregistre est #429. |
| GAP-093 | Archived drafts | ported with changes / a·master | ROLLBACK | P12 | « Vider » demande confirmation (#1179) ; legacy vide directement. |
| GAP-094 | Preview before send | new / b | NON LIVRÉ | #242 | LOT-152 en attente (M5). |
| GAP-095 | Emoji | UX change / b | ALREADY-OPEN | #437 | Emoji bloqués à la frappe comme legacy (UXD-16). |
| GAP-096 | Edit own message | ported with changes / a | ROLLBACK | P13 | Brouillon pour l'édition ; legacy : pas de brouillon. |
| GAP-097 | Delete own message | UX change / b | ROLLBACK | P11 | « Supprimer » offert sur le premier bloc des pages suivantes ; legacy le masque sur le premier message de chaque page. Libellés des boutons : P12. |
| GAP-098 | New topic | ported with changes / a | ROLLBACK | P13 | Brouillon de nouveau sujet persistant ; legacy le perd (à revérifier @ 87fe0d1c). |
| GAP-099 | Poll creation | ported with changes / b·operator | ROLLBACK | P12 | Question d'abandon du sondage (#1169) ; le sondage lui-même est legacy @ 2fe43da3. |
| GAP-100 | Send errors | UX change / a | KEEP-NEEDED | — | Dire si un message a pu partir évite un double envoi (fait HFR : POST parti sans réponse). |
| GAP-101 | Session expiry while composing | UX change / b | NON LIVRÉ | #232 | Feuille d'expiration (LOT-142) en attente ; toast comme legacy (UXD-19). |
| GAP-102 | "+" button modes | UX change / b·operator | ROLLBACK | P10 | Défaut « Répondre comme le forum » (legacy : réponse rapide), « Répondre » dans « … » seulement en mode « Pas d'icône », bouton gardé en paysage iPhone, bouton « Répondre » dans la barre du bas. |
| GAP-703 | Archived drafts on the update | UX change / b·operator | ROLLBACK | P13 | Brouillons archivés legacy non importés à la mise à jour : ils disparaissent pour l'utilisateur. |
| GAP-653 | Composer height and controls (iPhone) | UX change / b·operator | ROLLBACK | P13 | iPad : feuille au lieu de la couverture plein écran de legacy. Composer moderne : #1898. |
| GAP-110 | MP list | ported with changes / b·operator | ROLLBACK | P16 | Liste paginée, rechargée à chaque apparition ; legacy : page 1, rechargée après 30 s. Tirage par le bas : #1904. |
| GAP-111 | Unread state | ported with changes / a | CONFORME | — | Même état non lu ; la teinte est GAP-227. |
| GAP-112 | One-to-one vs group MPs | UX change / b·operator | ROLLBACK | P16 | Sélecteur Tous / MP / MP multiples, plus de « Interlocuteurs multiples » ; legacy : une liste. |
| GAP-113 | Group MP reading | UX change / b | COVERED | #1898 | Lecture des MP de groupe comme des sujets = option « MP multiples → dark topic ». |
| GAP-114 | New MP | UX change / b | ROLLBACK | P13 | Brouillon par destinataire ; legacy : pas de brouillon. Plusieurs destinataires : LOT-182 en attente (#422). |
| GAP-115 | MP reply | ported with changes / a | CONFORME | — | Même réponse MP. |
| GAP-116 | Mark unread | ported with changes / a | ALREADY-OPEN | #676 | Lecteur comme legacy ; menu de ligne de la liste MP : #676. |
| GAP-117 | Delete MP thread | ported with changes / a·master | ALREADY-OPEN | #676 | Suppression depuis le menu de ligne : #676. |
| GAP-118 | Group members | new / b | NON LIVRÉ | #421 | LOT-181 en attente (M5). |
| GAP-119 | MPStorage flags on MP rows | ported with changes / a | CONFORME | — | Suit MPStorage comme legacy ; la partie option est #1898. |
| GAP-230 | MP avatar | ported with changes / a | CONFORME | — | Avatar affiché comme prévu par legacy (son cache n'était jamais rempli). |
| GAP-1074 | MPStorage thread in the MP list | new / b | ROLLBACK | P16 | Fil MPStorage masqué ; legacy l'affiche comme un MP. À confirmer par ezzz. |
| GAP-858 | Group MP position kept in the app | new / b·operator | COVERED | #1898 | Option « MP multiples → dark topic ». |
| GAP-131 | Forum search form | UX change / b | ROLLBACK | P17 | « Annuler » dans la ligne de résultats, pas de loupe, la recherche continue en quittant ; voir #1716 (ligne de résultat). |
| GAP-133 | Banned words | UX change / b·needed | KEEP-NEEDED | — | Mots interdits refusés avec avertissement (App Review, Q-7). |
| GAP-134 | Results paging | ported with changes / a | CONFORME | — | Même pagination. |
| GAP-135 | Search in a topic | ported with changes / a | CONFORME | — | Même recherche dans le sujet ; « Effacer » : #1703. |
| GAP-140 | Settings screen | UX change / b·operator | ROLLBACK | P18 | « Thème » en écran propre, section « Affichage » ; sections Sécurité et Expérimental : #1903, #1898. |
| GAP-141 | Where settings live | ported with changes / b·operator | ROLLBACK | P21 | Clés synchronisées dans iCloud KVS ; legacy : appareil seulement. |
| GAP-143 | Time-based auto theme | not planned / — | SANS ÉCART | — | Cellules masquées dans legacy (UXD-23). |
| GAP-144 | Dark brightness | ported with changes / a | CONFORME | — | Curseur de luminosité comme legacy @ 2fe43da3. |
| GAP-145 | Darker dark and OLED | new / a | COVERED | #1903 | « Style du thème sombre » (Plus sombre, OLED) absent de legacy. |
| GAP-146 | Accent colour | UX change / b | SANS ÉCART | — | Accent legacy gardé ; LOT-180 en attente (#420). |
| GAP-147 | Seasonal theme | UX change / b·operator | COVERED | #1899 | Thèmes de saison. |
| GAP-148 | Alternate icons | UX change / b·operator | COVERED | #1901 | Icônes et sélecteur. |
| GAP-150 | Open links in default browser | new / a·master | CONFORME | — | Réglage legacy @ 2fe43da3. |
| GAP-151 | Crédits, Charte | ported with changes / a | KEEP-NEEDED | — | Contact privé non repris : pas d'adresse dans le source (Q-10). |
| GAP-152 | Maintenance | UX change / a·master | CONFORME | — | Comme legacy @ 2fe43da3 ; écarts de texte mineurs. |
| GAP-153 | Smiley size, video rows | dropped / — | SANS ÉCART | — | Lignes commentées dans legacy. |
| GAP-209 | Pseudo lists after a toggle from the profile | UX change / b | ROLLBACK | P20 | Depuis un lien, la fiche reste ouverte avec la phrase ; legacy la ferme et recharge. |
| GAP-729 | Theme gallery | new / b·operator | COVERED | #1900 | Galerie de thèmes. |
| GAP-903 | Experimental options | new / b·operator | COVERED | #1898 | Menu Expérimental. |
| GAP-1213 | Light style and theme tiles | new / b·operator | ROLLBACK | P18 | Tuiles Clair / Sombre / Système ; legacy : menu. « Style du thème clair » : #1903. |
| GAP-1178 | App voice (« tu » or « vous ») | UX change / b·operator | ROLLBACK | P19 | Textes en « tu » ; legacy : « vous ». |
| GAP-735 | Fête nationale overlay | UX change / b·operator | COVERED | #1899 | Fête nationale. |
| GAP-732 | Samain themes | UX change / b·operator | COVERED | #1899 | Samain. |
| GAP-1663 | Default icon and theme | ported with changes / b·operator | COVERED | #1900, #1901 | Thème « OG clair » (#1900) et icône principale (#1901). |
| GAP-1686 | Réglages display section | UX change / b·operator | ROLLBACK | P18 | Section « Affichage » ; legacy : réglages dans « Général », « Thème » à part, icône en dernier. |
| GAP-160 | Multi-account store | ported with changes / a | CONFORME | — | Stockage différent, invisible. |
| GAP-161 | Add account | UX change / b | ROLLBACK | P19 | « Ajouter un compte », « Se connecter » ; legacy : « Ajouter un pseudo », « Valider ». |
| GAP-163 | Remove / log out | UX change / b | ROLLBACK | P20 | « Déconnexion » confirmée, « Retirer » dans la liste de gestion ; legacy : déconnexion directe. |
| GAP-164 | Credentials storage | ported with changes / a | CONFORME | — | Trousseau, invisible. |
| GAP-165 | Session at launch | ported with changes / a | CONFORME | — | Vérification de session, invisible. |
| GAP-166 | Account deletion | UX change / b | KEEP-NEEDED | — | Suppression de compte exigée par App Review (5.1.1(v)), pas d'adresse dans le source ; suite : #1726. |
| GAP-168 | iCloud keychain sync | new / b·operator | COVERED | #1903 | « Synchro des comptes dans iCloud », réglage absent de legacy. |
| GAP-169 | App lock | new / b·operator | COVERED | #1903 | Verrouillage de l'app, section Sécurité. |
| GAP-170 | Legacy data import | new / a | KEEP-NEEDED | — | Import des données legacy à la mise à jour, invisible. |
| GAP-246 | Session expiry | new / b·operator | ROLLBACK | P20 | « Session valable jusqu'au … » dans Comptes ; absent de legacy. |
| GAP-1420 | Profiles without `md_id` | ported with changes / a | CONFORME | — | Fait HFR (`md_id`), même consigne que legacy. |
| GAP-180 | Offline topics | dropped / — | SANS ÉCART | — | Hors ligne désactivé, comme legacy (inatteignable). |
| GAP-181 | MPStorage switch | UX change / b·needed | KEEP-NEEDED | — | Fusion sans remplacement (pas de perte de données) ; un seul interrupteur comme legacy. |
| GAP-182 | Blacklist sync | ported with changes / a | CONFORME | — | Synchro de la liste noire, invisible. |
| GAP-183 | Bookmarks sync | ported with changes / a | CONFORME | — | Bookmark gardé sur l'appareil si le forum échoue. |
| GAP-184 | iCloud KVS | new / b·operator | ROLLBACK | P21 | Super favoris, smileys favoris et réglages suivent l'identifiant Apple. |
| GAP-185 | Reading position | new / b·operator | ROLLBACK | P21 | Position de lecture stockée et synchronisée ; legacy : en mémoire. |
| GAP-186 | Caches | ported with changes / a | CONFORME | — | Caches, invisible. |
| GAP-190 | Background MP check | ported with changes / b·operator | COVERED | #1903 | Réglages d'intervalle et « Notifications » ; la vérification elle-même est legacy. |
| GAP-191 | Local notification | ported with changes / b·operator | ROLLBACK | P22 | Une notification par conversation ; legacy : « Vous avez un nouveau message privé ». |
| GAP-192 | App icon badge | ported with changes / b·needed | CONFORME | — | Badge comme legacy. |
| GAP-193 | "Vérifier HFR" App Intent | new / b | NON LIVRÉ | #231 | LOT-141 en attente (M5). |
| GAP-194 | Flag news notification | new / b | NON LIVRÉ | — | Notifications de drapeaux non livrées dans l'app. |
| GAP-195 | "On t'a cité" | new / b | NON LIVRÉ | #244 | LOT-154 en attente (M5). |
| GAP-1172 | Notification permission prompt | UX change / b·operator | ROLLBACK | P22 | Autorisation demandée quand un compte devient actif ; legacy : au lancement. |
| GAP-200 | Text size | UX change / b·operator | ROLLBACK | P18 | Curseur 70–130 % ; legacy : choix 100 / 110 / 120 / 130 %. |
| GAP-201 | Compact density | ported with changes / a | ROLLBACK | P04 | Mode compact sur toutes les listes ; legacy : Favoris et Réglages. |
| GAP-202 | VoiceOver | UX change / b | KEEP-NEEDED | — | Libellés VoiceOver (accessibilité), invisibles à l'écran. |
| GAP-203 | Accessibility pass | new / b | KEEP-NEEDED | — | Passe d'accessibilité, invisible à l'écran. |
| GAP-204 | Scrubber adjustable action | new / b | NON LIVRÉ | #203 | LOT-112 en attente (M5). |
| GAP-210 | Sidebar condition | UX change / a·master | CONFORME | — | Condition legacy @ 2fe43da3. |
| GAP-216 | iPhone Duo cover screen | UX change / a | CONFORME | — | Écran externe rempli (correctif, H.1 a). |
| GAP-217 | Fold / unfold continuity | ported with changes / a·master | CONFORME | — | Continuité pliage / dépliage legacy @ 2fe43da3. |
| GAP-218 | iPad Plus entries | UX change / b | ROLLBACK | P01 | Colonne de détail vide : « Choisis un sujet » ; legacy « Aucun topic sélectionné » / « Choisissez … dans la liste. ». |
| GAP-219 | Multi-window | ported with changes / a·master | CONFORME | — | Multi-fenêtre legacy @ 2fe43da3. |
| GAP-228 | App icon | ported with changes / a | COVERED | #1901 | Icône principale. |
| GAP-655 | iPhone Duo: FEAT-016 additions | new / b·operator | NON LIVRÉ | #160 | FEAT-016 en attente (M5). |
| GAP-713 | iPhone Duo cover-screen thumb actions | UX change / a·master | ROLLBACK | P02 | Écran externe du Duo : ni « Actualiser » ni « Retour » en bas de la colonne ; legacy les y met (`CoverScreenThumbActions.swift` @ 87fe0d1c). |
| GAP-220 | Liquid Glass helpers | ported with changes / a | CONFORME | — | Verre natif, mêmes surfaces. |
| GAP-221 | Glass on floating elements | ported with changes / a | CONFORME | — | Verre sur les éléments flottants ; la position du pagineur est GAP-024. |
| GAP-222 | Glass on content cards | UX change / b·operator | ROLLBACK | P23 | Matériau au lieu du verre sur la carte d'ajout de compte, la carte de recherche, le panneau de sondage. |
| GAP-223 | Sheet backgrounds | dropped / — | ROLLBACK | P23 | Fond système au lieu du `.thinMaterial` forcé de legacy sur cinq feuilles. |
| GAP-225 | Reader "…" page menu | UX change / b·operator | ROLLBACK | P10 | « … » remplacé par le menu de débordement système ; legacy : `ellipsis`. |
| GAP-226 | Glass buttons on floating controls | UX change / b·operator | ROLLBACK | P23 | Bouton de la carte d'ajout de compte sans verre. |
| GAP-227 | Unread MP row emphasis | UX change / b·operator | ROLLBACK | P16 | Point d'accent et pilule teintée sur un MP non lu ; legacy : titre semi-gras et capsule grise « non lu ». |
| GAP-978 | Collapsed title | UX change / b·operator | ROLLBACK | P01 | Grand titre puis titre en ligne ; legacy : `.inline` sur téléphone. |
