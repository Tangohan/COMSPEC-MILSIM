/*
    Fond de carte VUE PREDATOR (fn_mapStyle "PREDATOR") : la carte du téléphone devient une vue aérienne du terrain, prise par une caméra
    de scène à la verticale, nord en haut, rendue dans une texture (comme les satellites du TOC, fn_tocSat / fn_tocRtt) et posée
    sous une carte entièrement transparente (COMSPEC_RscMapAtakPred, 88535) : les symboles, marqueurs, tracés et outils de l'ATAK
    restent dessinés par fn_mapOnDraw par-dessus. Aucun drone ni source particulière : c'est une vue satellite de la carte.
    La caméra suit la carte à chaque image : centre de la carte = position de la caméra, demi-largeur visible de la carte (lue sur le
    contrôle) = demi-largeur au sol de l'image, d'où l'altitude (fn_tocSat "altFov") ; au-delà de 1,8 km de demi-largeur l'image est
    masquée (ordre de zoom trop large : la caméra devrait monter trop haut pour que le terrain soit dessiné).
    Filtre : celui de la vue Predator plein écran (uiNamespace COMSPEC_ATAK_Pred, "mode" : 0 gris, 1 thermique blanc chaud, 2 thermique
    noir chaud, 3 vision nocturne), appliqué par setPiPEffect sur la texture ; le gris est une correction de couleurs.
    Habillage dessiné sur la carte (drawLine, drawIcon) : coins et réticule, nom du filtre, grille du centre, coordonnées du curseur,
    échelle, cap ; carrés bleus sur les alliés visibles, carrés rouges sur les cibles marquées (fn_lockAction, COMSPEC_ATAK_Locks).
      ["draw", [carte]]    à chaque image, appelé par fn_mapOnDraw quand le fond est PREDATOR ; crée la caméra au premier appel ;
      ["filter", n]        filtre 0 à 3 (sans n : le suivant) ; renvoie le filtre ;
      ["stop"]             arrête la caméra et masque l'image (appelé seul quand la carte n'est plus dessinée, 0,6 s).
    État : uiNamespace COMSPEC_ATAK_MapPred (cam, rt, pic, lastDraw, ...).
*/
params [["_act", "draw"], ["_arg", []]];
if (!hasInterface) exitWith { false };
private _st = uiNamespace getVariable ["COMSPEC_ATAK_MapPred", createHashMap];
uiNamespace setVariable ["COMSPEC_ATAK_MapPred", _st];
private _pst = uiNamespace getVariable ["COMSPEC_ATAK_Pred", createHashMap];
uiNamespace setVariable ["COMSPEC_ATAK_Pred", _pst];
private _names = ["GRIS", "THERMIQUE BLANC", "THERMIQUE NOIR", "VISION NOCTURNE"];
// Effets de l'image (fn_tocSat : 2 thermique blanc chaud, 7 noir chaud, 1 vision nocturne, 3 correction de couleurs : gris contrasté).
private _pips = [[3, 1, 1.35, 1, 0.04, [0, 0, 0, 0], [1, 1, 1, 1], [0.299, 0.587, 0.114, 0]], [2], [7], [1]];
private _colors = [[0.92, 0.95, 0.93, 0.9], [1, 1, 1, 0.9], [1, 1, 1, 0.9], [0.49, 1, 0.54, 0.9]];
private _mode = {
    private _m = _pst getOrDefault ["mode", -1];
    if !(_m isEqualType 0) then { _m = -1; };
    if (_m < 0) then { _m = [0, 1] select (sunOrMoon < 0.3); _pst set ["mode", _m]; };
    _m min 3
};

