/*
    Place la coque, la barre d'état (batterie, météo, heure, GPS, réseau), la barre d'app,
    le dock ou le rail, la carte et la zone de contenu.
*/
disableSerialization;
private _d = [] call comspec_atak_native_fnc_display;
if (isNull _d) exitWith { false };
// Mesure (fn_perfAcc, RPT) : « téléphone : disposition », dock compris (« dock (dessin) » ou « dock (gardé) »).
private _layT0 = diag_tickTime;
// Disposition déjà calculée par l'appelant (glisser du téléphone, fn_phoneDrag) : pas de second calcul.
private _l = param [0, createHashMap, [createHashMap]];
if ((count _l) isEqualTo 0) then { _l = [] call comspec_atak_native_fnc_layoutGet; };
// Calques hors zone de contenu recréés à la nouvelle place (faux : fn_pageRender, qui les recrée lui-même après la page).
private _overlays = param [1, true, [true]];
private _s = uiNamespace getVariable ["COMSPEC_ATAK_State", createHashMap];
// Glisser de la coque en cours (fn_phoneDrag MOVE, à chaque image) : contrôles existants déplacés, pas recréés.
private _dragging = (count (_s getOrDefault ["drag", []])) > 0;
private _page = _s getOrDefault ["activePage", "LAUNCHER"];
private _interactive = _l get "interactive";
private _ratio = (uiNamespace getVariable ["COMSPEC_ATAK_Ratio", pixelH / pixelW]);

private _set = {
    params ["_idc", "_pos"];
    private _c = _d displayCtrl _idc;
    _c ctrlSetPosition _pos;
    _c ctrlCommit 0;
    _c
};

private _phone = [88509, _l get "phone"] call _set;
// Bordure bleue de l'interaction avec la miniature (Maj+U, fn_miniInteract) : retirée à la demande (« contour bleu » trop grand, bien
// au-delà du cadre du téléphone). Seul le nettoyage reste, pour une bordure créée par une mise en page d'avant.
private _bord = _d getVariable ["COMSPEC_MiniBorder", []];
if ((count _bord) > 0) then { { ctrlDelete _x; } forEach _bord; _d setVariable ["COMSPEC_MiniBorder", []]; };
_phone ctrlSetText (((_l get "phoneTexture")) call comspec_atak_native_fnc_tr);
(_l get "device") params ["_dx", "_dy", "_dw", "_dh"];
(_l get "status") params ["", "_sy", "", "_sh"];
(_l get "appbar") params ["", "_ay", "", "_ah"];
private _pad = _l get "pad";
private _font = _l get "font";
private _fontS = _l get "fontSmall";

private _devOld = ctrlPosition (_d displayCtrl 88510);
[88510, _l get "device"] call _set;
[88511, _l get "status"] call _set;
// Thème (fn_theme, 3.1.0) : fond de l'écran et de la page au thème choisi ; barres système (état, app, dock, rail)
// toujours sombres (« chrome »), titre et textes fixes dans la couleur des barres.
private _th = [] call comspec_atak_native_fnc_theme;
(_d displayCtrl 88510) ctrlSetBackgroundColor (_th get "bg1");
(_d displayCtrl 88540) ctrlSetBackgroundColor (_th get "bg1");
{ (_d displayCtrl _x) ctrlSetBackgroundColor (_th get "chrome"); } forEach [88511, 88515, 88516, 88520];
{ (_d displayCtrl _x) ctrlSetTextColor (_th get "onChrome"); } forEach [88513, 88518, 88524, 88525, 88528];
(_d displayCtrl 88531) ctrlSetBackgroundColor (_th get "bg1");

