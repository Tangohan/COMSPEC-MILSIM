// _texture : écran 3D de la tablette sur le JPC (texture UI, fn_jpcScreen), non interactif comme le HUD.
params ["_display", ["_interactive", true], ["_texture", false]];
disableSerialization;
if (!hasInterface || {isNull _display}) exitWith {};
// Perf (lot 3) : retour de la miniature après un rangement (fn_displayUnload pose COMSPEC_ATAK_HudStaged). L'écran porté
// vient d'être créé par le moteur dans cette image ; sa mise en page, sa page, ses calques, le verrou et la barre d'état
// attendent l'image suivante au lieu de s'ajouter à la même. D'ici là l'écran n'est pas encore « le téléphone »
// (COMSPEC_ATAK_Display reste vide : aucune boucle ne le touche), ses contrôles sont à taille nulle (ui/displays.hpp)
// et ses cartes masquées (fn_layoutApply les remontre) : rien ne s'affiche à moitié. Écran rangé ou rouvert entre-temps
// (fn_close retire l'écran en attente) : la suite est abandonnée.
if (!_interactive && {!_texture} && {uiNamespace getVariable ["COMSPEC_ATAK_HudStaged", false]}) exitWith {
    uiNamespace setVariable ["COMSPEC_ATAK_HudStaged", false];
    uiNamespace setVariable ["COMSPEC_ATAK_HudPending", _display];
    { (_display displayCtrl _x) ctrlShow false; } forEach [88530, 88532, 88533, 88534, 88535];
    [{
        params ["_display"];
        if (isNull _display || {(uiNamespace getVariable ["COMSPEC_ATAK_HudPending", displayNull]) isNotEqualTo _display}) exitWith {};
        uiNamespace setVariable ["COMSPEC_ATAK_HudPending", displayNull];
        private _pl = diag_tickTime;
        [_display, false] call comspec_atak_native_fnc_displayLoad;
        ["téléphone : retour de la miniature (mise en page et page)", _pl] call comspec_atak_native_fnc_perfAcc;
    }, [_display]] call comspec_atak_native_fnc_nextFrame;
};
uiNamespace setVariable ["COMSPEC_ATAK_HudPending", displayNull];
private _loadT0 = diag_tickTime;
private _state = uiNamespace getVariable ["COMSPEC_ATAK_State", createHashMap];
_state set ["display", _display];
_state set ["interactive", _interactive];
_state set ["texture", _texture];
_state set ["history", []];
_state set ["pageSig", []];
_state set ["pageSigPage", ""];
_state set ["mapCentered", false];
_state set ["drag", []];
_state set ["pageDrawn", ""];
uiNamespace setVariable ["COMSPEC_ATAK_Display", _display];
// Proportions d'un carré (hauteur / largeur en unités d'interface) : écran du joueur, ou texture 1024 x 576 du JPC.
uiNamespace setVariable ["COMSPEC_ATAK_Ratio", [pixelH / pixelW, 1024 / (missionNamespace getVariable ["COMSPEC_ATAK_JpcTexH", 576])] select _texture];
uiNamespace setVariable ["COMSPEC_ATAK_PageControls", []];
uiNamespace setVariable ["COMSPEC_ATAK_DockControls", []];
uiNamespace setVariable ["COMSPEC_ATAK_ToastControls", []];
uiNamespace setVariable ["COMSPEC_ATAK_BadgeSig", []];
// Calques Android (fn_lockScreen, fn_quickSettings, fn_toast) : leurs contrôles sont morts avec l'ancien display.
uiNamespace setVariable ["COMSPEC_ATAK_LockUp", false];
// Clavier du code (fn_phonePad) : ses contrôles aussi. Téléphone à afficher choisi par fn_interactToggle (fn_phoneOwn) ;
// sinon celui déjà affiché est gardé quand l'écran est recréé ; porté, c'est toujours le mien.
uiNamespace setVariable ["COMSPEC_ATAK_PadUp", false];
uiNamespace setVariable ["COMSPEC_ATAK_PadCtrls", []];
private _phoneNext = uiNamespace getVariable ["COMSPEC_ATAK_PhoneNext", ""];
uiNamespace setVariable ["COMSPEC_ATAK_PhoneNext", ""];
if (_phoneNext isNotEqualTo "") then { missionNamespace setVariable ["COMSPEC_ATAK_PhoneActive", _phoneNext]; };
if (!_interactive) then { missionNamespace setVariable ["COMSPEC_ATAK_PhoneActive", ""]; };
uiNamespace setVariable ["COMSPEC_ATAK_LockCtrls", []];
uiNamespace setVariable ["COMSPEC_ATAK_ShadeOpen", false];
uiNamespace setVariable ["COMSPEC_ATAK_ShadeCtrls", []];
uiNamespace setVariable ["COMSPEC_ATAK_ShadeHandle", []];
uiNamespace setVariable ["COMSPEC_ATAK_ToastPill", []];
// Mode disposition (fn_phoneDrag) : terminé quand le téléphone se referme.
uiNamespace setVariable ["COMSPEC_ATAK_Arrange", false];
uiNamespace setVariable ["COMSPEC_ATAK_ArrangeCtrls", []];
// Écran 3D du JPC : une carte ne se dessine pas dans une texture UI, vue aérienne à la place (fn_jpcMap).
if (_texture) then { ["init", _display] call comspec_atak_native_fnc_jpcMap; };
// Textes fixes de l'écran (ui/displays.hpp) dans la langue du téléphone (fn_tr ; sans effet sans dictionnaire chargé).
if ((missionNamespace getVariable ["COMSPEC_ATAK_I18nN", 0]) > 0) then {
    { if (ctrlType _x in [0, 1, 16]) then { private _t = ctrlText _x; if (_t isNotEqualTo "") then { _x ctrlSetText (_t call comspec_atak_native_fnc_tr); }; }; } forEach (allControls _display); // i18n:brut
    // Infobulles fixes (flèche Retour, Centrer la carte sur moi…) : relues dans la config, aucune commande ne les lit sur le contrôle.
    if (_interactive) then {
        {
            private _tip = getText (_x >> "tooltip");
            private _idc = getNumber (_x >> "idc");
            if (_tip isNotEqualTo "" && {_idc > 0}) then { (_display displayCtrl _idc) ctrlSetTooltip (_tip call comspec_atak_native_fnc_tr); };
        } forEach ("true" configClasses (configFile >> "COMSPEC_RscDisplayATAK" >> "controls")); // i18n:brut
    };
};

