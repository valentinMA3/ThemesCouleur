# ThemesCouleur

**Plugin grandMA3 de thèmes de couleur pour le busking** · *Color theme plugin for grandMA3 busking*

🇫🇷 [Français](#-français) · 🇬🇧 [English](#-english)

---

## 🇫🇷 Français

ThemesCouleur permet de changer **toutes les couleurs de tes effets en un seul clic** pendant un show en busking sur grandMA3.

### Le principe

Tes effets n'utilisent pas de vraies couleurs, mais **3 emplacements de couleur** :

| Emplacement | Rôle | Preset |
|---|---|---|
| **Couleur A** | couleur dominante | 4.101 |
| **Couleur B** | couleur secondaire | 4.102 |
| **Couleur C** | couleur d'accent | 4.103 |

Un **thème** remplit ces 3 emplacements. Tu programmes tes effets (recipes, presets phaser) une seule fois avec A, B et C, puis tu changes l'ambiance de tout le show en appuyant sur un thème.

### Fonctions

- **Pack de 16 thèmes prêts** : chauds, froids, festifs et contrastes (Feu, Océan, Miami, Acid…)
- **Créer, modifier et renommer** tes propres thèmes, à 3 ou 2 couleurs
- **Layout par groupe** : une ligne ALL et une ligne par groupe de machines, avec afficheurs A/B/C
- **Bouton Inverser** pour échanger les couleurs d'une ligne
- **Boutons avec image** des couleurs du thème, générée automatiquement
- **Changements en Blind** : aucun flash sur scène pendant le changement de thème
- **Bascule Thèmes / Couleur fixe** compatible avec le système couleur du Starter Show grandMA3
- **Réparer les macros** en un clic

### Installation

1. Télécharge `ThemesCouleur.lua` et `ThemesCouleur.xml` (bouton **Code → Download ZIP**).
2. Copie les deux fichiers dans le dossier des plugins de grandMA3 (sur clé USB : `grandMA3/gma3_library/datapools/plugins`).
3. Dans grandMA3, importe le plugin dans le pool **Plugins**.
4. Lance-le et choisis **Installer / réglages**.

Le guide complet est dans **`ThemesCouleur 3.8 manuel.pdf`**.

### Règles importantes

- Ne stocke rien dans les presets 4.101 à 4.103 ni 4.111 à 4.119 : ils sont gérés par le plugin.
- Garde les emplacements en mode **Global**. Si la fenêtre « Preset Mode Conflict » apparaît, choisis **Global**, puis lance **Réparer les macros**.
- Une macro de thème vide le programmeur (ClearAll).
- Ne renomme pas le plugin.

### Compatibilité

Testé sur **grandMA3 onPC 2.5.1.1**.

---

## 🇬🇧 English

ThemesCouleur lets you **change the colors of all your effects with a single button** while busking on grandMA3.

### How it works

Your effects don't use real colors. They use **3 color slots**:

| Slot | Role | Preset |
|---|---|---|
| **Color A** | main color | 4.101 |
| **Color B** | secondary color | 4.102 |
| **Color C** | accent color | 4.103 |

A **theme** fills these 3 slots. You program your effects (recipes, phaser presets) once with A, B and C, then change the look of the whole show by pressing a theme.

### Features

- **Pack of 16 ready-made themes**: warm, cold, party and contrast (Fire, Ocean, Miami, Acid…)
- **Create, edit and rename** your own themes, with 3 or 2 colors
- **Per-group layout**: an ALL row plus one row per fixture group, with A/B/C displays
- **Invert button** to swap the colors of a row
- **Buttons with an image** of the theme colors, generated automatically
- **Blind changes**: no flash on stage while a theme is applied
- **Themes / Fixed color switch**, compatible with the grandMA3 Starter Show color system
- **Repair macros** in one click

### Installation

1. Download `ThemesCouleur.lua` and `ThemesCouleur.xml` (**Code → Download ZIP**).
2. Copy both files into the grandMA3 plugins folder (on a USB stick: `grandMA3/gma3_library/datapools/plugins`).
3. In grandMA3, import the plugin into the **Plugins** pool.
4. Run it and choose **Installer / réglages** (install / settings).

The full guide (in French) is **`ThemesCouleur 3.8 manuel.pdf`**.

### Important rules

- Don't store anything in presets 4.101–4.103 or 4.111–4.119: the plugin manages them.
- Keep the slots in **Global** mode. If the "Preset Mode Conflict" popup appears, choose **Global**, then run **Réparer les macros** (repair macros).
- A theme macro clears the programmer (ClearAll).
- Don't rename the plugin.

### Compatibility

Tested on **grandMA3 onPC 2.5.1.1**.

---

Licence / License: [MIT](LICENSE) · © valentinMA3