// Barre d'état : batterie | météo ........ heure ........ GPS | réseau
private _ih = _sh * 0.8;
private _iw = _ih * 2 / _ratio;
private _iy = _sy + (_sh - _ih) / 2;
[88512, [_dx + _pad, _iy, _iw, _ih]] call _set;
[88513, [_dx + _pad + _iw, _sy, _iw * 1.3, _sh]] call _set;
private _wx = _dx + _pad * 2 + _iw * 2.3;
// Largeur de la météo : celle d'origine, réduite pour ne pas toucher l'heure (42 % de l'écran) sur un écran étroit (mode petit).
private _ww = (_iw * 3.6) min ((_dx + _dw * 0.41) - _wx);
// Météo : affichée en mode petit aussi si elle tient (au moins la place d'une icône et de « 6°C ») ; avant, masquée d'office.
private _weatherFits = _ww >= (_iw * 2.2);
[88514, [_wx, _sy + _sh * 0.08, _ww, _sh * 0.84]] call _set;
[88523, [_wx + _pad * 0.5, _iy, _ih / _ratio, _ih]] call _set;
[88524, [_wx + _pad + _ih / _ratio, _sy, _ww - _ih / _ratio - _pad, _sh]] call _set;
[88525, [_dx + _dw * 0.42, _sy, _dw * 0.16, _sh]] call _set;
[88548, [_dx + _dw * 0.58, _iy, _ih / _ratio, _ih]] call _set;
[88549, [_dx + _dw * 0.58 + _pad + _ih / _ratio, _iy, _ih / _ratio, _ih]] call _set;
[88527, [_dx + _dw - _pad - _iw, _iy, _iw, _ih]] call _set;
[88526, [_dx + _dw - _pad * 2 - _iw - _ih / _ratio, _iy, _ih / _ratio, _ih]] call _set;
{ (_d displayCtrl _x) ctrlSetFontHeight _fontS; } forEach [88513, 88524];
// Police choisie (Réglages > Police) sur les textes fixes : batterie, météo, heure, titre de l'app, aide HUD.
{ _x params ["_idc", "_cls"]; [_d displayCtrl _idc, _cls, true] call comspec_atak_native_fnc_fontApply; } forEach [[88513, "COMSPEC_RscLabel"], [88524, "COMSPEC_RscText"], [88525, "COMSPEC_RscText"], [88518, "COMSPEC_RscLabel"], [88528, "COMSPEC_RscLabel"]];
// Mémoire vive (« RAM nn % », mise à jour par fn_statusUpdate) : entre le logo de liaison et le GPS, si la place suffit.
private _ram = uiNamespace getVariable ["COMSPEC_ATAK_RamCtrl", controlNull];
if (isNull _ram || {(ctrlParent _ram) isNotEqualTo _d}) then {
    _ram = _d ctrlCreate ["COMSPEC_RscTextRight", -1];
    _ram ctrlSetTextColor [0.62, 0.70, 0.66, 1];
    uiNamespace setVariable ["COMSPEC_ATAK_RamCtrl", _ram];
};
// Type de liaison (SAT, MPU, relais, passerelle, PC ; fn_statusUpdate) : juste à gauche de la barre de signal, la RAM s'écarte.
private _netCtl = uiNamespace getVariable ["COMSPEC_ATAK_NetTypeCtrl", controlNull];
if (isNull _netCtl || {(ctrlParent _netCtl) isNotEqualTo _d}) then {
    _netCtl = _d ctrlCreate ["COMSPEC_RscTextRight", -1];
    uiNamespace setVariable ["COMSPEC_ATAK_NetTypeCtrl", _netCtl];
};
private _netW = _iw * 2.6;
_netCtl ctrlSetFontHeight (_fontS * 0.8);
// Téléphone en main : l'icône GPS (88526) est juste à gauche de la barre de signal, le libellé se range avant elle
// (capture de TTRD du 14/11 : « SAT » écrit par-dessus l'icône GPS).
_netCtl ctrlSetPosition [_dx + _dw - _pad - _iw - _pad * 0.5 - ([0, _ih / _ratio + _pad] select _interactive) - _netW, _sy, _netW, _sh];
_netCtl ctrlCommit 0;
private _rx0 = _dx + _dw * 0.58 + _pad * 2 + 2 * _ih / _ratio;
private _rx1 = _dx + _dw - _pad * 3 - _iw - ([0, _ih / _ratio + _pad] select _interactive) - _netW;
// Cadenas et libellé du chiffrement (fn_meshKeys "link", mis à jour par fn_statusUpdate) : après le logo de liaison. Le libellé passe avant la mémoire vive.
private _lock = uiNamespace getVariable ["COMSPEC_ATAK_LockCtrl", controlNull];
private _lockTxt = uiNamespace getVariable ["COMSPEC_ATAK_LockTxt", controlNull];
if (isNull _lock || {(ctrlParent _lock) isNotEqualTo _d}) then {
    _lock = _d ctrlCreate ["COMSPEC_RscIcon", -1];
    _lockTxt = _d ctrlCreate ["COMSPEC_RscText", -1];
    uiNamespace setVariable ["COMSPEC_ATAK_LockCtrl", _lock];
    uiNamespace setVariable ["COMSPEC_ATAK_LockTxt", _lockTxt];
};
_lock ctrlSetPosition [_rx0, _iy, _ih / _ratio, _ih];
_lock ctrlCommit 0;
_rx0 = _rx0 + _ih / _ratio;
// Icône de la radio MPU5 (fn_mpuLink "badge", mise à jour par fn_statusUpdate) : juste après le cadenas, avant son libellé et la mémoire vive.
// Priorité quand la barre manque de place : cadenas > icône MPU > libellé du cadenas > RAM ; chaque élément ne s'affiche que s'il tient en entier.
private _mpu = uiNamespace getVariable ["COMSPEC_ATAK_MpuCtrl", controlNull];
if (isNull _mpu || {(ctrlParent _mpu) isNotEqualTo _d}) then {
    _mpu = _d ctrlCreate ["COMSPEC_RscIcon", -1];
    uiNamespace setVariable ["COMSPEC_ATAK_MpuCtrl", _mpu];
};
private _mpuFits = (_rx1 - _rx0) >= (_ih / _ratio);
_mpu setVariable ["fit", _mpuFits];
_mpu ctrlSetPosition [_rx0, _iy, _ih / _ratio, _ih];
_mpu ctrlCommit 0;
if (_mpuFits) then { _rx0 = _rx0 + _ih / _ratio; } else { _mpu ctrlShow false; };
_lockTxt ctrlSetFontHeight (_fontS * 0.8);
_lockTxt ctrlSetText (("COMPROMISE") call comspec_atak_native_fnc_tr);
// Texte de mesure, le plus long : fn_statusUpdate réécrit le vrai libellé au prochain passage.
_lockTxt setVariable ["cs_t", 0];
private _lockW = (ctrlTextWidth _lockTxt) * 1.08;
_lockTxt ctrlSetText "";
private _lockFits = (_rx1 - _rx0) >= _lockW;
_lockTxt ctrlSetPosition [_rx0, _sy, _lockW, _sh];
_lockTxt ctrlCommit 0;
if (_lockFits) then { _rx0 = _rx0 + _lockW; };
_ram ctrlSetPosition [_rx0, _sy, (_rx1 - _rx0) max 0, _sh];
_ram ctrlSetFontHeight (_fontS * 0.9);
_ram ctrlCommit 0;
if ((ctrlText _ram) isEqualTo "") then { _ram ctrlSetText (("RAM 00%") call comspec_atak_native_fnc_tr); };
// Mode PETIT : barre d'état allégée (batterie, météo si elle tient, heure, notifications, réseau) ; mémoire vive masquée.
private _slimBar = (_l get "mini") && {!(_l get "texture")};
{ (_d displayCtrl _x) ctrlShow (!_slimBar || _weatherFits); } forEach [88514, 88523, 88524];
_ram ctrlShow (!_slimBar && {(ctrlTextWidth _ram) <= (_rx1 - _rx0)});
_lockTxt ctrlShow (!_slimBar && {_lockFits});
(_d displayCtrl 88525) ctrlSetFontHeight _font;