// Les raccourcis CBA ne passent pas quand le téléphone est en main : on reprend ici les touches « porter » et « interagir ».
if (_interactive) then {
    _display displayAddEventHandler ["KeyDown", {
        params ["", "_key", "_shift", "_ctrl"];
        // Réglages > Accès et touches : nouvelle touche attendue pour un raccourci (fn_keybinds), prise avant tout le reste.
        if (["key", _this] call comspec_atak_native_fnc_keybinds) exitWith { true };
        // Suppr : efface le marqueur pointé (ou sélectionné), sauf pendant la saisie d'un texte.
        if (_key isEqualTo 0xD3 && {(ctrlType (focusedCtrl (_this select 0))) isNotEqualTo 2}) exitWith {
            private _s = uiNamespace getVariable ["COMSPEC_ATAK_State", createHashMap];
            if ((_s getOrDefault ["activePage", ""]) isNotEqualTo "MAP") exitWith { false };
            private _map = [_this select 0] call comspec_atak_native_fnc_mapCtrl;
            private _m = [_map, getMousePosition] call comspec_atak_native_fnc_markerAt;
            if (_m isEqualTo "") then { _m = _s getOrDefault ["selectedMarker", ""]; };
            if (_m isEqualTo "") exitWith { false };
            [_m] call comspec_atak_native_fnc_markerDelete;
            true
        };
        // Mêmes touches que les raccourcis CBA (y compris si le joueur les a changées).
        params ["", "", "", "", "_alt"];
        private _hit = {
            params ["_action", "_default"];
            private _kb = ["COMSPEC ATAK", _action] call CBA_fnc_getKeybind;
            private _bind = if (isNil "_kb") then { _default } else { _kb select 5 };
            _bind params [["_k", -1], ["_mods", [false, false, false]]];
            _k > 0 && {_k isEqualTo _key} && {_mods isEqualTo [_shift, _ctrl, _alt]}
        };
        if (["PhoneHold", [0x16, [true, true, false]]] call _hit) exitWith {
            [{ [] call comspec_atak_native_fnc_interactToggle; }] call comspec_atak_native_fnc_nextFrame;
            true
        };
        if (["PhoneZoomIn", [0xC9, [false, true, false]]] call _hit) exitWith { [0.7] call comspec_atak_native_fnc_mapZoom; true };
        if (["PhoneZoomOut", [0xD1, [false, true, false]]] call _hit) exitWith { [1 / 0.7] call comspec_atak_native_fnc_mapZoom; true };
        if (["PhoneCarry", [0x16, [false, true, false]]] call _hit) exitWith {
            [{ [] call comspec_atak_native_fnc_hudToggle; }] call comspec_atak_native_fnc_nextFrame;
            true
        };
        // Carte en main : touches 1 à 9 puis 0 = les outils numérotés du menu OUTILS (fn_mapToolMenu « key »), Maj + chiffre
        // = le second niveau (« key2 »), hors saisie. Échap ferme le menu OUTILS, sinon quitte l'outil actif (« esc »).
        if (_key >= 0x02 && {_key <= 0x0B} && {!_shift} && {!_ctrl} && {!_alt} && {(ctrlType (focusedCtrl (_this select 0))) isNotEqualTo 2}
            && {["key", _key - 1] call comspec_atak_native_fnc_mapToolMenu}) exitWith { true };
        if (_key >= 0x02 && {_key <= 0x0B} && {_shift} && {!_ctrl} && {!_alt} && {(ctrlType (focusedCtrl (_this select 0))) isNotEqualTo 2}
            && {["key2", _key - 1] call comspec_atak_native_fnc_mapToolMenu}) exitWith { true };
        if (_key isEqualTo 0x01 && {!_shift} && {!_ctrl} && {!_alt} && {["esc"] call comspec_atak_native_fnc_mapToolMenu}) exitWith { true };
        // Touches d'autres mods (alternat radio TFAR / ACRE2…) : leurs raccourcis CBA ne passent pas sans ce relais (fn_keyPass).
        if (["down", _this] call comspec_atak_native_fnc_keyPass) exitWith { true };
        // Saisie dans un champ du téléphone (« a », « e »… faisaient pencher le personnage) : touche gardée (fn_keyBlock).
        _this call comspec_atak_native_fnc_keyBlock
    }];
    // Alternat relâché : fin d'émission radio (fn_keyPass).
    ["reset"] call comspec_atak_native_fnc_keyPass;
    _display displayAddEventHandler ["KeyUp", { ["up", _this] call comspec_atak_native_fnc_keyPass }];
    // Même garde sur le display de mission, si la touche y passe quand même (posée une fois par partie).
    private _d46 = findDisplay 46;
    if (!isNull _d46 && {(_d46 getVariable ["COMSPEC_KeyBlockEh", -1]) < 0}) then {
        _d46 setVariable ["COMSPEC_KeyBlockEh", _d46 displayAddEventHandler ["KeyDown", { _this call comspec_atak_native_fnc_keyBlock }]];
    };
    // Interaction avec la miniature (fn_miniInteract) : bordure à l'accent autour du téléphone (posée et déplacée avec le
    // cadre par fn_layoutApply, détruite avec le display), clic hors du téléphone = retour au jeu (la miniature reste).
    // Interaction notée alors que le téléphone s'ouvre en grand (état resté d'une ouverture ratée) : terminée ici, sinon
    // la bordure entourait tout l'écran et un clic à côté refermait le grand (2.9.41).
    if ((uiNamespace getVariable ["COMSPEC_ATAK_MiniPrevMode", ""]) isNotEqualTo "" && {!(([] call comspec_atak_native_fnc_layoutGet) getOrDefault ["mini", true])}) then {
        ["WARNING", "ATAK", "Interaction miniature restée notée à l'ouverture en grand : terminée (pas de bordure)"] call comspec_atak_native_fnc_log;
        uiNamespace setVariable ["COMSPEC_ATAK_MiniPrevMode", ""];
    };
    if ((uiNamespace getVariable ["COMSPEC_ATAK_MiniPrevMode", ""]) isNotEqualTo "") then {
        _display displayAddEventHandler ["MouseButtonDown", {
            params ["", "_button", "_mx", "_my"];
            if ((uiNamespace getVariable ["COMSPEC_ATAK_MiniPrevMode", ""]) isEqualTo "") exitWith { false };
            private _v = ([] call comspec_atak_native_fnc_layoutGet) getOrDefault ["visible", []];
            // Écran agrandi de 15 % : la coque autour de l'écran (glisser le téléphone) compte comme « sur le téléphone ».
            if ((count _v) < 4) exitWith { false };
            _v params ["_vx", "_vy", "_vw", "_vh"];
            if (_mx < (_vx - _vw * 0.15) || {_mx > (_vx + _vw * 1.15)} || {_my < (_vy - _vh * 0.15)} || {_my > (_vy + _vh * 1.15)}) then {
                [{ [] call comspec_atak_native_fnc_miniInteract; }] call comspec_atak_native_fnc_nextFrame;
            };
            false
        }];
    };
    _display displayAddEventHandler ["MouseButtonDown", { params ["", "_button"]; ["DOWN", _button] call comspec_atak_native_fnc_phoneDrag; }];
    _display displayAddEventHandler ["MouseMoving", { ["MOVE"] call comspec_atak_native_fnc_phoneDrag; }];
    _display displayAddEventHandler ["MouseButtonUp", { ["UP"] call comspec_atak_native_fnc_phoneDrag; }];
    // Appui sur l'écran (fn_fx « tap ») : onde, clic doux, vibration légère. Pas après un glissé (carte, curseur) :
    // la position du bouton enfoncé est gardée, au-delà de quelques pixels le relâchement n'est pas un appui.
    _display displayAddEventHandler ["MouseButtonDown", {
        params ["", "_button", "_mx", "_my"];
        if (_button isEqualTo 0) then { uiNamespace setVariable ["COMSPEC_ATAK_TapDown", [_mx, _my, diag_tickTime]]; };
        // Le bouton enfoncé prend le focus, et sa zone de contenu passe devant les calques du verre (reflet, coins,
        // fêlures) jusqu'au relâchement : focus rendu avant le dessin de l'image (fn_overlayFront, appui en cours), par
        // un EachFrame à usage unique (la file de l'image suivante attendait une image de plus) ; essayé 3 images au plus.
        if (uiNamespace getVariable ["COMSPEC_ATAK_DevFront", false]) then {
            addMissionEventHandler ["EachFrame", {
                if (([true] call comspec_atak_native_fnc_overlayFront) || {diag_frameNo > (_thisArgs select 0)}) then {
                    removeMissionEventHandler ["EachFrame", _thisEventHandler];
                };
            }, [diag_frameNo + 3]];
        };
        false
    }];
    _display displayAddEventHandler ["MouseButtonUp", {
        params ["", "_button", "_mx", "_my"];
        if (_button isNotEqualTo 0) exitWith { false };
        (uiNamespace getVariable ["COMSPEC_ATAK_TapDown", [_mx, _my, -10]]) params ["_ix", "_iy", "_it"];
        private _moved = (diag_tickTime - _it) < 2 && {((abs (_mx - _ix)) / pixelW) + ((abs (_my - _iy)) / pixelH) > 12};
        if (!_moved) then {
            ["tap", [_mx, _my]] call comspec_atak_native_fnc_fx;
            // Mains en sang : empreinte de doigt à l'endroit touché (fn_screenDirt « tap »).
            if ((missionNamespace getVariable ["COMSPEC_ATAK_HandsBlood", 0]) > 0.08) then { ["tap", [_mx, _my]] call comspec_atak_native_fnc_screenDirt; };
        };
        // Volet rapide ou écran de verrouillage affiché : ils repassent devant l'app cliquée.
        if ((uiNamespace getVariable ["COMSPEC_ATAK_LockUp", false]) || {uiNamespace getVariable ["COMSPEC_ATAK_ShadeOpen", false]}) then {
            [{ [] call comspec_atak_native_fnc_overlayFront; }] call comspec_atak_native_fnc_nextFrame;
        };
        false
    }];
    // Après un clic dans une app : effets d'écran (fêlures, filtre de nuit) remis devant (fn_overlayFront).
    _display displayAddEventHandler ["MouseButtonUp", {
        if (uiNamespace getVariable ["COMSPEC_ATAK_DevFront", false]) then { [{ [] call comspec_atak_native_fnc_overlayFront; }] call comspec_atak_native_fnc_nextFrame; };
        false
    }];
    // Pilote aux commandes d'un aéronef : avertissement discret, vol stationnaire automatique en hélicoptère (fn_vehicleKeys).
    ["open"] call comspec_atak_native_fnc_vehicleKeys;
};