switch (_act) do {
    case "filter": {
        private _m = if (_arg isEqualType 0 && {_arg >= 0}) then { _arg min 3 } else { ((call _mode) + 1) mod 4 };
        _pst set ["mode", _m];
        _m
    };
    case "stop": {
        private _cam = _st getOrDefault ["cam", objNull];
        if (!isNull _cam) then { ["close", [_cam, _st getOrDefault ["rt", ""]]] call comspec_atak_native_fnc_tocRtt; };
        _st set ["cam", objNull];
        _st set ["rt", ""];
        _st set ["tex", ""];
        _st set ["applied", -1];
        private _pic = _st getOrDefault ["pic", controlNull];
        if (!isNull _pic) then { _pic ctrlShow false; };
        private _pfh = _st getOrDefault ["pfh", -1];
        if (_pfh >= 0) then { [_pfh] call CBA_fnc_removePerFrameHandler; };
        _st set ["pfh", -1];
        true
    };
    case "draw": {
        _arg params [["_map", controlNull]];
        if (isNull _map || {(ctrlIDC _map) isNotEqualTo 88535}) exitWith { false };
        private _pic = (ctrlParent _map) displayCtrl 88536;
        if (isNull _pic) exitWith { false };
        _st set ["lastDraw", diag_tickTime];
        _st set ["pic", _pic];
        // Veille : la carte n'est plus dessinée (autre page, autre fond, téléphone rangé) : caméra arrêtée et image masquée.
        if ((_st getOrDefault ["pfh", -1]) < 0) then {
            _st set ["pfh", [{
                private _s = uiNamespace getVariable ["COMSPEC_ATAK_MapPred", createHashMap];
                if (diag_tickTime - (_s getOrDefault ["lastDraw", 0]) > 0.6) then { ["stop"] call comspec_atak_native_fnc_mapPredator; };
            }, 0.3] call CBA_fnc_addPerFrameHandler];
        };
        (ctrlPosition _map) params ["_x0", "_y0", "_w0", "_h0"];
        if (_w0 <= 0 || {_h0 <= 0}) exitWith { false };
        // Fenêtre visible de la carte, en mètres : centre et demi-largeur (le contrôle est la seule source, zoom et glissement compris).
        private _cp = _map ctrlMapScreenToWorld [_x0 + _w0 / 2, _y0 + _h0 / 2];
        private _hw = ((_map ctrlMapScreenToWorld [_x0 + _w0, _y0 + _h0 / 2]) select 0) - ((_map ctrlMapScreenToWorld [_x0, _y0 + _h0 / 2]) select 0);
        _hw = _hw / 2;
        if (_hw < 1) exitWith { false };
        private _hh = (((_map ctrlMapScreenToWorld [_x0 + _w0 / 2, _y0]) select 1) - ((_map ctrlMapScreenToWorld [_x0 + _w0 / 2, _y0 + _h0]) select 1)) / 2;
        private _wide = _hw > 1800;
        private _m = call _mode;
        private _cam = _st getOrDefault ["cam", objNull];
        if (_wide) then {
            // Zoom trop large : plus d'image (et plus de rendu), la carte reste transparente sur fond sombre.
            if (!isNull _cam) then {
                ["close", [_cam, _st getOrDefault ["rt", ""]]] call comspec_atak_native_fnc_tocRtt;
                _st set ["cam", objNull];
                _st set ["rt", ""];
                _st set ["applied", -1];
            };
            if ((_st getOrDefault ["tex", ""]) isNotEqualTo "wide") then {
                _st set ["tex", "wide"];
                _pic ctrlSetText "#(rgb,8,8,3)color(0.03,0.04,0.035,1)";
            };
            _pic ctrlSetPosition [_x0, _y0, _w0, _h0]; _pic ctrlCommit 0; _pic ctrlShow true;
        } else {
            private _aspect = (_w0 / pixelW) / (_h0 / pixelH);
            private _gz = (getTerrainHeightASL [_cp select 0, _cp select 1]) max 0;
            (["altFov", _hw] call comspec_atak_native_fnc_tocSat) params ["_alt", "_fov"];
            if (isNull _cam) then {
                ["check", "SATELLITE"] call comspec_atak_native_fnc_pipCheck;
                private _n = ((_st getOrDefault ["ring", -1]) + 1) mod 3;
                _st set ["ring", _n];
                // Cible de rendu neuve à chaque création (anneau de trois noms, sans tiret bas ni chiffre : voir fn_droneAction).
                private _rt = format ["comspecmappred%1", ["a", "b", "c"] select _n];
                _cam = "camera" camCreate [_cp select 0, _cp select 1, _gz + _alt];
                _cam setPosASL [_cp select 0, _cp select 1, _gz + _alt];
                _cam setVectorDirAndUp [[0, 0, -1], [0, 1, 0]];
                _cam camSetFov _fov;
                _cam camCommit 0;
                ["open", [_cam, _rt]] call comspec_atak_native_fnc_tocRtt;
                _st set ["cam", _cam];
                _st set ["rt", _rt];
                _st set ["tex", ""];
                _st set ["applied", -1];
                ["INFO", "CAMERA", format ["VUE PREDATOR (carte) : caméra aérienne créée (%1)", _rt]] call comspec_atak_native_fnc_log;
            };
            _cam setPosASL [_cp select 0, _cp select 1, _gz + _alt];
            _cam setVectorDirAndUp [[0, 0, -1], [0, 1, 0]];
            _cam camSetFov _fov;
            _cam camCommit 0;
            private _rt = _st get "rt";
            private _tex = format ["#(argb,1024,512,1)r2t(%1,%2)", _rt, _aspect toFixed 4];
            if ((_st getOrDefault ["tex", ""]) isNotEqualTo _tex) then {
                _st set ["tex", _tex];
                _pic ctrlSetText _tex;
            };
            _pic ctrlSetPosition [_x0, _y0, _w0, _h0]; _pic ctrlCommit 0; _pic ctrlShow true;
            if ((_st getOrDefault ["applied", -1]) isNotEqualTo _m) then {
                _st set ["applied", _m];
                _rt setPiPEffect (_pips select _m);
            };
        };

        // ---- Habillage et carrés, dessinés sur la carte (symboles de l'ATAK par-dessus, ordre de dessin de fn_mapOnDraw) ----
        private _col = _colors select _m;
        private _at = { params ["_fx", "_fy"]; _map ctrlMapScreenToWorld [_x0 + _fx * _w0, _y0 + _fy * _h0] };
        private _line = { params ["_a", "_b", ["_c", _col]]; _map drawLine [_a, _b, _c]; };
        private _txt = {
            params ["_fx", "_fy", "_t", "_al", ["_c", _col]];
            _map drawIcon ["#(rgb,1,1,1)color(0,0,0,0)", _c, [_fx, _fy] call _at, 0, 0, 0, _t call comspec_atak_native_fnc_tr, 2, 0.035, "EtelkaMonospacePro", _al];
        };
        // Coins de cadrage et réticule.
        {
            _x params ["_fx", "_fy", "_sx", "_sy"];
            [[_fx, _fy] call _at, [_fx + _sx * 0.04, _fy] call _at] call _line;
            [[_fx, _fy] call _at, [_fx, _fy + _sy * 0.07] call _at] call _line;
        } forEach [[0.03, 0.05, 1, 1], [0.97, 0.05, -1, 1], [0.03, 0.95, 1, -1], [0.97, 0.95, -1, -1]];
        {
            [[_x select 0, _x select 1] call _at, [_x select 2, _x select 3] call _at] call _line;
        } forEach [[0.47, 0.5, 0.49, 0.5], [0.51, 0.5, 0.53, 0.5], [0.5, 0.45, 0.5, 0.47], [0.5, 0.53, 0.5, 0.55]];
        // Incrustations : filtre, grille du centre, coordonnées du curseur, échelle et cap.
        [0.045, 0.085, format ["PREDATOR · %1 · SATELLITE", _names select _m], "left"] call _txt;
        [0.955, 0.085, format ["GRILLE %1", [_cp, 8] call comspec_atak_native_fnc_gridRef], "right"] call _txt;
        private _mp = getMousePosition;
        if (((_mp select 0) > _x0) && {(_mp select 0) < (_x0 + _w0)} && {(_mp select 1) > _y0} && {(_mp select 1) < (_y0 + _h0)}) then {
            [0.045, 0.93, format ["CUR %1", [_map ctrlMapScreenToWorld _mp, 8] call comspec_atak_native_fnc_gridRef], "left"] call _txt;
        };
        (["bar", _hw * 2] call comspec_atak_native_fnc_tocSat) params ["_barM", "_barF"];
        [0.955, 0.93, format ["%1 m · CAP %2°", _barM, [round (getDir player) mod 360, 3] call CBA_fnc_formatNumber], "right"] call _txt;
        [[0.955 - _barF, 0.905] call _at, [0.955, 0.905] call _at] call _line;
        if (_wide) then {
            [0.5, 0.5, "ZOOM TROP LARGE : rapprochez la carte pour revoir le terrain", "center", [0.95, 0.72, 0.2, 1]] call _txt;
        };

        // Carrés : taille fixe à l'écran (mètres par pixel de la carte). Bleus : alliés ; rouges : cibles marquées suivies.
        private _mpp = 2 * _hw * pixelW / _w0;
        private _sq = {
            params ["_p", "_px", "_c"];
            private _r = _px * _mpp;
            private _a = [(_p select 0) - _r, (_p select 1) - _r];
            private _b = [(_p select 0) + _r, (_p select 1) - _r];
            private _cc = [(_p select 0) + _r, (_p select 1) + _r];
            private _d = [(_p select 0) - _r, (_p select 1) + _r];
            _map drawLine [_a, _b, _c]; _map drawLine [_b, _cc, _c]; _map drawLine [_cc, _d, _c]; _map drawLine [_d, _a, _c];
        };
        if (diag_tickTime >= (_st getOrDefault ["nextAlly", 0])) then {
            _st set ["nextAlly", diag_tickTime + 0.25];
            private _me = side group player;
            private _list = [];
            {
                private _o = vehicle _x;
                if (alive _x && {_o isNotEqualTo (vehicle player)} && {!(_o in _list)} && {(side group _x) isNotEqualTo civilian} && {((side group _x) getFriend _me) >= 0.6}
                    && {(abs (((getPosWorld _o) select 0) - (_cp select 0))) < _hw} && {(abs (((getPosWorld _o) select 1) - (_cp select 1))) < _hh}) then { _list pushBack _o; };
            } forEach allUnits;
            _st set ["allies", _list select [0, 60]];
        };
        { if (!isNull _x && {alive _x}) then { [getPosWorldVisual _x, 8, [0.25, 0.6, 1, 0.95]] call _sq; }; } forEach (_st getOrDefault ["allies", []]);
        {
            if ((_y getOrDefault ["state", ""]) isEqualTo "TRACK") then {
                private _o = _y getOrDefault ["obj", objNull];
                private _p = if (!isNull _o && {alive _o}) then { getPosWorldVisual _o } else { _y getOrDefault ["pos", []] };
                if ((count _p) >= 2) then {
                    [_p, 11, [0.95, 0.25, 0.2, 0.95]] call _sq;
                    _map drawIcon ["#(rgb,1,1,1)color(0,0,0,0)", [0.95, 0.25, 0.2, 1], [(_p select 0), (_p select 1) + 12 * _mpp], 0, 0, 0, format ["LOCK_%1", [_y getOrDefault ["num", 0], 3] call CBA_fnc_formatNumber], 2, 0.03, "EtelkaMonospacePro", "center"];
                };
            };
        } forEach (missionNamespace getVariable ["COMSPEC_ATAK_Locks", createHashMap]);
        true
    };
    default { false };
};