// Barre d'app : retour | titre ........ rotation | mini/plein | apps
[88515, _l get "appbar"] call _set;
private _bh = _ah * 0.62;
private _bw = _bh / _ratio;
private _by = _ay + (_ah - _bh) / 2;
private _step = _bw * 1.7;
// Titre (4.1.1) : de la droite du bouton retour jusqu'au premier bouton de droite affiché. Avant, sa largeur valait
// « écran − 4 pas de bouton », pas liés à la place réelle : en petit format (téléphone mini réduit, texte agrandi), il
// restait 3 à 65 px et « DISTANCES », « MESSAGES », « INTER-TEAM », « APPLICATIONS » étaient coupés même réduits à 65 %.
private _tx = _dx + _pad * 2 + _bw * 1.2;
private _nRight = [0, [2, 3] select (_l get "mini")] select _interactive;
// Barre étroite : boutons de droite resserrés (pas de 1,3 au lieu de 1,7) pour laisser la place au titre.
if (_nRight > 0 && {(_dx + _dw - _pad - _bw - _step * (_nRight - 1) - _pad - _tx) < _dw * 0.45}) then { _step = _bw * 1.3; };
private _tEnd = [_dx + _dw - _pad, _dx + _dw - _pad - _bw - _step * (_nRight - 1) - _pad] select (_nRight > 0);
// Sans le bouton de rotation (mini en main) : place gagnée si le titre ne tient toujours pas (fn_titleFit).
private _tEnd2 = [_tEnd, _dx + _dw - _pad - _bw - _step - _pad] select (_nRight isEqualTo 3);
[88517, [_dx + _pad, _by, _bw, _bh]] call _set;
[88518, [_tx, _ay, (_tEnd - _tx) max 0, _ah]] call _set;
[88519, [_dx + _dw - _pad - _bw, _by, _bw, _bh]] call _set;
[88521, [_dx + _dw - _pad - _bw - _step, _by, _bw, _bh]] call _set;
[88522, [_dx + _dw - _pad - _bw - _step * 2, _by, _bw, _bh]] call _set;
[88528, [_dx + _dw * 0.45, _ay, _dw * 0.55 - _pad, _ah]] call _set;
(_d displayCtrl 88518) ctrlSetFontHeight _font;
(_d displayCtrl 88528) ctrlSetFontHeight _fontS;
// Téléphone porté : pastille « main + Ctrl+Maj+U » à droite de la barre d'app au lieu de la phrase ;
// coupée dans Réglages > Personnalisation (profil COMSPEC_ATAK_HandHint) pour un écran sans indication.
(_d displayCtrl 88528) ctrlSetText (("") call comspec_atak_native_fnc_tr);
(uiNamespace getVariable ["COMSPEC_ATAK_HandHintCtrls", []]) params [["_hBg", controlNull], ["_hIc", controlNull], ["_hKey", controlNull]];
if (isNull _hBg || {(ctrlParent _hBg) isNotEqualTo _d}) then {
    _hBg = _d ctrlCreate ["COMSPEC_RscText", -1];
    _hBg ctrlSetBackgroundColor [0, 0, 0, 0.55];
    _hIc = _d ctrlCreate ["COMSPEC_RscPicture", -1];
    _hIc ctrlSetText (("\z\comspec_atak_native\addons\main\data\ui_hand.paa") call comspec_atak_native_fnc_tr);
    _hIc ctrlSetTextColor [0.88, 0.93, 0.9, 0.95];
    _hKey = _d ctrlCreate ["COMSPEC_RscTextCenter", -1];
    _hKey ctrlSetFont (COMSPEC_ATAK_FontSet select 1);
    _hKey ctrlSetBackgroundColor [1, 1, 1, 0.13];
    _hKey ctrlSetTextColor [0.92, 0.96, 0.93, 1];
    uiNamespace setVariable ["COMSPEC_ATAK_HandHintCtrls", [_hBg, _hIc, _hKey]];
};
// Touche affichée : celle choisie pour « prendre en main » (Réglages > Accès et touches ou menu CBA), sinon la principale.
private _hBind = (["get", "PhoneHold"] call comspec_atak_native_fnc_keybinds) select 0;
if (_hBind isEqualTo []) then { _hBind = (["get", "PhoneMain"] call comspec_atak_native_fnc_keybinds) select 0; };
_hKey ctrlSetText ((["name", _hBind] call comspec_atak_native_fnc_keybinds) call comspec_atak_native_fnc_tr);
if (isNil "cba_keybinding_actions") then { _hKey ctrlSetText (("Ctrl+Maj+U") call comspec_atak_native_fnc_tr); };
private _hShow = !_interactive && {profileNamespace getVariable ["COMSPEC_ATAK_HandHint", true]};
_hKey ctrlSetFontHeight ((_fontS * 0.8) max COMSPEC_ATAK_FontMin);
// Barre d'app resserrée ou absente (mode petit porté, 4.2.2) : pastille à la taille qu'elle a dans une barre normale
// (touche lisible), centrée dans la barre, ou sur le haut de la carte quand la barre est à 0.
private _hh = (_ah max (_font * 1.9)) * 0.58;
private _hIcH = _hh * 0.78;
private _hKw = (ctrlTextWidth _hKey) + _pad * 2;
private _hW = _pad * 3 + _hIcH / _ratio + _hKw;
private _hX = _dx + _dw - _pad * 2 - _hW;
private _hY = [_ay + (_ah - _hh) / 2, _ay + _pad] select (_ah <= 0);
_hBg ctrlSetPosition [_hX, _hY, _hW, _hh];
_hIc ctrlSetPosition [_hX + _pad, _hY + (_hh - _hIcH) / 2, _hIcH / _ratio, _hIcH];
_hKey ctrlSetPosition [_hX + _pad * 2 + _hIcH / _ratio, _hY + _hh * 0.14, _hKw, _hh * 0.72];
{ _x ctrlCommit 0; _x ctrlShow _hShow; _x ctrlEnable false; } forEach [_hBg, _hIc, _hKey];
{ (_d displayCtrl _x) ctrlShow _interactive; } forEach [88517, 88519, 88521, 88522, 88526];
(_d displayCtrl 88522) ctrlShow (_interactive && {_l get "mini"});
// Téléphone porté : la pastille « main + touche » occupe la droite de la barre, le titre s'arrête avant.
if (_hShow) then { _tEnd = _tEnd min (_hX - _pad); _tEnd2 = _tEnd; };
uiNamespace setVariable ["COMSPEC_ATAK_TitleBox", [_tx, _ay, (_tEnd - _tx) max 0, _ah, (_tEnd2 - _tx) max 0]];
[_font] call comspec_atak_native_fnc_titleFit;
(_d displayCtrl 88521) ctrlSetText ((format ["\z\comspec_atak_native\addons\main\data\ui_%1.paa", ["collapse", "expand"] select (_l get "mini")]) call comspec_atak_native_fnc_tr);
// Retour actif dans toute app (sans historique, il ramène à l'accueil) et sur un sous-écran (fn_back).
(_d displayCtrl 88517) ctrlEnable ((count (_s getOrDefault ["history", []])) > 1 || {(_s getOrDefault ["activePage", "LAUNCHER"]) isNotEqualTo "LAUNCHER"});

