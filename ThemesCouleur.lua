-- =====================================================================
--  ThemesCouleur v3.8 - plugin grandMA3
--  Systeme "emplacements de couleur" (Couleur A / B / C) + themes.
--  Les effets sont programmes avec les presets Couleur A/B/C ;
--  les themes (macros) remplissent ces emplacements avec de vraies couleurs.
-- =====================================================================

local pluginName    = select(1, ...)
local componentName = select(2, ...)
local signalTable   = select(3, ...)
local myHandle      = select(4, ...)

local PREFIX  = "ThemesCouleur_"
local LETTRES = { "A", "B", "C" }
local POOL    = 4 -- pool de presets Color

-- ---------------------------------------------------------------------
-- Reglages (sauvegardes dans les variables globales du show)
-- ---------------------------------------------------------------------
local function getCfg(cle, defaut)
  local ok, v = pcall(GetVar, GlobalVars(), PREFIX .. cle)
  if not ok or v == nil or v == "" then return defaut end
  return v
end

local function setCfg(cle, valeur)
  pcall(SetVar, GlobalVars(), PREFIX .. cle, tostring(valeur))
end

local function groupes()   return getCfg("groupes", "1+2+3") end
local function premierSlot() return tonumber(getCfg("slot", "101")) or 101 end

-- ---------------------------------------------------------------------
-- Outils
-- ---------------------------------------------------------------------
local function log(msg) Printf("[ThemesCouleur] " .. msg) end

local function info(titre, message)
  MessageBox({ title = titre, message = message,
               commands = { { value = 1, name = "OK" } } })
end

local function ouiNon(titre, message)
  local r = MessageBox({ title = titre, message = message,
    commands = { { value = 1, name = "Oui" }, { value = 0, name = "Non" } } })
  return r and r.result == 1
end

local function nettoyerNom(nom)
  nom = tostring(nom or ""):gsub('"', ""):gsub("^%s+", ""):gsub("%s+$", "")
  return nom
end

local function commandeGroupes()
  local g = groupes():gsub("%s", ""):gsub("%+", " + ")
  return "Group " .. g
end

local function poolCouleur()
  return DataPool().PresetPools[POOL]
end

local function preset(no)
  local p = poolCouleur()
  if not p then return nil end
  return p[no]
end

local function estSlot(no)
  local s = premierSlot()
  return no >= s and no <= s + 2
end

-- Liste des presets de couleur (hors emplacements) : { {no=, nom=}, ... }
local function listeCouleurs()
  local res = {}
  local p = poolCouleur()
  if not p then return res end
  for _, enfant in ipairs(p:Children()) do
    local no = tonumber(enfant.no)
    if no and not estSlot(no) then
      table.insert(res, { no = no, nom = enfant.name or ("Preset " .. no) })
    end
  end
  return res
end

-- Popup de choix d'une couleur. Retourne un numero de preset, false (= ne pas changer) ou nil (annule)
local function choisirCouleur(titre, autoriserVide)
  local couleurs = listeCouleurs()
  if #couleurs == 0 then
    info("Thèmes couleur", "Aucun preset de couleur trouvé dans le pool Color.\nCrée d'abord tes couleurs (Red, Blue...).")
    return nil
  end
  local items = {}
  if autoriserVide then table.insert(items, "-- ne pas changer --") end
  for _, c in ipairs(couleurs) do
    table.insert(items, c.no .. "  " .. c.nom)
  end
  local _, valeur = PopupInput({ title = titre, caller = GetFocusDisplay(), items = items })
  if valeur == nil then return nil end
  if valeur == "-- ne pas changer --" then return false end
  return tonumber(tostring(valeur):match("^(%d+)"))
end

local function nomCouleur(no)
  local p = preset(no)
  return (p and p.name) or ("4." .. no)
end

-- Lignes de commande qui remplissent les emplacements
-- couleurs[i] = numero de preset ou false
local function lignesTheme(couleurs)
  local lignes = {}
  local s = premierSlot()
  for i = 1, 3 do
    if couleurs[i] then
      table.insert(lignes, "ClearAll")
      table.insert(lignes, commandeGroupes())
      table.insert(lignes, "At Preset 4." .. couleurs[i])
      table.insert(lignes, "Store Preset 4." .. (s + i - 1) .. " /Overwrite /Global /NoConfirm")
    end
  end
  table.insert(lignes, "ClearAll")
  return lignes
end

-- Blind : le programmeur ne sort pas sur scene pendant les Store (aucun flash)
local function blindOn() pcall(Cmd, "Blind On") end
local function blindOff() pcall(Cmd, "Blind Off") end

local function executer(lignes)
  blindOn()
  for _, l in ipairs(lignes) do Cmd(l) end
  blindOff()
end

local function macroLibre(depart)
  local m = DataPool().Macros
  local n = depart or 1
  while m[n] ~= nil do n = n + 1 end
  return n
end