[] call comspec_atak_native_fnc_schedulerStart;
// HUD des autres mods (F-PANO / ECOTI...) masqué sous le téléphone tant qu'il est affiché (fn_foreignHud).
["start"] call comspec_atak_native_fnc_foreignHud;
// Dernière page relue par le garde-fou (fn_deviceGuard) : jamais une page caméra ni une page en quarantaine.
private _page = ["restorePage"] call comspec_atak_native_fnc_deviceGuard;
// Mode pilote choisi « à l'ouverture » : à bord, le téléphone s'ouvre sur l'écran pilote (fn_pilotMode).
if (["wantView"] call comspec_atak_native_fnc_pilotMode) then { _page = "PILOT"; };
// Première sortie en main de la mission, jeu pas encore relié à un compte Athena (service Athena « Oui ») :
// le téléphone s'ouvre sur l'app Athena, onglet COMPTE, avec un code déjà demandé, à saisir sur le site (/lier).
// Réglage CBA « Proposer la liaison Athena à la sortie du téléphone » (comspec_atak_native_link_offer) pour s'en passer.
// Rien en mode local (service « Non », comspec_atak_native_local_only) ni quand BattlEye bloque la DLL.
if (_interactive && {missionNamespace getVariable ["comspec_atak_native_link_offer", true]} && {!(missionNamespace getVariable ["COMSPEC_ATAK_LinkOffered", false])}) then {
    missionNamespace setVariable ["COMSPEC_ATAK_LinkOffered", true];
    private _st = [] call comspec_atak_native_fnc_athenaStatus;
    if (!(_st get "logged") && {(_st get "key") in ["disconnected", "unlinked", "code", "error"]}) then {
        _page = "ATHENA";
        uiNamespace setVariable ["COMSPEC_ATAK_AthenaTab", "account"];
        private _ls = (uiNamespace getVariable ["COMSPEC_ATAK_AthenaLink", [""]]) param [0, ""];
        if !(_ls in ["asking", "pending"]) then { ["start"] call comspec_atak_native_fnc_athenaLink; };
        ["INFO", "ATHENA", "Première sortie du téléphone sans compte Athena : app Athena ouverte avec un code"] call comspec_atak_native_fnc_log;
    };
};
private _guardT0 = diag_tickTime;
[_page] call comspec_atak_native_fnc_navigate;
// Mesure des performances (fn_perfLog) : étapes de l'ouverture.
private _perfLog = missionNamespace getVariable ["COMSPEC_ATAK_PerfLog", false];
if (_perfLog) then { ["phase", [format ["première page %1", _page], _guardT0]] call comspec_atak_native_fnc_perfLog; };
// Dessin d'arrivée chronométré ; trop long deux fois : page en quarantaine (fn_deviceGuard).
["opened", [_page, _guardT0]] call comspec_atak_native_fnc_deviceGuard;
// Écran de verrouillage : première sortie de la mission, après une minute rangé ou un redémarrage (fn_lockScreen).
// Avant fn_statusUpdate, qui note l'heure du dernier affichage.
private _perfS = diag_tickTime;
["check"] call comspec_atak_native_fnc_lockScreen;
[] call comspec_atak_native_fnc_statusUpdate;
if (_perfLog) then { ["phase", ["écran de verrouillage et barre d'état", _perfS]] call comspec_atak_native_fnc_perfLog; };
// Mesures permanentes (fn_perfAcc, RPT) : les étapes de l'ouverture, pour savoir laquelle pèse.
["téléphone : verrou et barre d'état (ouverture)", _perfS] call comspec_atak_native_fnc_perfAcc;
["téléphone : ouverture (scripts de l'écran)", _loadT0] call comspec_atak_native_fnc_perfAcc;

["INFO", "UI", format ["display_created (%1)", [["HUD", "écran JPC"] select _texture, "en main"] select _interactive]] call comspec_atak_native_fnc_log;