// Touches physiques de la coque, propres à chaque modèle (4.2.1) : mesurées par analyse d'image sur sa texture
// (tools/src/android_s7_ca.png, tools/render/phone_<modèle>_front.png) : icône ou bouton repéré dans le cadre, bouton
// latéral repéré à la bosse de la silhouette ; zone agrandie à une cible tactile d'au moins 0,045 x 0,07 (touches de
// navigation) ou 0,06 x 0,03 (bouton latéral). [centre x, centre y, largeur, hauteur] en fractions du paysage, dans
// l'ordre retour, accueil, apps récentes, marche/arrêt ; [] : pas de touche sur ce modèle (zone masquée). Le Sonim a
// ses touches dans l'ordre Android d'origine (apps récentes en haut, retour en bas). En portrait la texture est tournée
// d'un quart de tour horaire : (x, y) devient (1 - y, x).
(_l get "phone") params ["_px", "_py", "_pw", "_ph"];
private _hwKeys = (createHashMapFromArray [
    ["s7", [[0.783, 0.406, 0.045, 0.07], [0.785, 0.500, 0.045, 0.075], [0.783, 0.595, 0.045, 0.07], [0.400, 0.301, 0.085, 0.03]]],
    ["iphone", [[0.786, 0.412, 0.045, 0.07], [0.787, 0.500, 0.045, 0.075], [0.786, 0.592, 0.045, 0.07], [0.394, 0.321, 0.069, 0.03]]],
    ["s23", [[0.784, 0.398, 0.045, 0.07], [0.785, 0.500, 0.045, 0.075], [0.784, 0.599, 0.045, 0.07], [0.373, 0.305, 0.069, 0.03]]],
    ["sonim", [[0.811, 0.587, 0.045, 0.07], [0.811, 0.499, 0.045, 0.07], [0.811, 0.410, 0.045, 0.07], [0.461, 0.300, 0.06, 0.03]]],
    ["rugged", [[], [], [], [0.421, 0.368, 0.06, 0.03]]],
    ["tablet", [[], [], [], [0.797, 0.433, 0.03, 0.06]]],
    ["keys", [[], [], [], [0.797, 0.433, 0.03, 0.06]]],
    ["ip17", [[], [], [], [0.385, 0.333, 0.06, 0.03]]]
]) getOrDefault [_l getOrDefault ["model", "s7"], []];
if (_hwKeys isEqualTo []) then { _hwKeys = [[0.783, 0.406, 0.045, 0.07], [0.785, 0.500, 0.045, 0.075], [0.783, 0.595, 0.045, 0.07], [0.400, 0.301, 0.085, 0.03]]; };
{
    private _c = _d displayCtrl ([88544, 88545, 88546, 88547] select _forEachIndex);
    if (_x isEqualTo []) then { _c ctrlShow false; } else {
        _x params ["_fx", "_fy", "_fw", "_fh"];
        if !(_l get "landscape") then { private _t = _fx; _fx = 1 - _fy; _fy = _t; _t = _fw; _fw = _fh; _fh = _t; };
        _c ctrlSetPosition [_px + _pw * (_fx - _fw / 2), _py + _ph * (_fy - _fh / 2), _pw * _fw, _ph * _fh];
        _c ctrlCommit 0;
        _c ctrlShow _interactive;
    };
} forEach _hwKeys;