-- ---------------------------------------------------------------------
-- 1. Installation des emplacements
-- ---------------------------------------------------------------------
local function installer()
  local r = MessageBox({
    title = "Thèmes couleur - installation",
    message = "Groupes : tous les groupes qui utiliseront les thèmes (ex : 1+2+3).\n"
           .. "Premier preset : numéro de Couleur A dans le pool Color.\n"
           .. "B et C prendront les deux numéros suivants.",
    commands = { { value = 1, name = "Créer les emplacements" }, { value = 0, name = "Annuler" } },
    inputs = {
      { name = "Groupes",        value = groupes(),              whiteFilter = "0123456789+" },
      { name = "Premier preset", value = tostring(premierSlot()), whiteFilter = "0123456789" },
    },
  })
  if not r or r.result ~= 1 then return end

  local g = (r.inputs["Groupes"] or ""):gsub("%s", "")
  local s = tonumber(r.inputs["Premier preset"])
  if g == "" or not g:match("^%d+[%d%+]*$") or not s then
    info("Thèmes couleur", "Réglages invalides : vérifie les groupes et le numéro de preset.")
    return
  end

  -- Avertir si des presets existent deja a ces numeros
  local occupes = {}
  for i = 0, 2 do
    local p = preset(s + i)
    if p then table.insert(occupes, "4." .. (s + i) .. " (" .. (p.name or "") .. ")") end
  end
  if #occupes > 0 and not ouiNon("Thèmes couleur",
      "Ces presets existent déjà et seront écrasés :\n" .. table.concat(occupes, "\n") .. "\n\nContinuer ?") then
    return
  end

  setCfg("groupes", g)
  setCfg("slot", s)

  -- Couleurs de depart : les 3 premieres couleurs du pool
  local couleurs = listeCouleurs()
  if #couleurs == 0 then
    info("Thèmes couleur", "Aucun preset de couleur trouvé.\nCrée d'abord tes couleurs, puis relance l'installation.")
    return
  end

  blindOn()
  for i = 1, 3 do
    local c = couleurs[math.min(i, #couleurs)].no
    local no = s + i - 1
    Cmd("ClearAll")
    Cmd(commandeGroupes())
    Cmd("At Preset 4." .. c)
    Cmd("Store Preset 4." .. no .. " /Overwrite /Global /NoConfirm")
    Cmd('Label Preset 4.' .. no .. ' "Couleur ' .. LETTRES[i] .. '"')
  end
  Cmd("ClearAll")
  blindOff()

  local manquant = {}
  for i = 0, 2 do if not preset(s + i) then table.insert(manquant, "4." .. (s + i)) end end
  if #manquant > 0 then
    info("Thèmes couleur", "Problème : ces presets n'ont pas été créés :\n" .. table.concat(manquant, ", ")
      .. "\n\nRegarde le System Monitor pour voir l'erreur.")
    return
  end

  log("Emplacements créés : 4." .. s .. " à 4." .. (s + 2) .. " pour " .. commandeGroupes())
  info("Thèmes couleur",
    "Emplacements créés :\n4." .. s .. " Couleur A\n4." .. (s + 1) .. " Couleur B\n4." .. (s + 2) .. " Couleur C\n\n"
    .. "Programme maintenant tes effets avec ces 3 presets\nà la place des vraies couleurs.")
end

-- ---------------------------------------------------------------------
-- 2. Creation d'un theme (macro)
-- ---------------------------------------------------------------------
local function creerMacro(no, nom, lignes)
  local stocke = false
  for _, l in ipairs(lignes) do if l:find("^Store Preset") then stocke = true end end
  if stocke and lignes[1] ~= "Blind On" then
    local avec = { "Blind On" }
    for _, l in ipairs(lignes) do table.insert(avec, l) end
    table.insert(avec, "Blind Off")
    lignes = avec
  end
  if DataPool().Macros[no] ~= nil then
    Cmd("Delete Macro " .. no .. " /NoConfirm")
  end
  Cmd("Store Macro " .. no)
  Cmd('Label Macro ' .. no .. ' "' .. nom .. '"')

  local m = DataPool().Macros[no]
  if not m then return false, "la macro n'a pas pu être créée" end

  local ok, err = pcall(function()
    for _, l in ipairs(lignes) do
      local ligne = m:Append()
      ligne:Set("Command", l)
    end
  end)
  if not ok then return false, tostring(err) end

  if #m:Children() < #lignes then
    return false, "certaines lignes n'ont pas été ajoutées"
  end
  return true
end

-- 2 couleurs : C reprend A (un effet A/B/C donne A/B/A, donc seulement 2 couleurs a l'ecran)
local function choisirTroisCouleurs()
  local r = MessageBox({
    title = "Thèmes couleur - nombre de couleurs",
    message = "3 couleurs : A, B et C.\n2 couleurs : A et B (Couleur C reprend la couleur A).",
    commands = { { value = 3, name = "3 couleurs" }, { value = 2, name = "2 couleurs" }, { value = 0, name = "Annuler" } },
  })
  if not r or r.result == 0 then return nil end
  local nb = r.result
  local a = choisirCouleur("Couleur A (principale)", false)
  if not a then return nil end
  local b = choisirCouleur("Couleur B (secondaire)", nb == 3)
  if b == nil then return nil end
  if nb == 2 then return { a, b, a } end
  local c = choisirCouleur("Couleur C (accent)", true)
  if c == nil then return nil end
  return { a, b, c }
end

local function texteCouleurs(c)
  local function n(x) return x and nomCouleur(x) or "inchangée" end
  if c[3] and c[1] and c[3] == c[1] then
    return "2 couleurs\nA : " .. n(c[1]) .. "\nB : " .. n(c[2]) .. "\n(C = A)"
  end
  return "A : " .. n(c[1]) .. "\nB : " .. n(c[2]) .. "\nC : " .. n(c[3])
end

local ajouterThemeAuLayout -- defini plus bas (a besoin des fonctions du layout)
local rgbDeNo                -- idem : RGB de la premiere couleur d'un theme

local function creerTheme()
  if not preset(premierSlot()) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end

  local couleurs = choisirTroisCouleurs()
  if not couleurs then return end

  local morceaux = {}
  local deux = couleurs[3] and couleurs[3] == couleurs[1]
  for i = 1, deux and 2 or 3 do if couleurs[i] then table.insert(morceaux, nomCouleur(couleurs[i])) end end
  local nomDefaut = "Thème " .. table.concat(morceaux, "/")

  local r = MessageBox({
    title = "Thèmes couleur - nouveau thème",
    message = texteCouleurs(couleurs),
    commands = { { value = 1, name = "Créer la macro" }, { value = 2, name = "Créer + appliquer" }, { value = 0, name = "Annuler" } },
    inputs = {
      { name = "Nom",            value = nomDefaut },
      { name = "Numéro de macro", value = tostring(macroLibre(tonumber(getCfg("macro", "1")))), whiteFilter = "0123456789" },
    },
  })
  if not r or r.result == 0 then return end

  local nom = nettoyerNom(r.inputs["Nom"])
  if nom == "" then nom = nomDefaut end
  local no = tonumber(r.inputs["Numéro de macro"])
  if not no then info("Thèmes couleur", "Numéro de macro invalide.") return end

  if DataPool().Macros[no] ~= nil and not ouiNon("Thèmes couleur",
      "La macro " .. no .. " existe déjà (" .. (DataPool().Macros[no].name or "") .. ").\nL'écraser ?") then
    return
  end

  local lignes = lignesTheme(couleurs)
  local ok, err = creerMacro(no, nom, lignes)
  if not ok then
    log("Erreur création macro : " .. tostring(err))
    log("Lignes à mettre dans la macro à la main :")
    for i, l in ipairs(lignes) do log("  " .. i .. ". " .. l) end
    info("Thèmes couleur", "La macro n'a pas pu être remplie automatiquement (" .. tostring(err) .. ").\n"
      .. "Les lignes à copier sont affichées dans le System Monitor.")
    return
  end

  setCfg("macro", no + 1)
  log("Macro " .. no .. " « " .. nom .. " » créée.")
  if r.result == 2 then executer(lignes) end

  -- Ajout direct dans le layout par groupe (s'il existe)
  local geo = getCfg("geoG", nil)
  if geo and ajouterThemeAuLayout then
    local noLay = tonumber(geo:match("^(%d+)"))
    if DataPool().Layouts[noLay] ~= nil and ouiNon("Thèmes couleur",
        "Macro « " .. nom .. " » créée.\n\nAjouter ce thème au layout " .. noLay
        .. " ?\n(ligne ALL et une ligne par groupe, à la fin de chaque ligne)") then
      local court = nom:gsub("^Thème ", "")
      pcall(function() DataPool().Macros[no]:Set("Note", "TC|" .. court .. "|0") end)
      local ok, places, pleins = ajouterThemeAuLayout({ nom = court, nos = couleurs, rgb = rgbDeNo(couleurs) })
      local msg
      if not ok then
        msg = "Le thème n'a pas pu être ajouté au layout (" .. tostring(places) .. ").\nRelance « Layout par groupe »."
      else
        msg = "« " .. court .. " » ajouté au layout " .. noLay .. " : " .. places .. " bouton(s)."
        if pleins > 0 then
          msg = msg .. "\n\n" .. pleins .. " ligne(s) pleine(s) : relance « Layout par groupe » pour faire de la place."
        end
        msg = msg .. "\n\nIl est placé à la fin des lignes. Relance « Layout par groupe »\nquand tu veux pour le ranger par teinte."
      end
      log(msg)
      info("Thèmes couleur", msg)
      return
    end
  end
  info("Thèmes couleur", "Macro " .. no .. " « " .. nom .. " » créée.\nRelance « Layout par groupe » pour l'avoir en bouton sur toutes les lignes.")
end

-- ---------------------------------------------------------------------
-- 3. Changer les couleurs tout de suite (sans macro)
-- ---------------------------------------------------------------------
local function appliquerMaintenant()
  if not preset(premierSlot()) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end
  local couleurs = choisirTroisCouleurs()
  if not couleurs then return end
  executer(lignesTheme(couleurs))
  log("Couleurs appliquées.")
end

-- ---------------------------------------------------------------------
-- 4. Reparer : emplacements en mode Global + macros sans option de mode
--    (la console propose "Global" pour ces valeurs : si l'emplacement est
--     deja en Global, il n'y a plus de popup "Preset Mode Conflict")
-- ---------------------------------------------------------------------
local function reparerMacros()
  local s = premierSlot()
  local nbLignes, nbMacros = 0, 0
  local ok, err = pcall(function()
    for _, macro in ipairs(DataPool().Macros:Children()) do
      local touchee = false
      for _, ligne in ipairs(macro:Children()) do
        local c = ligne:Get("Command") or ""
        for i = 0, 2 do
          local debut = "Store Preset 4." .. (s + i) .. " /Overwrite"
          local cible = debut .. " /Global /NoConfirm"
          if c ~= cible and c:sub(1, #debut) == debut then
            ligne:Set("Command", cible)
            nbLignes = nbLignes + 1
            touchee = true
          end
        end
      end
      if touchee then nbMacros = nbMacros + 1 end
    end
  end)
  if not ok then
    info("Thèmes couleur", "Erreur pendant la réparation :\n" .. tostring(err))
    return
  end

  info("Thèmes couleur", nbLignes .. " ligne(s) corrigée(s) dans " .. nbMacros .. " macro(s).\n\n"
    .. "Je vais maintenant repasser les 3 emplacements en mode Global.\n"
    .. "Si une popup apparaît, clique sur GLOBAL.")

  blindOn()
  for i = 0, 2 do
    if preset(s + i) then
      Cmd("ClearAll")
      Cmd(commandeGroupes())
      Cmd("At Preset 4." .. (s + i))
      Cmd("Store Preset 4." .. (s + i) .. " /Overwrite /Global /NoConfirm")
    end
  end
  Cmd("ClearAll")
  blindOff()
  log("Réparation terminée : " .. nbLignes .. " ligne(s), " .. nbMacros .. " macro(s).")
  info("Thèmes couleur", "Réparation terminée.\nTes macros de thème ne devraient plus afficher de popup.")
end

-- ---------------------------------------------------------------------
-- 5. Pack de themes pret a l'emploi
-- ---------------------------------------------------------------------
-- Couleurs connues (nom du preset en minuscules) -> RGB pour les boutons
local RGB = {
  ["white"] = { 245, 245, 245 }, ["cto"] = { 250, 200, 150 }, ["ctb"] = { 170, 225, 245 },
  ["red"] = { 230, 35, 35 }, ["orange"] = { 240, 120, 25 }, ["yellow"] = { 240, 225, 35 },
  ["fern green"] = { 145, 215, 45 }, ["full green"] = { 35, 205, 55 }, ["sea green"] = { 35, 225, 140 },
  ["cyan"] = { 35, 225, 230 }, ["lavender"] = { 60, 145, 240 }, ["blue"] = { 35, 45, 230 },
  ["violet"] = { 140, 45, 230 }, ["magenta"] = { 235, 35, 240 }, ["pink"] = { 240, 50, 140 },
}

-- Familles du pack : { nom, A, B, C } (noms des presets Color)
local PACK = {
  { famille = "Chauds", themes = {
    { "Feu", "red", "orange", "yellow" },
    { "Rouge / Blanc", "red", "white", "cto" },
    { "Coucher de soleil", "orange", "magenta", "yellow" },
    { "Doré", "cto", "yellow", "white" } } },
  { famille = "Froids", themes = {
    { "Glace", "blue", "cyan", "white" },
    { "Océan", "blue", "sea green", "cyan" },
    { "Lavande", "lavender", "ctb", "white" },
    { "Nuit", "blue", "violet", "ctb" } } },
  { famille = "Festifs", themes = {
    { "Violet / Rose", "violet", "pink", "cyan" },
    { "Magenta / Cyan", "magenta", "cyan", "white" },
    { "Acid", "full green", "yellow", "magenta" },
    { "Miami", "pink", "cyan", "lavender" } } },
  { famille = "Contrastes", themes = {
    { "Blanc pur", "white", "white", "white" },
    { "Chaud / Froid", "cto", "ctb", "white" },
    { "Rouge / Bleu", "red", "blue", "white" },
    { "Vert / Jaune", "fern green", "yellow", "white" } } },
}

local function normaliser(nom)
  return tostring(nom or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
end

-- Cherche un preset Color par son nom -> numero ou nil
local function presetParNom(nom)
  local cible = normaliser(nom)
  for _, c in ipairs(listeCouleurs()) do
    if normaliser(c.nom) == cible then return c.no end
  end
  return nil
end

local function macroParNom(nom)
  for _, m in ipairs(DataPool().Macros:Children()) do
    if m.name == nom then return tonumber(m.no) end
  end
  return nil
end

-- Identite d'une macro de theme, rangee dans sa Note : "TC|<nom>|<k>" (k = 0 pour ALL)
local function noteDe(m)
  local ok, v = pcall(function() return m:Get("Note") end)
  if ok and v then return tostring(v) end
  return ""
end

local function cleTheme(nom, k) return "TC|" .. nom .. "|" .. k end

local function macroParCle(cle)
  for _, m in ipairs(DataPool().Macros:Children()) do
    if noteDe(m) == cle then return tonumber(m.no) end
  end
  return nil
end

local ACCENTS = { ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["à"] = "a", ["â"] = "a",
  ["î"] = "i", ["ï"] = "i", ["ô"] = "o", ["ù"] = "u", ["û"] = "u", ["ç"] = "c",
  ["É"] = "E", ["È"] = "E", ["À"] = "A", ["Ç"] = "C" }

local function baseImage(nom)
  local t = tostring(nom)
  for k, v in pairs(ACCENTS) do t = t:gsub(k, v) end
  t = t:gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
  return "TC3_" .. t .. "__"
end

-- Le nom de l'image contient les couleurs : une modification cree une nouvelle image
local function slugImage(nom, nos)
  nos = nos or {}
  local code = {}
  for i = 1, 3 do code[i] = nos[i] and tostring(nos[i]) or "x" end
  return baseImage(nom) .. table.concat(code, "-")
end

-- Cherche une image importee (pool Images) par son nom, sans extension
local function chercherImage(slug)
  local ok, res, h = pcall(function()
    local pool = ShowData().MediaPools.Images
    local cible = slug:lower()
    for _, img in ipairs(pool:Children()) do
      local n = tostring(img.name or ""):lower():gsub("%.%w+$", "")
      if n == cible then return tonumber(img.no), img end
    end
    return nil
  end)
  if ok then return res, h end
  return nil
end

local imagesAppliquees = 0

-- Appearance coloree (reutilisee si elle existe deja)
local function poolAppearances()
  local ok, p = pcall(function() return ShowData().Appearances end)
  if ok and p then return p end
  ok, p = pcall(function() return DataPool().Appearances end)
  if ok and p then return p end
  return nil
end

local function appearance(nom, rgb)
  local ok, res = pcall(function()
    local pool = poolAppearances()
    if not pool then log("Pool Appearances introuvable."); return nil end
    local n, a = nil, nil
    for _, x in ipairs(pool:Children()) do
      if x.name == nom then n = tonumber(x.no); a = x end
    end
    if not a then
      n = tonumber(getCfg("app", "101")) or 101
      while pool[n] ~= nil do n = n + 1 end
      Cmd("Store Appearance " .. n)
      Cmd('Label Appearance ' .. n .. ' "' .. nom .. '"')
      a = pool[n]
      if not a then log("Store Appearance " .. n .. " n'a rien créé."); return nil end
      setCfg("app", n + 1)
    end
    local vals = { BackR = rgb[1], BackG = rgb[2], BackB = rgb[3], BackAlpha = 255 }
    for k, v in pairs(vals) do
      if not pcall(function() a:Set(k, v) end) then pcall(function() a[k:lower()] = v end) end
    end
    return n
  end)
  if ok then return res end
  return nil
end

local function lireRef(obj, prop)
  local ok, v = pcall(function() return obj[prop:lower()] end)
  if ok and v ~= nil and v ~= "" then return v end
  ok, v = pcall(function() return obj:Get(prop) end)
  if ok and v ~= nil and v ~= "" then return v end
  return nil
end

local function colorerMacro(macroNo, nomAppearance, rgb, slug)
  local imgNo, imgH = nil, nil
  if slug then imgNo, imgH = chercherImage(slug) end
  if not rgb and not imgNo then return false end
  -- Avec image : fond gris tres fonce, jamais confondu avec une des 3 couleurs
  local fond = imgNo and { 28, 28, 28 } or (rgb or { 60, 60, 60 })
  local aNo = appearance(nomAppearance, fond)
  if not aNo then return false end
  local aH = poolAppearances()[aNo]

  -- Image sur l'appearance
  if imgH and aH then
    pcall(function() aH.image = imgH end)
    if not lireRef(aH, "Image") then pcall(function() aH:Set("Image", imgH) end) end
    if not lireRef(aH, "Image") then pcall(Cmd, "Assign Image 3." .. imgNo .. " At Appearance " .. aNo) end
    if lireRef(aH, "Image") then imagesAppliquees = imagesAppliquees + 1 end
  end

  -- Appearance sur la macro
  local m = DataPool().Macros[macroNo]
  if m and aH then
    pcall(function() m.appearance = aH end)
    if not lireRef(m, "Appearance") then pcall(function() m:Set("Appearance", aH) end) end
    if not lireRef(m, "Appearance") then pcall(Cmd, "Assign Appearance " .. aNo .. " At Macro " .. macroNo) end
    if not lireRef(m, "Appearance") then log("Appearance non associée à la macro " .. macroNo) end
  end
  return true
end

-- RGB de la couleur A d'une macro de theme (lu dans ses lignes)
local function rgbMacro(macro)
  local ok, res = pcall(function()
    for _, ligne in ipairs(macro:Children()) do
      local c = ligne:Get("Command") or ""
      local no = tonumber(c:match("^At Preset 4%.(%d+)"))
      if no then return RGB[normaliser(nomCouleur(no))] end
    end
  end)
  if ok then return res end
  return nil
end

local creerLayout -- defini plus bas

local function installerPack()
  if not preset(premierSlot()) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end
  local resume = {}
  for _, f in ipairs(PACK) do
    local noms = {}
    for _, t in ipairs(f.themes) do table.insert(noms, t[1]) end
    table.insert(resume, f.famille .. " : " .. table.concat(noms, ", "))
  end
  local r = MessageBox({
    title = "Thèmes couleur - pack prêt à l'emploi",
    message = "16 thèmes rangés en 4 familles :\n\n" .. table.concat(resume, "\n")
           .. "\n\nLes thèmes déjà présents (même nom) ne sont pas recréés.",
    commands = { { value = 1, name = "Installer le pack" }, { value = 0, name = "Annuler" } },
    inputs = { { name = "Premier numéro de macro", value = tostring(macroLibre(tonumber(getCfg("macro", "1")))), whiteFilter = "0123456789" } },
  })
  if not r or r.result ~= 1 then return end
  local depart = tonumber(r.inputs["Premier numéro de macro"]) or macroLibre(1)

  local crees, deja, manquants, erreurs = 0, 0, {}, 0
  local prochain = depart
  for _, f in ipairs(PACK) do
    for _, t in ipairs(f.themes) do
      local nomMacro = "Thème " .. t[1]
      if macroParNom(nomMacro) or macroParCle(cleTheme(t[1], 0)) or getCfg("packMasque_" .. t[1], "0") == "1" then
        deja = deja + 1
      else
        local nos, absent = {}, nil
        for i = 2, 4 do
          nos[i - 1] = presetParNom(t[i])
          if not nos[i - 1] then absent = t[i] end
        end
        if absent then
          table.insert(manquants, t[1] .. " (pas de preset « " .. absent .. " »)")
        else
          prochain = macroLibre(prochain)
          local ok, err = creerMacro(prochain, nomMacro, lignesTheme(nos))
          if ok then
            crees = crees + 1
            colorerMacro(prochain, "TC " .. t[1], RGB[normaliser(t[2])])
            prochain = prochain + 1
          else
            erreurs = erreurs + 1
            log("Erreur sur " .. nomMacro .. " : " .. tostring(err))
          end
        end
      end
    end
  end
  setCfg("macro", prochain)

  local msg = crees .. " thème(s) créé(s), " .. deja .. " déjà présent(s)."
  if #manquants > 0 then
    msg = msg .. "\n\nNon créés (couleur introuvable dans ton pool Color) :\n" .. table.concat(manquants, "\n")
  end
  if erreurs > 0 then msg = msg .. "\n\n" .. erreurs .. " erreur(s) : voir System Monitor." end
  log(msg)
  local r2 = MessageBox({ title = "Thèmes couleur - pack", message = msg .. "\n\nCréer le layout rangé maintenant ?",
    commands = { { value = 1, name = "Créer le layout" }, { value = 0, name = "Plus tard" } } })
  if r2 and r2.result == 1 then creerLayout() end
end

-- ---------------------------------------------------------------------
-- 6. Layout range et personnalisable
-- ---------------------------------------------------------------------
local function estMacroTheme(macro)
  local s = premierSlot()
  local ok, res = pcall(function()
    for _, ligne in ipairs(macro:Children()) do
      local c = ligne:Get("Command") or ""
      for i = 0, 2 do
        if c:find("Store Preset 4." .. (s + i) .. " /Overwrite", 1, true) then return true end
      end
    end
    return false
  end)
  return ok and res
end

local function layoutLibre()
  local l = DataPool().Layouts
  local n = 1
  while l[n] ~= nil do n = n + 1 end
  return n
end

local function placer(el, x, y, w, h)
  local function essai(props)
    return pcall(function() for k, v in pairs(props) do el:Set(k, v) end end)
  end
  local okPos = essai({ PosX = x, PosY = y })
  if not essai({ PositionW = w, PositionH = h }) then essai({ Width = w, Height = h }) end
  return okPos
end

local function etatCoche(r, nom)
  if r and r.states and r.states[nom] ~= nil then return r.states[nom] and true or false end
  return true
end

creerLayout = function()
  local s = premierSlot()
  if not preset(s) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end

  -- Ranger les macros de theme : familles du pack, puis "Mes thèmes"
  local parNom = {}
  local tous = {}
  for _, m in ipairs(DataPool().Macros:Children()) do
    local cn, ck = noteDe(m):match("^TC|(.-)|(%d+)$")
    if estMacroTheme(m) and not tostring(m.name or ""):find(" · ", 1, true) and (not ck or ck == "0") then
      parNom[cn and ("Thème " .. cn) or m.name] = m
      table.insert(tous, m)
    end
  end
  if #tous == 0 then
    info("Thèmes couleur", "Aucune macro de thème trouvée.\nInstalle le pack ou crée des thèmes d'abord.")
    return
  end

  local sections, utilises = {}, {}
  for _, f in ipairs(PACK) do
    local liste = {}
    for _, t in ipairs(f.themes) do
      local m = parNom["Thème " .. t[1]]
      if m then table.insert(liste, m); utilises[m] = true end
    end
    if #liste > 0 then table.insert(sections, { nom = f.famille, macros = liste }) end
  end
  local perso = {}
  for _, m in ipairs(tous) do if not utilises[m] then table.insert(perso, m) end end
  if #perso > 0 then table.insert(sections, { nom = "Mes thèmes", macros = perso }) end

  local OPT_SLOTS, OPT_COUL = "Afficher Couleur A / B / C en haut", "Boutons de thème colorés"
  local r = MessageBox({
    title = "Thèmes couleur - layout",
    message = #tous .. " thème(s) trouvé(s), rangés par famille (une ligne par famille).\n"
           .. "Ton layout Color existant n'est pas modifié.",
    commands = { { value = 1, name = "Créer le layout" }, { value = 0, name = "Annuler" } },
    inputs = {
      { name = "Numéro de layout",  value = getCfg("layout", tostring(layoutLibre())), whiteFilter = "0123456789" },
      { name = "Boutons par ligne", value = getCfg("cols", "4"),   whiteFilter = "0123456789" },
      { name = "Largeur bouton",    value = getCfg("w", "120"),    whiteFilter = "0123456789" },
      { name = "Hauteur bouton",    value = getCfg("h", "80"),     whiteFilter = "0123456789" },
    },
    states = { { name = OPT_SLOTS, state = true }, { name = OPT_COUL, state = true } },
  })
  if not r or r.result ~= 1 then return end

  local no   = tonumber(r.inputs["Numéro de layout"])
  local cols = math.max(1, tonumber(r.inputs["Boutons par ligne"]) or 4)
  local W    = math.max(40, tonumber(r.inputs["Largeur bouton"]) or 120)
  local H    = math.max(30, tonumber(r.inputs["Hauteur bouton"]) or 80)
  local avecSlots, avecCouleurs = etatCoche(r, OPT_SLOTS), etatCoche(r, OPT_COUL)
  if not no then info("Thèmes couleur", "Numéro de layout invalide.") return end
  setCfg("layout", no); setCfg("cols", cols); setCfg("w", W); setCfg("h", H)

  if DataPool().Layouts[no] ~= nil then
    if not ouiNon("Thèmes couleur", "Le layout " .. no .. " (" .. (DataPool().Layouts[no].name or "") .. ") existe déjà.\n"
        .. "Le remplacer ? (seul ce layout est supprimé, pas les macros)") then return end
    Cmd("Delete Layout " .. no .. " /NoConfirm")
  end

  -- Couleurs des boutons
  if avecCouleurs then
    for _, m in ipairs(tous) do
      local rgb = rgbMacro(m)
      if rgb then
        local court = tostring(m.name or m.no):gsub("^Thème ", "")
        colorerMacro(m.no, "TC " .. court, rgb)
      end
    end
  end

  Cmd("Store Layout " .. no)
  Cmd('Label Layout ' .. no .. ' "Thèmes couleur"')
  local lay = DataPool().Layouts[no]
  if not lay then info("Thèmes couleur", "Le layout n'a pas pu être créé.") return end

  -- Calcul des lignes (de haut en bas), Y grandit vers le haut dans grandMA3
  local lignes = {}
  if avecSlots then table.insert(lignes, { type = "slots" }) ; table.insert(lignes, { type = "espace" }) end
  for _, sec in ipairs(sections) do
    for i = 1, #sec.macros, cols do
      local morceau = {}
      for j = i, math.min(i + cols - 1, #sec.macros) do table.insert(morceau, sec.macros[j]) end
      table.insert(lignes, { type = "macros", macros = morceau })
    end
    table.insert(lignes, { type = "espace" })
  end

  local GAP, ESPACE = 8, math.floor(H * 0.35)
  local hauteurs = {}
  local total = 0
  for i, l in ipairs(lignes) do
    hauteurs[i] = (l.type == "espace") and ESPACE or (H + GAP)
    total = total + hauteurs[i]
  end

  local positionsOk, manques = true, 0
  local function ajouter(objet, x, y)
    local avant = #lay:Children()
    Cmd("Assign " .. objet .. " At Layout " .. no)
    local enfants = lay:Children()
    if #enfants > avant then
      if not placer(enfants[#enfants], x, y, W, H) then positionsOk = false end
    else
      manques = manques + 1
    end
  end

  local y = total
  for i, l in ipairs(lignes) do
    y = y - hauteurs[i]
    if l.type == "slots" then
      for k = 0, 2 do ajouter("Preset 4." .. (s + k), k * (W + GAP), y) end
    elseif l.type == "macros" then
      for k, m in ipairs(l.macros) do ajouter("Macro " .. m.no, (k - 1) * (W + GAP), y) end
    end
  end

  local noms = {}
  for _, sec in ipairs(sections) do table.insert(noms, sec.nom .. " (" .. #sec.macros .. ")") end
  local msg = "Layout " .. no .. " « Thèmes couleur » créé.\n\nOrdre des lignes :\n"
    .. (avecSlots and "Couleur A / B / C\n" or "") .. table.concat(noms, "\n")
  if manques > 0 then msg = msg .. "\n\n" .. manques .. " élément(s) non ajouté(s) : voir System Monitor." end
  if not positionsOk then msg = msg .. "\n\nPlacement automatique impossible sur ta version : range les boutons en mode Setup." end
  log(msg)
  info("Thèmes couleur", msg)
end

-- ---------------------------------------------------------------------
-- 7. Layout par groupe : ligne ALL + une ligne par groupe
--    Chaque groupe a ses propres themes (Store /Merge : seul ce groupe change)
--    et son afficheur A / B / C (presets d'affichage, jamais utilises par les effets)
-- ---------------------------------------------------------------------
local function listeGroupes()
  local res = {}
  for n in groupes():gmatch("%d+") do table.insert(res, tonumber(n)) end
  return res
end

local function nomGroupe(n)
  local g = DataPool().Groups[n]
  return (g and g.name) or ("Groupe " .. n)
end

local function nomCourt(n)
  local nom = nomGroupe(n):gsub("^[Aa][Ll][Ll]%s+", ""):gsub("%s*%[.-%]", "")
  if #nom > 14 then nom = nom:sub(1, 14) end
  return nom
end

-- Etiquette courte et unique par groupe (P, C, Y... ou 2-3 lettres si doublon)
local function etiquettes(gl)
  local res = {}
  for longueur = 1, 4 do
    local vus, ok = {}, true
    for k, g in ipairs(gl) do
      local e = nomCourt(g):gsub("%s", ""):sub(1, longueur):upper()
      if vus[e] then ok = false end
      vus[e] = true
      res[k] = e
    end
    if ok then return res end
  end
  for k in ipairs(gl) do res[k] = tostring(k) end
  return res
end

local function premierAffichage() return tonumber(getCfg("affichage", "111")) or 111 end
local function affichage(k, i) return premierAffichage() + (k - 1) * 3 + (i - 1) end -- groupe k, lettre i

-- Cree les presets d'affichage manquants (Aff <groupe> A/B/C)
local function preparerAffichages(groupesListe)
  local couleurs = listeCouleurs()
  if #couleurs == 0 then return false end
  blindOn()
  for k, g in ipairs(groupesListe) do
    for i = 1, 3 do
      local no = affichage(k, i)
      local p = preset(no)
      local nomAff = "Aff " .. nomCourt(g) .. " " .. LETTRES[i]
      if not p then
        Cmd("ClearAll")
        Cmd("Group " .. g)
        Cmd("At Preset 4." .. couleurs[math.min(i, #couleurs)].no)
        Cmd("Store Preset 4." .. no .. " /Overwrite /Global /NoConfirm")
      end
      Cmd('Label Preset 4.' .. no .. ' "' .. nomAff .. '"')
    end
  end
  Cmd("ClearAll")
  blindOff()
  return true
end

local function groupeAll()
  for _, g in ipairs(DataPool().Groups:Children()) do
    if g.name == "ALL thèmes" then return tonumber(g.no) end
  end
  local pool = DataPool().Groups
  local n = 1
  while pool[n] ~= nil do n = n + 1 end
  Cmd("ClearAll")
  Cmd(commandeGroupes())
  Cmd("Store Group " .. n)
  Cmd('Label Group ' .. n .. ' "ALL thèmes"')
  Cmd("ClearAll")
  if pool[n] then return n end
  return nil
end

-- Etat courant : numero du preset couleur dans l'emplacement i du groupe k
local function varEtat(k, i) return "TC_g" .. k .. "_" .. i end
local function lireEtat(k, i)
  local ok, v = pcall(GetVar, GlobalVars(), varEtat(k, i))
  if ok then return tonumber(v) end
  return nil
end
local function ecrireEtat(k, i, no) pcall(SetVar, GlobalVars(), varEtat(k, i), tostring(no)) end

-- Inverse Couleur A et Couleur C pour le groupe de rang k (B ne bouge pas)
local function inverserGroupe(k, g)
  local a, c = lireEtat(k, 1), lireEtat(k, 3)
  if not a or not c then
    log("Inversion impossible pour " .. nomGroupe(g) .. " : lance d'abord un thème (v3.8) sur ce groupe.")
    return false
  end
  local s = premierSlot()
  local paires = { { 1, c }, { 3, a } }
  local b = lireEtat(k, 2)
  if a == c and b then
    -- theme 2 couleurs (C = A) : on echange A et B
    paires = { { 1, b }, { 2, a }, { 3, b } }
  end
  for _, pr in ipairs(paires) do
    local i, couleur = pr[1], pr[2]
    Cmd("ClearAll")
    Cmd("Group " .. g)
    Cmd("At Preset 4." .. couleur)
    Cmd("Store Preset 4." .. (s + i - 1) .. " /Merge /Global /NoConfirm")
    Cmd("At Preset 4." .. couleur)
    Cmd("Store Preset 4." .. affichage(k, i) .. " /Overwrite /Global /NoConfirm")
  end
  Cmd("ClearAll")
  for _, pr in ipairs(paires) do ecrireEtat(k, pr[1], pr[2]) end
  return true
end

-- k = 0 : tous les groupes
local function inverser(k)
  blindOn()
  local gl = {}
  for n in groupes():gmatch("%d+") do table.insert(gl, tonumber(n)) end
  local faits = 0
  for rang, g in ipairs(gl) do
    if k == 0 or k == rang then
      if inverserGroupe(rang, g) then faits = faits + 1 end
    end
  end
  blindOff()
  log("Inversion A <-> C : " .. faits .. " groupe(s).")
end

-- Lignes d'un theme pour TOUS les groupes (met aussi a jour tous les afficheurs)
local function lignesThemeAll(nos, groupesListe)
  local lignes, s = {}, premierSlot()
  for i = 1, 3 do
    if nos[i] then
      table.insert(lignes, "ClearAll")
      table.insert(lignes, commandeGroupes())
      table.insert(lignes, "At Preset 4." .. nos[i])
      table.insert(lignes, "Store Preset 4." .. (s + i - 1) .. " /Overwrite /Global /NoConfirm")
      -- Apres un Store, les valeurs du programmeur deviennent inactives :
      -- on rappelle la couleur avant chaque Store d'afficheur.
      for k = 1, #groupesListe do
        table.insert(lignes, "At Preset 4." .. nos[i])
        table.insert(lignes, "Store Preset 4." .. affichage(k, i) .. " /Overwrite /Global /NoConfirm")
        table.insert(lignes, 'SetGlobalVariable "' .. varEtat(k, i) .. '" "' .. nos[i] .. '"')
      end
    end
  end
  table.insert(lignes, "ClearAll")
  return lignes
end

-- Lignes d'un theme pour UN groupe (k = rang du groupe)
local function lignesThemeGroupe(nos, g, k)
  local lignes, s = {}, premierSlot()
  for i = 1, 3 do
    if nos[i] then
      table.insert(lignes, "ClearAll")
      table.insert(lignes, "Group " .. g)
      table.insert(lignes, "At Preset 4." .. nos[i])
      table.insert(lignes, "Store Preset 4." .. (s + i - 1) .. " /Merge /Global /NoConfirm")
      table.insert(lignes, "At Preset 4." .. nos[i])
      table.insert(lignes, "Store Preset 4." .. affichage(k, i) .. " /Overwrite /Global /NoConfirm")
      table.insert(lignes, 'SetGlobalVariable "' .. varEtat(k, i) .. '" "' .. nos[i] .. '"')
    end
  end
  table.insert(lignes, "ClearAll")
  return lignes
end

-- Lit les couleurs A/B/C d'une macro de theme existante
local function couleursMacro(macro)
  local nos, s = {}, premierSlot()
  pcall(function()
    local courant = nil
    for _, ligne in ipairs(macro:Children()) do
      local c = ligne:Get("Command") or ""
      local at = tonumber(c:match("^At Preset 4%.(%d+)"))
      if at then courant = at end
      local st = tonumber(c:match("^Store Preset 4%.(%d+)"))
      if st and courant and st >= s and st <= s + 2 then nos[st - s + 1] = courant end
    end
  end)
  return nos
end

-- Teinte (0-360) et saturation d'une couleur RGB
local function teinte(rgb)
  if not rgb then return 999, 0 end
  local r, g, b = rgb[1] / 255, rgb[2] / 255, rgb[3] / 255
  local mx, mn = math.max(r, g, b), math.min(r, g, b)
  local d = mx - mn
  local sat = (mx == 0) and 0 or d / mx
  if d == 0 then return 0, sat end
  local h
  if mx == r then h = ((g - b) / d) % 6 elseif mx == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
  return h * 60, sat
end

-- Cle de tri : teinte de A (les blancs / pastels a la fin), puis teinte de B
local function cleTri(rgb)
  local h, sat = teinte(rgb)
  if not rgb then return 2000 end
  if sat < 0.45 then return 1000 + h end
  return h
end

local function rgbDe(no)
  if not no then return nil end
  return RGB[normaliser(nomCouleur(no))]
end

-- Liste complete des themes (pack + perso), triee par teinte
-- avecPack : inclure les 16 themes du pack (par defaut : dernier choix fait dans Layout par groupe)
local function definitionsThemes(avecPack)
  if avecPack == nil then avecPack = (getCfg("packG", "0") == "1") end
  local defs, vus = {}, {}
  for _, f in ipairs(PACK) do
    for _, t in ipairs(f.themes) do
      vus[t[1]] = true -- un theme du pack n'est jamais pris pour un theme perso
    end
  end
  for _, f in ipairs(avecPack and PACK or {}) do
    for _, t in ipairs(f.themes) do
      local nos, ok = {}, (getCfg("packMasque_" .. t[1], "0") ~= "1")
      for i = 2, 4 do nos[i - 1] = presetParNom(t[i]); if not nos[i - 1] then ok = false end end
      if ok then
        table.insert(defs, { nom = t[1], nos = nos, rgb = RGB[normaliser(t[2])], pack = true })
        vus[t[1]] = true
      end
    end
  end
  for _, m in ipairs(DataPool().Macros:Children()) do
    local nom = nil
    local cn, ck = noteDe(m):match("^TC|(.-)|(%d+)$")
    if cn then
      if ck == "0" then nom = cn end
    else
      local n = m.name or ""
      if n:sub(1, #"Thème ") == "Thème " then nom = n:sub(#"Thème " + 1) end
    end
    if nom and not vus[nom] and estMacroTheme(m) then
      local nos = couleursMacro(m)
      if nos[1] or nos[2] or nos[3] then
        table.insert(defs, { nom = nom, nos = nos, rgb = rgbDe(nos[1] or nos[2] or nos[3]) })
        vus[nom] = true
      end
    end
  end
  -- Themes modifies avec « Modifier un thème »
  for _, d in ipairs(defs) do
    local o = getCfg("def_" .. d.nom, nil)
    if o then
      local nos, i = {}, 0
      for v in tostring(o):gmatch("[^,]+") do i = i + 1; nos[i] = (v ~= "0") and tonumber(v) or false end
      if i == 3 then d.nos = nos; d.rgb = rgbDe(nos[1] or nos[2] or nos[3]) end
    end
  end
  for i, d in ipairs(defs) do
    d.ordre = i
    d.k1 = cleTri(d.rgb)
    d.k2 = cleTri(rgbDe(d.nos[2]))
  end
  table.sort(defs, function(x, y)
    if x.k1 ~= y.k1 then return x.k1 < y.k1 end
    if x.k2 ~= y.k2 then return x.k2 < y.k2 end
    return x.ordre < y.ordre
  end)
  return defs
end

-- ---------------------------------------------------------------------
-- Images 3 bandes generees par le plugin (PNG sans compression)
-- ---------------------------------------------------------------------
local CRC = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if c & 1 == 1 then c = 0xEDB88320 ~ (c >> 1) else c = c >> 1 end
  end
  CRC[i] = c
end

local function crc32(str)
  local c = 0xFFFFFFFF
  for i = 1, #str do
    c = CRC[(c ~ str:byte(i)) & 0xFF] ~ (c >> 8)
  end
  return c ~ 0xFFFFFFFF
end

local function adler32(str)
  local a, b = 1, 0
  for i = 1, #str do
    a = (a + str:byte(i)) % 65521
    b = (b + a) % 65521
  end
  return (b << 16) | a
end

local function chunk(typ, data)
  return string.pack(">I4", #data) .. typ .. data .. string.pack(">I4", crc32(typ .. data))
end

-- couleurs = { {r,g,b}, {r,g,b}, {r,g,b} } -> contenu PNG
local function pngBandes(couleurs, w, h)
  w, h = w or 120, h or 75
  local nb = #couleurs
  local tiers = math.floor(w / nb)
  -- Assombrir pour que le nom blanc ressorte (davantage sur les couleurs claires)
  local sombres = {}
  for i = 1, nb do
    local c = couleurs[i]
    local f = ((c[1] + c[2] + c[3]) > 600) and 0.76 or 0.82
    sombres[i] = { math.floor(c[1] * f), math.floor(c[2] * f), math.floor(c[3] * f) }
  end
  couleurs = sombres
  local ligne = { "\0" }
  for x = 0, w - 1 do
    local idx = math.min(nb, math.floor(x / tiers) + 1)
    local c = couleurs[idx]
    for j = 1, nb - 1 do
      if x == j * tiers or x == j * tiers - 1 then c = { 15, 15, 15 } end
    end
    ligne[#ligne + 1] = string.char(c[1], c[2], c[3])
  end
  local brut = string.rep(table.concat(ligne), h)
  local blocs = {}
  local pos = 1
  while pos <= #brut do
    local morceau = brut:sub(pos, pos + 65534)
    pos = pos + #morceau
    local final = (pos > #brut) and 1 or 0
    blocs[#blocs + 1] = string.char(final) .. string.pack("<I2", #morceau) .. string.pack("<I2", (~#morceau) & 0xFFFF) .. morceau
  end
  local zlib = "\120\1" .. table.concat(blocs) .. string.pack(">I4", adler32(brut))
  return "\137PNG\r\n\26\n"
    .. chunk("IHDR", string.pack(">I4I4", w, h) .. "\8\2\0\0\0")
    .. chunk("IDAT", zlib)
    .. chunk("IEND", "")
end

local function dossierImages()
  local essais = {
    function() return GetPath(Enums.PathType.UserImages) end,
    function() return GetPath("images") end,
    function() return GetPath(Enums.PathType.Library) .. "/media/images" end,
    function() return "C:/ProgramData/MALightingTechnology/gma3_library/media/images" end,
  }
  for _, f in ipairs(essais) do
    local ok, d = pcall(f)
    if ok and d and d ~= "" then
      local test = io.open(d .. "/tc_test.tmp", "wb")
      if test then test:close(); os.remove(d .. "/tc_test.tmp"); return d end
    end
  end
  return nil
end

local function importerImage(dossier, fichier, slug)
  local pool = ShowData().MediaPools.Images
  local n = tonumber(getCfg("img", "101")) or 101
  while pool[n] ~= nil do n = n + 1 end
  local essais = {
    'Import Image 3.' .. n .. ' /Path "' .. dossier .. '" /File "' .. fichier .. '" /NoConfirm',
    'Import Image 3.' .. n .. ' "' .. fichier .. '" /Path "' .. dossier .. '"',
  }
  for _, c in ipairs(essais) do
    pcall(Cmd, c)
    if pool[n] ~= nil then
      pcall(function() Cmd('Label Image 3.' .. n .. ' "' .. slug .. '"') end)
      setCfg("img", n + 1)
      return true
    end
  end
  return false
end

-- Cree (et importe) les images manquantes. Retourne crees, importees, dossier
local function supprimerImages(filtre)
  pcall(function()
    local pool = ShowData().MediaPools.Images
    local aSuppr = {}
    for _, img in ipairs(pool:Children()) do
      local n = tostring(img.name or ""):lower():gsub("%.%w+$", "")
      if filtre(n) then table.insert(aSuppr, tonumber(img.no)) end
    end
    for _, n in ipairs(aSuppr) do pcall(Cmd, "Delete Image 3." .. n .. " /NoConfirm") end
  end)
end

local function nettoyerAnciennesImages()
  if getCfg("imgv", "1") == "3" then return end
  supprimerImages(function(n) return n:match("^tc_") or n:match("^tc2_") end)
  setCfg("imgv", "3")
end

local function genererImages(defs, complet)
  if complet then nettoyerAnciennesImages() end
  local dossier = dossierImages()
  if not dossier then return 0, 0, nil end
  local crees, importees = 0, 0
  for _, d in ipairs(defs) do
    local slug = slugImage(d.nom, d.nos)
    -- anciennes images de ce theme (autres couleurs) : supprimees
    local base, actuel = baseImage(d.nom):lower(), slug:lower()
    supprimerImages(function(n) return n:sub(1, #base) == base and n ~= actuel end)
    if not chercherImage(slug) then
      local cols = {}
      for i = 1, 3 do cols[i] = rgbDe(d.nos[i]) or { 70, 70, 70 } end
      if d.nos[3] and d.nos[3] == d.nos[1] then cols = { cols[1], cols[2] } end
      local fichier = slug .. ".png"
      local f = io.open(dossier .. "/" .. fichier, "wb")
      if f then
        f:write(pngBandes(cols))
        f:close()
        crees = crees + 1
        if importerImage(dossier, fichier, slug) then importees = importees + 1 end
      end
    end
  end
  return crees, importees, dossier
end

-- Ecrit une macro de theme : nom court sur le bouton, identite dans la Note
local function ecrireMacroTheme(nom, k, nomLong, lignes, rgb, slug, nomBouton)
  local cle = cleTheme(nom, k)
  local no = macroParCle(cle) or macroParNom(nomLong)
  if not no then no = macroLibre(tonumber(getCfg("macro", "1"))) end
  local ok, err = creerMacro(no, nomBouton or nom, lignes)
  if not ok then log("Erreur macro " .. nomLong .. " : " .. tostring(err)); return nil end
  if no >= (tonumber(getCfg("macro", "1")) or 1) then setCfg("macro", no + 1) end
  local m = DataPool().Macros[no]
  pcall(function() m:Set("Note", cle) end)
  if noteDe(m) ~= cle then
    -- Note impossible : on garde un nom long et unique pour pouvoir la retrouver
    Cmd('Label Macro ' .. no .. ' "' .. nomLong .. '"')
  end
  colorerMacro(no, "TC " .. nom, rgb, slug)
  return no
end

local function ecrireMacro(nom, lignes, rgb)
  local no = macroParNom(nom)
  if not no then
    no = macroLibre(tonumber(getCfg("macro", "1")))
  end
  local ok, err = creerMacro(no, nom, lignes)
  if not ok then log("Erreur macro " .. nom .. " : " .. tostring(err)); return nil end
  if no >= (tonumber(getCfg("macro", "1")) or 1) then setCfg("macro", no + 1) end
  if rgb then colorerMacro(no, "TC " .. nom:gsub("^Thème ", ""), rgb) end
  return no
end

local macroBascule, basculer -- definis plus bas (section 10)

local function creerLayoutGroupes()
  local s = premierSlot()
  if not preset(s) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end
  local gl = listeGroupes()
  if #gl == 0 then info("Thèmes couleur", "Aucun groupe dans les réglages.") return end

  -- Pack : on demande a chaque fois
  local rp = MessageBox({
    title = "Thèmes couleur - layout par groupe",
    message = "Ajouter les 16 thèmes du pack dans le layout ?\n\n"
           .. "Oui : pack + tes thèmes perso.\nNon : seulement tes thèmes perso.",
    commands = { { value = 1, name = "Oui, avec le pack" }, { value = 2, name = "Non, mes thèmes seulement" },
                 { value = 0, name = "Annuler" } },
  })
  if not rp or rp.result == 0 then return end
  local avecPack = (rp.result == 1)
  setCfg("packG", avecPack and "1" or "0")

  local defs = definitionsThemes(avecPack)
  if #defs == 0 then
    info("Thèmes couleur", avecPack and "Aucun thème trouvé : vérifie que tes couleurs (Red, Blue…) existent dans le pool Color."
      or "Tu n'as pas encore de thème perso.\nCrée-en avec « Créer un thème », ou relance en choisissant le pack.")
    return
  end

  local noms = {}
  for _, g in ipairs(gl) do table.insert(noms, nomGroupe(g)) end
  local OPT_COUL = "Boutons de thème colorés"
  local r = MessageBox({
    title = "Thèmes couleur - layout par groupe",
    message = #defs .. " thème(s).\nLignes : ALL, puis " .. table.concat(noms, ", ") .. ".\n\n"
           .. "Les thèmes d'une ligne de groupe ne changent QUE ce groupe.\n"
           .. "Afficheurs par groupe : presets 4." .. premierAffichage() .. " à 4." .. (premierAffichage() + #gl * 3 - 1)
           .. "\n(ne les utilise jamais dans tes effets).",
    commands = { { value = 1, name = "Créer" }, { value = 0, name = "Annuler" } },
    inputs = {
      { name = "Numéro de layout",   value = getCfg("layoutG", tostring(layoutLibre())), whiteFilter = "0123456789" },
      { name = "Thèmes par ligne",   value = getCfg("colsG", "8"),  whiteFilter = "0123456789" },
      { name = "Largeur bouton",     value = getCfg("w", "120"),    whiteFilter = "0123456789" },
      { name = "Hauteur bouton",     value = getCfg("h", "80"),     whiteFilter = "0123456789" },
      { name = "Premier afficheur",  value = tostring(premierAffichage()), whiteFilter = "0123456789" },
    },
    states = { { name = OPT_COUL, state = true } },
  })
  if not r or r.result ~= 1 then return end

  local no   = tonumber(r.inputs["Numéro de layout"])
  local cols = math.max(1, tonumber(r.inputs["Thèmes par ligne"]) or 8)
  local W    = math.max(40, tonumber(r.inputs["Largeur bouton"]) or 120)
  local H    = math.max(30, tonumber(r.inputs["Hauteur bouton"]) or 80)
  local aff  = tonumber(r.inputs["Premier afficheur"]) or 111
  local avecCouleurs = etatCoche(r, OPT_COUL)
  if not no then info("Thèmes couleur", "Numéro de layout invalide.") return end

  -- Les afficheurs ne doivent pas chevaucher les emplacements ni des presets etrangers
  if aff <= s + 2 and aff + #gl * 3 - 1 >= s then
    info("Thèmes couleur", "Les afficheurs chevauchent les emplacements Couleur A/B/C.\nChoisis un autre numéro.")
    return
  end
  local occupes = {}
  for k = 1, #gl do for i = 1, 3 do
    local n = aff + (k - 1) * 3 + (i - 1)
    local p = preset(n)
    if p and not tostring(p.name or ""):match("^Aff ") then table.insert(occupes, "4." .. n .. " (" .. (p.name or "") .. ")") end
  end end
  if #occupes > 0 then
    info("Thèmes couleur", "Ces presets sont déjà utilisés :\n" .. table.concat(occupes, "\n") .. "\n\nChoisis un autre « Premier afficheur ».")
    return
  end
  setCfg("affichage", aff); setCfg("layoutG", no); setCfg("colsG", cols); setCfg("w", W); setCfg("h", H)

  local dansExistant = false
  if DataPool().Layouts[no] ~= nil then
    local rl = MessageBox({
      title = "Thèmes couleur - layout " .. no,
      message = "Le layout " .. no .. " (" .. (DataPool().Layouts[no].name or "") .. ") existe déjà.\n\n"
             .. "Ajouter dedans : tes éléments restent, les lignes de thèmes\nsont ajoutées en dessous.\n\n"
             .. "Remplacer : ce layout est supprimé puis recréé\n(les macros ne sont pas supprimées).",
      commands = { { value = 1, name = "Ajouter dedans" }, { value = 2, name = "Remplacer" }, { value = 0, name = "Annuler" } },
    })
    if not rl or rl.result == 0 then return end
    if rl.result == 2 then
      Cmd("Delete Layout " .. no .. " /NoConfirm")
    else
      dansExistant = true
    end
  end

  preparerAffichages(gl)
  local tags = etiquettes(gl)
  local gAll = groupeAll()
  imagesAppliquees = 0
  local imgCrees, imgImportees, imgDossier = 0, 0, nil
  if avecCouleurs then imgCrees, imgImportees, imgDossier = genererImages(defs, true) end

  -- Macros : ALL ("Thème X") puis une par groupe ("X · groupe")
  local blocs = { { titre = gAll and ("Group " .. gAll) or nil, aff = nil, macros = {} } }
  for k, g in ipairs(gl) do table.insert(blocs, { titre = "Group " .. g, k = k, macros = {} }) end

  for _, d in ipairs(defs) do
    local rgb = avecCouleurs and d.rgb or nil
    local slug = avecCouleurs and slugImage(d.nom, d.nos) or nil
    local mAll = ecrireMacroTheme(d.nom, 0, "Thème " .. d.nom, lignesThemeAll(d.nos, gl), rgb, slug, d.nom)
    if mAll then table.insert(blocs[1].macros, mAll) end
    for k, g in ipairs(gl) do
      local m = ecrireMacroTheme(d.nom, k, d.nom .. " · " .. nomCourt(g), lignesThemeGroupe(d.nos, g, k), rgb, slug,
        d.nom .. " ·" .. tags[k])
      if m then table.insert(blocs[k + 1].macros, m) end
    end
  end

  -- Boutons Inverser (appellent le plugin)
  local inv = {}
  inv[1] = ecrireMacro("Inverser · ALL", { 'Plugin "ThemesCouleur" "inverser 0"' }, nil)
  for k, g in ipairs(gl) do
    inv[k + 1] = ecrireMacro("Inverser · " .. nomCourt(g), { 'Plugin "ThemesCouleur" "inverser ' .. k .. '"' }, nil)
  end

  -- Boutons bascule Thèmes / Couleur fixe
  local bas = {}
  bas[1] = macroBascule(0)
  for k in ipairs(gl) do bas[k + 1] = macroBascule(k) end

  if not dansExistant then
    Cmd("Store Layout " .. no)
    Cmd('Label Layout ' .. no .. ' "Thèmes par groupe"')
  end
  local lay = DataPool().Layouts[no]
  if not lay then info("Thèmes couleur", "Le layout n'a pas pu être créé.") return end

  local GAP = 8
  local lignesParBloc = math.max(1, math.ceil(#defs / cols))
  local hBloc = lignesParBloc * (H + GAP) + math.floor(H * 0.35)
  local total = #blocs * hBloc
  local xInv = 4 * (W + GAP) + GAP            -- bouton Inverser (apres groupe + A B C)
  local xBas = 5 * (W + GAP) + 2 * GAP        -- bouton Thèmes / Couleur fixe
  local x0 = 6 * (W + GAP) + 4 * GAP          -- debut des themes

  -- Layout existant : on place nos lignes sous les elements deja presents
  local dy = 0
  if dansExistant then
    local function lire(el, prop)
      local ok, v = pcall(function() return el:Get(prop) end)
      if ok and tonumber(v) then return tonumber(v) end
      ok, v = pcall(function() return el[prop:lower()] end)
      if ok and tonumber(v) then return tonumber(v) end
      return nil
    end
    local minY, maxH = nil, 0
    for _, el in ipairs(lay:Children()) do
      local y = lire(el, "PosY")
      if y and (not minY or y < minY) then minY = y end
      local hh = lire(el, "PositionH") or lire(el, "Height")
      if hh and hh > maxH then maxH = hh end
    end
    if minY then
      dy = minY - maxH - 80 - total
    elseif #lay:Children() > 0 then
      dy = -(total + 400)
    end
  end

  local positionsOk, manques = true, 0
  local function ajouter(objet, x, y)
    local avant = #lay:Children()
    Cmd("Assign " .. objet .. " At Layout " .. no)
    local enfants = lay:Children()
    if #enfants > avant then
      if not placer(enfants[#enfants], x, y, W, H) then positionsOk = false end
    else
      manques = manques + 1
    end
  end

  setCfg("geoG", table.concat({ no, W, H, GAP, cols, x0, lignesParBloc, #gl }, ","))
  for b, bloc in ipairs(blocs) do
    local yHaut = total - (b - 1) * hBloc - (H + GAP) + dy
    setCfg("blocG_" .. b, yHaut .. "," .. #bloc.macros)
    if bloc.titre then ajouter(bloc.titre, 0, yHaut) end
    for i = 1, 3 do
      local presetAff = bloc.k and affichage(bloc.k, i) or (s + i - 1)
      ajouter("Preset 4." .. presetAff, i * (W + GAP), yHaut)
    end
    if inv[b] then ajouter("Macro " .. inv[b], xInv, yHaut) end
    if bas[b] then ajouter("Macro " .. bas[b], xBas, yHaut) end
    for j, m in ipairs(bloc.macros) do
      local ligne = math.floor((j - 1) / cols)
      local col = (j - 1) % cols
      ajouter("Macro " .. m, x0 + col * (W + GAP), yHaut - ligne * (H + GAP))
    end
  end

  basculer(0, "init")

  local msg = (dansExistant and ("Lignes de thèmes ajoutées dans le layout " .. no .. ", sous tes éléments.\n")
      or ("Layout " .. no .. " « Thèmes par groupe » créé.\n"))
    .. #blocs .. " lignes : ALL + " .. #gl .. " groupe(s), " .. #defs .. " thème(s) chacune, rangés par teinte."
  if dansExistant then
    msg = msg .. "\n\nSi tu relances « Ajouter dedans » sur ce layout, les boutons seront ajoutés\nen double : supprime d'abord les anciens en mode Setup."
  end
  if avecCouleurs then
    msg = msg .. "\nImages 3 couleurs appliquées : " .. imagesAppliquees .. " bouton(s)."
    if imgCrees > imgImportees then
      msg = msg .. "\n\n" .. (imgCrees - imgImportees) .. " nouvelle(s) image(s) créée(s) dans :\n" .. tostring(imgDossier)
        .. "\nmais pas importée(s) automatiquement.\nImporte les fichiers TC_*.png dans le pool Images, puis relance ce bouton."
    elseif imgCrees == 0 and not imgDossier then
      msg = msg .. "\n\nImpossible d'écrire les images (dossier introuvable) : voir System Monitor."
    end
  end
  if manques > 0 then msg = msg .. "\n\n" .. manques .. " élément(s) non ajouté(s) : voir System Monitor." end
  if not positionsOk then msg = msg .. "\n\nPlacement automatique impossible : range les boutons en mode Setup." end
  log(msg)
  info("Thèmes couleur", msg)
end

-- ---------------------------------------------------------------------
-- 8. Modifier un theme existant (pack ou perso)
-- ---------------------------------------------------------------------
-- Remplace les lignes d'une macro sans la supprimer (elle garde sa place dans le layout)
local function remplacerLignes(no, lignes)
  local m = DataPool().Macros[no]
  if not m then return false end
  local avec = { "Blind On" }
  for _, l in ipairs(lignes) do table.insert(avec, l) end
  table.insert(avec, "Blind Off")
  pcall(Cmd, "Delete Macro " .. no .. ".1 Thru " .. no .. ".9999 /NoConfirm")
  if #m:Children() > 0 then
    pcall(function() for i = #m:Children(), 1, -1 do m:Remove(i) end end)
  end
  if #m:Children() > 0 then return false end
  local ok = pcall(function()
    for _, l in ipairs(avec) do
      local ligne = m:Append()
      ligne:Set("Command", l)
    end
  end)
  return ok and #m:Children() >= #avec
end

local function modifierTheme()
  if not preset(premierSlot()) then
    info("Thèmes couleur", "Les emplacements n'existent pas encore.\nFais d'abord « Installer / réglages ».")
    return
  end
  local defs = definitionsThemes()
  if #defs == 0 then
    info("Thèmes couleur", "Aucun thème trouvé : installe le pack ou crée des thèmes d'abord.")
    return
  end
  local items = {}
  for _, d in ipairs(defs) do table.insert(items, d.nom) end
  local _, choix = PopupInput({ title = "Quel thème modifier ?", caller = GetFocusDisplay(), items = items })
  if not choix then return end
  local d = nil
  for _, x in ipairs(defs) do if x.nom == choix then d = x end end
  if not d then return end

  local r = MessageBox({
    title = "Modifier « " .. d.nom .. " »",
    message = "Couleurs actuelles :\n" .. texteCouleurs(d.nos) .. "\n\nChoisis les nouvelles couleurs.",
    commands = { { value = 1, name = "Choisir les couleurs" }, { value = 0, name = "Annuler" } },
  })
  if not r or r.result ~= 1 then return end
  local nos = choisirTroisCouleurs()
  if not nos then return end
  if not ouiNon("Modifier « " .. d.nom .. " »", "Avant :\n" .. texteCouleurs(d.nos)
      .. "\n\nAprès :\n" .. texteCouleurs(nos) .. "\n\nEnregistrer ?") then return end

  -- Nom : proposé automatiquement si l'ancien nom venait des couleurs
  local function nomAuto(c)
    local t = {}
    local deux = c[3] and c[1] and c[3] == c[1]
    for i = 1, deux and 2 or 3 do if c[i] then table.insert(t, nomCouleur(c[i])) end end
    return table.concat(t, "/")
  end
  -- Nom automatique = uniquement des noms de couleurs separes par "/" (ex. "Blue/Orange"),
  -- meme s'il ne correspond plus aux couleurs actuelles
  local function estNomAuto(nom)
    local n = 0
    for morceau in tostring(nom):gmatch("[^/]+") do
      n = n + 1
      if not presetParNom(morceau) then return false end
    end
    return n >= 1 and n <= 3
  end
  local propose = (d.nom == nomAuto(d.nos) or estNomAuto(d.nom)) and nomAuto(nos) or d.nom
  local rn = MessageBox({
    title = "Modifier « " .. d.nom .. " »",
    message = "Nom du thème (sur les boutons) :",
    commands = { { value = 1, name = "Valider" }, { value = 0, name = "Annuler" } },
    inputs = { { name = "Nom", value = propose } },
  })
  if not rn or rn.result ~= 1 then return end
  local nouveau = nettoyerNom(rn.inputs["Nom"]):gsub("^Thème%s+", "")
  if nouveau == "" then nouveau = d.nom end
  if nouveau ~= d.nom then
    for _, x in ipairs(defs) do
      if x.nom == nouveau then
        info("Thèmes couleur", "Un thème s'appelle déjà « " .. nouveau .. " ».\nChoisis un autre nom.")
        return
      end
    end
  end

  local gl = listeGroupes()
  local tags = etiquettes(gl)

  -- Renommage : Note + nom de chaque macro, réglages, anciennes images
  if nouveau ~= d.nom then
    local ancien = d.nom
    for k = 0, #gl do
      local nomLong = (k == 0) and ("Thème " .. ancien) or (ancien .. " · " .. nomCourt(gl[k]))
      local no = macroParCle(cleTheme(ancien, k)) or macroParNom(nomLong)
      if no then
        local m = DataPool().Macros[no]
        pcall(function() m:Set("Note", cleTheme(nouveau, k)) end)
        local bouton = (k == 0) and nouveau or (nouveau .. " ·" .. tags[k])
        Cmd('Label Macro ' .. no .. ' "' .. bouton .. '"')
      end
    end
    setCfg("def_" .. ancien, "")
    if d.pack then setCfg("packMasque_" .. ancien, "1") end
    local base = baseImage(ancien):lower()
    supprimerImages(function(n) return n:sub(1, #base) == base end)
    d.nom = nouveau
  end

  -- Sauvegarde : ces couleurs remplacent celles du thème, y compris pour le pack
  local code = {}
  for i = 1, 3 do code[i] = nos[i] and tostring(nos[i]) or "0" end
  setCfg("def_" .. d.nom, table.concat(code, ","))
  d.nos = nos
  d.rgb = rgbDe(nos[1] or nos[2] or nos[3])
  imagesAppliquees = 0
  local _, _, dossier = genererImages({ d })
  local slug = slugImage(d.nom, d.nos)
  local faites, refaire = 0, false

  local function maj(k, nomLong, lignes, nomBouton)
    local no = macroParCle(cleTheme(d.nom, k)) or macroParNom(nomLong)
    if not no then return end
    if not remplacerLignes(no, lignes) then
      -- dernier recours : macro recreee au meme numero
      creerMacro(no, nomBouton, lignes)
      pcall(function() DataPool().Macros[no]:Set("Note", cleTheme(d.nom, k)) end)
      refaire = true
    end
    faites = faites + 1
    colorerMacro(no, "TC " .. d.nom, d.rgb, slug)
  end

  maj(0, "Thème " .. d.nom, lignesThemeAll(d.nos, gl), d.nom)
  for k, g in ipairs(gl) do
    maj(k, d.nom .. " · " .. nomCourt(g), lignesThemeGroupe(d.nos, g, k), d.nom .. " ·" .. tags[k])
  end

  local msg
  if faites == 0 then
    msg = "Couleurs enregistrées, mais aucune macro de ce thème trouvée.\nRelance « Layout par groupe » pour les créer."
  else
    msg = "« " .. d.nom .. " » modifié : " .. faites .. " macro(s) mises à jour"
      .. (imagesAppliquees > 0 and ", image mise à jour." or ".")
      .. "\n\nLe thème peut changer de place dans l'ordre des teintes :\nrelance « Layout par groupe » quand tu veux pour le réordonner."
    if refaire then
      msg = msg .. "\n\nCertaines macros ont dû être recréées : si un bouton manque dans le layout,\nrelance « Layout par groupe »."
    end
  end
  log(msg)
  info("Thèmes couleur", msg)
end

-- ---------------------------------------------------------------------
-- 9. Ajouter un nouveau theme directement dans le layout par groupe
-- ---------------------------------------------------------------------
rgbDeNo = function(nos) return rgbDe(nos[1] or nos[2] or nos[3]) end

ajouterThemeAuLayout = function(d)
  local geo = getCfg("geoG", nil)
  if not geo then return false, "aucun layout par groupe" end
  local v = {}
  for x in geo:gmatch("[^,]+") do table.insert(v, tonumber(x)) end
  local no, W, H, GAP, cols, x0, lpb = v[1], v[2], v[3], v[4], v[5], v[6], v[7]
  local lay = DataPool().Layouts[no]
  if not lay then return false, "layout " .. tostring(no) .. " introuvable" end

  local gl = listeGroupes()
  local tags = etiquettes(gl)
  imagesAppliquees = 0
  genererImages({ d })
  local slug = slugImage(d.nom, d.nos)
  local macros = {}
  macros[1] = ecrireMacroTheme(d.nom, 0, "Thème " .. d.nom, lignesThemeAll(d.nos, gl), d.rgb, slug, d.nom)
  for k, g in ipairs(gl) do
    macros[k + 1] = ecrireMacroTheme(d.nom, k, d.nom .. " · " .. nomCourt(g), lignesThemeGroupe(d.nos, g, k),
      d.rgb, slug, d.nom .. " ·" .. tags[k])
  end

  local places, pleins = 0, 0
  for b = 1, #gl + 1 do
    local bl = getCfg("blocG_" .. b, nil)
    if bl and macros[b] then
      local y, n = bl:match("^([%-%d%.]+),(%d+)$")
      y, n = tonumber(y), tonumber(n)
      if y and n then
        if n + 1 > lpb * cols then
          pleins = pleins + 1
        else
          local col, ligne = n % cols, math.floor(n / cols)
          local avant = #lay:Children()
          Cmd("Assign Macro " .. macros[b] .. " At Layout " .. no)
          local enfants = lay:Children()
          if #enfants > avant then
            placer(enfants[#enfants], x0 + col * (W + GAP), y - ligne * (H + GAP), W, H)
            places = places + 1
          end
          setCfg("blocG_" .. b, y .. "," .. (n + 1))
        end
      end
    end
  end
  return true, places, pleins
end

-- ---------------------------------------------------------------------
-- 10. Bascule Thèmes / Couleur fixe (séquences « Color Group N » du Starter Show)
--     Thèmes actifs : Color Group en priorité Low  -> les effets à thème passent devant
--     Couleur fixe  : Color Group en priorité High -> la couleur fixe passe devant
--     N = numéro du groupe (Color Group 1 = Group 1, etc.)
-- ---------------------------------------------------------------------
local function cleBascule(k) return "TCB|" .. k end

local function etatFixe(k)
  local ok, v = pcall(GetVar, GlobalVars(), "TC_fixe_" .. k)
  return ok and tostring(v) == "1"
end

local function ecrireEtatFixe(k, fixe)
  pcall(SetVar, GlobalVars(), "TC_fixe_" .. k, fixe and "1" or "0")
end

-- Change la priorité de toutes les séquences « Color Group N ... » des groupes demandés
local function appliquerPriorite(numerosGroupes, fixe, parCommande)
  local cible = {}
  for _, g in ipairs(numerosGroupes) do cible[g] = true end
  local prio, n = fixe and "High" or "Low", 0
  for _, sq in ipairs(DataPool().Sequences:Children()) do
    local num = tonumber(tostring(sq.name or ""):match("^%s*[Cc]olor [Gg]roup%s+(%d+)"))
    if num and cible[num] then
      if parCommande then
        -- même file d'attente que les commandes de fondu : l'ordre est respecté
        pcall(Cmd, 'Set Sequence ' .. sq.no .. ' Property "Priority" "' .. prio .. '"')
      else
        local ok = pcall(function() sq:Set("Priority", prio) end)
        if not ok then pcall(Cmd, 'Set Sequence ' .. sq.no .. ' Property "Priority" "' .. prio .. '"') end
      end
      n = n + 1
    end
  end
  return n
end

-- Nom + couleur du bouton : vert = thèmes actifs, orange = couleur fixe
local function majBoutonBascule(k, fixe)
  local no = macroParCle(cleBascule(k))
  if not no then return end
  local nom = fixe and "Couleur fixe" or "Thèmes actifs"
  Cmd('Label Macro ' .. no .. ' "' .. nom .. '"')
  local a = appearance(fixe and "TC Couleur fixe" or "TC Thèmes actifs", fixe and { 215, 95, 30 } or { 40, 160, 85 })
  if a then
    local aH = poolAppearances()[a]
    local m = DataPool().Macros[no]
    pcall(function() m.appearance = aH end)
    if not lireRef(m, "Appearance") then pcall(Cmd, "Assign Appearance " .. a .. " At Macro " .. no) end
  end
end

-- k = 0 : tous les groupes ; sinon le groupe de rang k
-- Fondu des MAtricks « Color Group N » (réglé par les boutons Fade du Starter Show).
-- Pendant la bascule on le met à 0 (sinon la séquence recalculée repart du blanc),
-- puis on remet la valeur d'origine.
local function lireFondu(g)
  local nom = "Color Group " .. g
  local ok, res = pcall(function()
    for _, mt in ipairs(DataPool().MAtricks:Children()) do
      if mt.name == nom then
        for _, prop in ipairs({ "FadeFromX", "FadefromX", "fadefromx" }) do
          local ok2, v = pcall(function() return mt:Get(prop) end)
          if ok2 and v ~= nil then return tostring(v) end
        end
      end
    end
    return nil
  end)
  if ok then return res end
  return nil
end

local function ecrireFondu(g, valeur)
  pcall(Cmd, 'Set MAtricks "Color Group ' .. g .. '" "FadefromX" "' .. valeur .. '"')
end

local function attendre(sec)
  pcall(function() coroutine.yield(sec) end)
end

-- Mode « priorité » : les séquences Color Group restent TOUJOURS allumées
-- (les effets sans Couleur A/B/C gardent leur couleur fixe).
--   Thèmes actifs : priorité Low  -> les effets à thème passent devant
--   Couleur fixe  : priorité High -> la couleur fixe passe devant
-- forcer : true / false pour imposer un état, "init" = thèmes actifs partout
basculer = function(k, forcer)
  local gl = listeGroupes()
  local fixe
  if forcer == "init" then fixe = false
  elseif forcer ~= nil then fixe = forcer
  else fixe = not etatFixe(k) end
  local numeros = {}
  if k == 0 then
    for rang, g in ipairs(gl) do
      table.insert(numeros, g)
      ecrireEtatFixe(rang, fixe)
      majBoutonBascule(rang, fixe)
    end
  elseif gl[k] then
    table.insert(numeros, gl[k])
  end
  ecrireEtatFixe(k, fixe)
  majBoutonBascule(k, fixe)

  -- Bascule sans fondu (pas de saut blanc), puis fondu d'origine remis
  -- Ordre : 1) fondu à 0  2) petite attente  3) priorité  4) attente  5) fondu d'origine
  local fondus = {}
  if forcer ~= "init" then
    for _, g in ipairs(numeros) do
      local v = lireFondu(g)
      if v and v ~= "" and v ~= "0" then
        fondus[g] = v
        ecrireFondu(g, "0")
      end
    end
  end
  local avecFondu = next(fondus) ~= nil
  if avecFondu then attendre(0.1) end
  local n = appliquerPriorite(numeros, fixe, true)
  if avecFondu then
    attendre(0.6)
    for g, v in pairs(fondus) do ecrireFondu(g, v) end
  end
  log((fixe and "Couleur fixe" or "Thèmes actifs") .. " : " .. n .. " séquence(s) Color Group réglée(s).")
  if n == 0 then log("Aucune séquence « Color Group N ... » trouvée pour ce(s) groupe(s).") end
end

-- Crée (ou retrouve) le bouton bascule d'une ligne
macroBascule = function(k)
  local no = macroParCle(cleBascule(k))
  if not no then
    no = macroLibre(tonumber(getCfg("macro", "1")))
    if not creerMacro(no, "Thèmes actifs", { 'Plugin "ThemesCouleur" "bascule ' .. k .. '"' }) then return nil end
    setCfg("macro", no + 1)
    pcall(function() DataPool().Macros[no]:Set("Note", cleBascule(k)) end)
  end
  return no
end

-- ---------------------------------------------------------------------
-- Menu principal
-- ---------------------------------------------------------------------
local function etat()
  local s = premierSlot()
  local lignes = { "Groupes : " .. commandeGroupes() }
  for i = 1, 3 do
    local p = preset(s + i - 1)
    table.insert(lignes, "Couleur " .. LETTRES[i] .. " (4." .. (s + i - 1) .. ") : "
      .. (p and "OK" or "pas encore créée"))
  end
  return table.concat(lignes, "\n")
end

local function Main(displayHandle, argument)
  local k = tostring(argument or ""):match("^%s*inverser%s+(%d+)%s*$")
  if k then
    inverser(tonumber(k))
    return
  end
  local kb = tostring(argument or ""):match("^%s*bascule%s+(%d+)%s*$")
  if kb then
    basculer(tonumber(kb))
    return
  end
  while true do
    local r = MessageBox({
      title = "Thèmes couleur v3.8",
      message = etat(),
      commands = {
        { value = 1, name = "Installer / réglages" },
        { value = 6, name = "Pack de thèmes prêt" },
        { value = 2, name = "Créer un thème (macro)" },
        { value = 8, name = "Modifier un thème" },
        { value = 5, name = "Créer le layout" },
        { value = 7, name = "Layout par groupe" },
        { value = 3, name = "Changer les couleurs maintenant" },
        { value = 4, name = "Réparer les macros" },
        { value = 0, name = "Fermer" },
      },
    })
    if not r or r.result == 0 then return end
    if r.result == 1 then installer()
    elseif r.result == 2 then creerTheme()
    elseif r.result == 3 then appliquerMaintenant()
    elseif r.result == 4 then reparerMacros()
    elseif r.result == 5 then creerLayout()
    elseif r.result == 6 then installerPack()
    elseif r.result == 7 then creerLayoutGroupes()
    elseif r.result == 8 then modifierTheme() end
  end
end

return Main