[88516, _l get "dockRect"] call _set;
[88520, _l get "rail"] call _set;

(_l get "body") params ["_bx", "_byy", "_bww", "_bhh"];
private _isMap = _page isEqualTo "MAP";
private _inspW = [0, _l get "inspW"] select _isMap;
// Les quatre cartes (topo, satellite, hybride, ardoise : fn_mapCtrl) à la même place ; seule celle du fond choisi est montrée.
private _mapC = [_d] call comspec_atak_native_fnc_mapCtrl;
{ [_x, [_bx, _byy, _bww - _inspW, _bhh]] call _set; } forEach [88530, 88532, 88533, 88534, 88535];
// Zone de contenu : la repositionner remet son défilement en haut. On ne la déplace que si sa place change
// (chaque bascule des Réglages appelait layoutApply avant le redessin : la page remontait en haut à chaque clic),
// et le défilement est rendu après un vrai déplacement.
private _cg = _d displayCtrl 88531;
private _cgPos = [_bx, _byy, _bww, _bhh];
private _cgCur = ctrlPosition _cg;
private _cgMoved = (count _cgCur) < 4;
{ if ((abs (_x - (_cgCur param [_forEachIndex, -1]))) > 0.00001) then { _cgMoved = true; }; } forEach _cgPos;
if (_cgMoved) then {
    private _sv = ctrlScrollValues _cg;
    _cg ctrlSetPosition _cgPos;
    _cg ctrlCommit 0;
    if ((_sv select 0) > 0) then { _cg ctrlSetScrollValues [_sv select 0, -1]; };
};
[88540, [_bx + _bww - _inspW, _byy, _inspW, _bhh]] call _set;
[88541, [_bx + _bww - _inspW + _pad, _byy + _pad, (_inspW - 2 * _pad) max 0, (_bhh - 2 * _pad) max 0]] call _set;
// Fond d'écran de l'accueil (réglage profil : athena, ops ou aucun).
private _wall = profileNamespace getVariable ["COMSPEC_ATAK_Wallpaper", "topo"];
private _wallTex = ["path", [_wall, profileNamespace getVariable ["COMSPEC_ATAK_WallBlur", false], _l get "landscape"]] call comspec_atak_native_fnc_wallPath;
private _wc = [88542, [_bx, _byy, _bww, _bhh]] call _set;
_wc ctrlSetText _wallTex; // i18n:brut
// Perf (lot 3) : grandes textures connues seulement à l'usage (coque du téléphone selon le modèle, l'orientation et
// l'heure ; fond d'écran ; carré des icônes) gardées chargées une fois vues, comme les icônes de fn_textureKeep : une
// image minuscule hors écran sur l'écran de mission (display 46). Téléphone rangé, plus aucun contrôle ne les
// référençait : Arma pouvait les décharger, et la sortie suivante ou le retour de la miniature les rechargeait dans
// l'image (à-coup). Fichiers des PBO seulement, une fois chacun, 40 au plus.
private _d46 = findDisplay 46;
if (!isNull _d46) then {
    private _kept = _d46 getVariable "COMSPEC_ATAK_TexKeepMore";
    if (isNil "_kept") then { _kept = createHashMap; _d46 setVariable ["COMSPEC_ATAK_TexKeepMore", _kept]; };
    {
        if (_x isEqualType "" && {(_x select [0, 1]) isEqualTo "\"} && {!(_x in _kept)} && {(count _kept) < 40}) then {
            _kept set [_x, true];
            private _kc = _d46 ctrlCreate ["RscPicture", -1];
            _kc ctrlSetPosition [safeZoneX - 1, safeZoneY - 1, 0.001, 0.001];
            _kc ctrlSetText _x; // i18n:brut (chemins de textures)
            _kc ctrlSetTextColor [1, 1, 1, 0.01];
            _kc ctrlEnable false;
            _kc ctrlCommit 0;
        };
    } forEach [_l get "phoneTexture", _wallTex, "\z\comspec_atak_native\addons\main\data\ui_icon_squircle.paa", "\z\comspec_atak_native\addons\main\data\ui_hand.paa", "\z\comspec_atak_native\addons\main\data\ui_pin.paa"];
};
_wc ctrlShow (_page isEqualTo "LAUNCHER" && {_wallTex isNotEqualTo ""});
{ if (!isNull _x) then { _x ctrlShow (_isMap && {_x isEqualTo _mapC}); }; } forEach ([_d, true] call comspec_atak_native_fnc_mapCtrl);
(_d displayCtrl 88531) ctrlShow !_isMap;
(_d displayCtrl 88540) ctrlShow (_isMap && {_inspW > 0});
// Texte SITUATION : il vit désormais dans le volet défilant de la carte (fn_pageMap, fn_inspectorUpdate).
(_d displayCtrl 88541) ctrlShow false;

// Contrôles d'une liste (listes imbriquées comprises) posés directement sur l'écran du téléphone.
private _collect = {
    private _out = [];
    {
        if (_x isEqualType controlNull) then {
            if (!isNull _x && {isNull (ctrlParentControlsGroup _x)}) then { _out pushBack _x; };
        } else {
            if (_x isEqualType []) then { _out append (_x call _collect); };
        };
    } forEach _this;
    _out
};
if (_dragging) then {
    // Glisser : tuiles du dock / rail, effets d'écran, toasts, volet, écran de verrouillage et alertes décalés comme la
    // coque (UP redessine la page et recrée tout).
    private _ddx = _dx - (_devOld param [0, _dx]);
    private _ddy = _dy - (_devOld param [1, _dy]);
    private _surf = (uiNamespace getVariable ["COMSPEC_ATAK_SurfOverlay", ["", []]]) param [1, []];
    private _sfx = (uiNamespace getVariable ["COMSPEC_ATAK_ScreenFx", ["", []]]) param [1, []];
    private _all = ([
        uiNamespace getVariable ["COMSPEC_ATAK_DockControls", []],
        // Groupe du dock (4.2.1, fn_dockRender) : ses tuiles suivent avec lui.
        [uiNamespace getVariable ["COMSPEC_ATAK_DockGroup", controlNull]],
        uiNamespace getVariable ["COMSPEC_ATAK_DevOverlay", []],
        _surf apply { _x param [1, controlNull] },
        _sfx apply { _x param [1, controlNull] },
        uiNamespace getVariable ["COMSPEC_ATAK_ZeusOv", []],
        uiNamespace getVariable ["COMSPEC_ATAK_ToastControls", []],
        uiNamespace getVariable ["COMSPEC_ATAK_ToastPill", []],
        uiNamespace getVariable ["COMSPEC_ATAK_LockCtrls", []],
        uiNamespace getVariable ["COMSPEC_ATAK_ShadeCtrls", []],
        uiNamespace getVariable ["COMSPEC_ATAK_FullAlertCtrls", []],
        uiNamespace getVariable ["COMSPEC_ATAK_BuzzCtrls", []],
        // Contrôles de l'app posés hors du groupe de contenu (boussole, bandeau de position, barre de données de la
        // carte…) et animation d'allumage : suivent la coque (le filtre ctrlParentControlsGroup écarte le contenu).
        uiNamespace getVariable ["COMSPEC_ATAK_PageControls", []],
        uiNamespace getVariable ["COMSPEC_ATAK_PowerFxCtrls", []]
    ] call _collect);
    _all = _all arrayIntersect _all;
    if ((abs _ddx) > 0.000001 || {(abs _ddy) > 0.000001}) then {
        {
            private _p = ctrlPosition _x;
            _x ctrlSetPosition [(_p select 0) + _ddx, (_p select 1) + _ddy, _p select 2, _p select 3];
            _x ctrlCommit 0;
        } forEach _all;
    };
} else {
    [] call comspec_atak_native_fnc_dockRender;
};
// Câble DL-7 branché (app Extraction) : suit la coque.
[] call comspec_atak_native_fnc_dataOverlay;
// Antenne d'extension vissée sur le port SMA (fn_antenna).
["overlay"] call comspec_atak_native_fnc_antenna;
// Volet rapide : zone cliquable de la barre d'état et poignée (fn_quickSettings).
["handle"] call comspec_atak_native_fnc_quickSettings;
// Animation d'alimentation en cours (fn_powerFx) : aussi après un rendu de page (fn_pageRender appelle sans calques :
// bascule portrait/paysage, mini/plein écran), sinon voile et bouton bloquant restaient à l'ancien cadre.
if (!_dragging) then {
    // Voile, bouton bloquant, icône et texte au nouveau cadre.
    // Le trait blanc (_crt), déjà en train de se refermer, est replacé par l'étape suivante (cadre relu).
    (uiNamespace getVariable ["COMSPEC_ATAK_PowerFxCtrls", []]) params [["_pfB", controlNull], ["_pfD", controlNull], ["_pfI", controlNull], ["_pfT", controlNull], ["_pfC", controlNull]];
    if (!isNull _pfB) then {
        private _pih = _dh * ([0.2, 0.3] select (_l getOrDefault ["landscape", false]));
        {
            _x params ["_c", "_p"];
            if (!isNull _c) then { _c ctrlSetPosition _p; _c ctrlCommit 0; };
        } forEach [
            [_pfB, [_dx, _dy, _dw, _dh]],
            [_pfD, [_dx, _dy, _dw, _dh]],
            [_pfI, [_dx + (_dw - _pih / _ratio) / 2, _dy + _dh * 0.5 - _pih * 0.75, _pih / _ratio, _pih]],
            [_pfT, [_dx, _dy + _dh * 0.5 + _pih * 0.3, _dw, _font * 3]],
            [[_pfC, controlNull] select (!isNull _pfC && {ctrlShown _pfC}), [_dx, _dy, _dw, _dh]]
        ];
    };
};
// Mise en page seule (terminal de bord, taille CBA, antenne, menu ACE, touches) : les calques posés hors de la zone de
// contenu (filtre de nuit, luminosité, fêlures, écran éteint et son bouton bloquant, toasts, verrouillage, volet,
// alertes) restaient à l'ancienne place, en partie hors du téléphone. Ils sont recréés comme après un rendu de page.
if (_overlays && {!_dragging}) then {
    // Perf (lot 3) : ces calques ne sont recréés que si la place de l'écran a vraiment changé. Un réglage qui appelle
    // la mise en page puis le rendu (Réglages : la plupart des bascules) les supprimait et les recréait ici (12 à 150
    // contrôles), puis fn_pageRender les recréait une seconde fois parce qu'ils étaient plus récents que son tampon.
    // Gardés quand : même disposition qu'à leur dernière création ici (cadres, tailles de texte, modèle, mode, thème),
    // aucune création de calques par fn_pageRender entre-temps (tampon COMSPEC_ATAK_OvStamp), calques encore sur cet
    // écran, et aucun contrôle posé sur l'écran depuis (même test que fn_pageRender). Ils sont alors seulement remis à
    // jour, comme le fait fn_pageRender quand il les garde.
    private _ovStamp = uiNamespace getVariable ["COMSPEC_ATAK_OvStamp", 0];
    private _laySig = str [_l get "device", _l get "phone", _l get "status", _l get "appbar", _l get "body", _l get "dockRect", _l get "rail",
        _l get "font", _l get "fontSmall", _l get "landscape", _l getOrDefault ["model", ""], _l getOrDefault ["mode", ""], _l get "texture", _l get "mini",
        _interactive, _th get "name", _th get "accent", _ovStamp];
    private _dev0 = (uiNamespace getVariable ["COMSPEC_ATAK_DevOverlay", []]) param [0, controlNull];
    private _layKeep = (uiNamespace getVariable ["COMSPEC_ATAK_LaySig", ""]) isEqualTo _laySig
        && {_dev0 isEqualType controlNull} && {!isNull _dev0} && {(ctrlParent _dev0) isEqualTo _d}
        && {((allControls _d) findIf { isNull (ctrlParentControlsGroup _x) && {(_x getVariable ["cs_ov", -1]) isNotEqualTo _ovStamp} && {!(_x getVariable ["cs_ovSkip", false])} }) < 0};
    if (_layKeep) then {
        [] call comspec_atak_native_fnc_deviceOverlay;
        uiNamespace setVariable ["COMSPEC_ATAK_OvSeq", uiNamespace getVariable ["COMSPEC_ATAK_CtrlSeq", 0]];
        [] call comspec_atak_native_fnc_notificationsRender;
        ["raise"] call comspec_atak_native_fnc_fx;
        ["téléphone : calques de mise en page gardés", _layT0] call comspec_atak_native_fnc_perfAcc;
    } else {
    private _surf = (uiNamespace getVariable ["COMSPEC_ATAK_SurfOverlay", ["", []]]) param [1, []];
    private _sfx = (uiNamespace getVariable ["COMSPEC_ATAK_ScreenFx", ["", []]]) param [1, []];
    { ctrlDelete _x; } forEach ([
        uiNamespace getVariable ["COMSPEC_ATAK_DevOverlay", []],
        _surf apply { _x param [1, controlNull] },
        _sfx apply { _x param [1, controlNull] },
        uiNamespace getVariable ["COMSPEC_ATAK_ZeusOv", []]
    ] call _collect);
    uiNamespace setVariable ["COMSPEC_ATAK_DevOverlay", []];
    uiNamespace setVariable ["COMSPEC_ATAK_SurfOverlay", ["", []]];
    uiNamespace setVariable ["COMSPEC_ATAK_ScreenFx", ["", []]];
    uiNamespace setVariable ["COMSPEC_ATAK_ZeusOv", []];
    [] call comspec_atak_native_fnc_deviceOverlay;
    uiNamespace setVariable ["COMSPEC_ATAK_OvSeq", uiNamespace getVariable ["COMSPEC_ATAK_CtrlSeq", 0]];
    // Calques tout juste recréés à cette place : tampon et signature posés comme le fait fn_pageRender, pour que le
    // rendu de page qui suit les garde au lieu de les recréer une seconde fois.
    { if (isNull (ctrlParentControlsGroup _x)) then { _x setVariable ["cs_ov", _ovStamp]; }; } forEach (allControls _d);
    uiNamespace setVariable ["COMSPEC_ATAK_OvSig", str [_l get "device", _l get "landscape", _l get "model", _l get "mode", _l get "texture"]];
    uiNamespace setVariable ["COMSPEC_ATAK_ToastSig", []];
    [] call comspec_atak_native_fnc_notificationsRender;
    ["raise"] call comspec_atak_native_fnc_fx;
    uiNamespace setVariable ["COMSPEC_ATAK_LaySig", _laySig];
    };
    // Contrôles de l'app posés hors du groupe de contenu (boussole, bandeau de position, recherche de la carte, palette,
    // Garmin, Plan, JTAC…) : coordonnées absolues, restés à l'ancien cadre. Page redessinée à l'image suivante, sauf si
    // l'appelant l'a déjà redessinée entre-temps (fn_pageSettings, XEH_preInit : mise en page puis rendu).
    [{
        params ["_seq"];
        if (isNull ([] call comspec_atak_native_fnc_display)) exitWith {};
        if ((uiNamespace getVariable ["COMSPEC_ATAK_RenderSeq", 0]) isNotEqualTo _seq) exitWith {};
        private _s2 = uiNamespace getVariable ["COMSPEC_ATAK_State", createHashMap];
        if ((count (_s2 getOrDefault ["drag", []])) > 0) exitWith {};
        [_s2 getOrDefault ["activePage", "LAUNCHER"]] call comspec_atak_native_fnc_pageRender;
    }, [uiNamespace getVariable ["COMSPEC_ATAK_RenderSeq", 0]]] call comspec_atak_native_fnc_nextFrame;
};
["téléphone : disposition", _layT0] call comspec_atak_native_fnc_perfAcc;
true
