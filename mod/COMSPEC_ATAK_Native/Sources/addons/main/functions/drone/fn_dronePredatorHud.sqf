/*
    Habillage de la vue Predator (fn_dronePredator) : cadre HUD, incrustations et dégradation de l'image selon la liaison.
    Contrôles créés dans l'affichage RscTitles COMSPEC_RscTitlePredator (aucune image : barres, textes, neige procédurale).
      ["frame"]   appelé à chaque image par fn_dronePredator : crée les contrôles au premier passage, puis
                  - quatre coins, réticule, incrustations (nom du drone, mode de vision, zoom, cap et site, altitude, point visé,
                    liaison et flux vidéo, fn_droneOsd "FEED" et fn_videoLink "osd") ;
                  - dégradation d'image : qualité de la liaison du drone (["link"] de fn_droneAction, q de 0 à 1) et palier du flux
                    adaptatif (fn_videoLink "adapt", 1080p à image par image, 0 = perdu). deg = 0 (image nette) à 1 :
                    grain de film et flou de scène (post-traitements), macroblocs gris et bandes déchirées par salves
                    (pixellisation), puis neige « SIGNAL PERDU » sur fond gris quand la liaison tombe (deg = 1).
    Valeurs lues par les autres modules dans COMSPEC_ATAK_Pred : ok (liaison), q, tier, deg, blank (neige affichée : cadres masqués).
*/
params [["_act", "frame"], ["_arg", []]];
disableSerialization;
private _st = uiNamespace getVariable ["COMSPEC_ATAK_Pred", createHashMap];
private _disp = uiNamespace getVariable ["COMSPEC_ATAK_PredDisplay", displayNull];
if (!(_st getOrDefault ["active", false]) || {isNull _disp}) exitWith { false };
private _hud = _st getOrDefault ["hud", createHashMap];
_st set ["hud", _hud];
private _cam = _st getOrDefault ["cam", objNull];
private _src = _st getOrDefault ["src", "DRONE"];
private _modeNames = ["GRIS", "THERMIQUE BLANC", "THERMIQUE NOIR", "VISION NOCTURNE"];
private _modeHex = ["#e8f0ea", "#ffffff", "#ffffff", "#7dff8a"];

// Contrôle posé dans l'affichage de la vue (police du joueur appliquée comme pour les pages du téléphone).
private _mk = {
    params ["_class", "_pos"];
    private _c = _disp ctrlCreate [_class, -1];
    [_c, _class] call comspec_atak_native_fnc_fontApply;
    _c ctrlSetPosition _pos;
    _c ctrlCommit 0;
    _c
};
private _bar = { params ["_pos", ["_c", [0.92, 0.95, 0.93, 0.9]]]; private _b = ["COMSPEC_RscText", _pos] call _mk; _b ctrlSetBackgroundColor _c; _b };

private _x0 = safeZoneX;
private _y0 = safeZoneY;
private _w = safeZoneW;
private _h = safeZoneH;

if !(_hud getOrDefault ["built", false]) then {
    _hud set ["built", true];
    private _px = pixelW * 2;
    private _py = pixelH * 2;
    // Fond gris et neige (liaison perdue), masqués tant que le flux passe.
    private _snowBg = ["COMSPEC_RscText", [_x0, _y0, _w, _h]] call _mk;
    _snowBg ctrlSetBackgroundColor [0.2, 0.2, 0.2, 1];
    _snowBg ctrlShow false;
    private _snow = ["perlinNoise(2,2,0,1)", "perlinNoise(3,3,0,1)"] apply {
        private _p = ["RscPicture", [_x0, _y0, _w, _h]] call _mk;
        _p ctrlSetText ("#(ai,1024,512,1)" + _x);
        _p ctrlSetTextColor [0.85, 0.85, 0.85, 1];
        _p ctrlShow false;
        _p
    };
    // Macroblocs gris et bandes déchirées (image qui se défait).
    private _blocks = [];
    for "_i" from 1 to 10 do {
        private _b = ["COMSPEC_RscText", [_x0, _y0, _w / 16, _h / 9]] call _mk;
        _b ctrlShow false;
        _blocks pushBack _b;
    };
    private _bands = [];
    for "_i" from 1 to 3 do {
        private _b = ["COMSPEC_RscText", [_x0, _y0, _w, _h * 0.01]] call _mk;
        _b ctrlShow false;
        _bands pushBack _b;
    };
    // Cadres LOCK des cibles marquées et cadre « visé » : ceux de fn_droneFlir (style PREDATOR, projection du moteur).
    ["build", [_x0, _y0, _w, _h, _st getOrDefault ["asrc", "DRONE"]], "PREDATOR", false, _disp] call comspec_atak_native_fnc_droneFlir;
    // Carrés des alliés vus par la caméra (14 au plus) : quatre barres chacun, bleues.
    private _sq = [];
    for "_i" from 1 to 14 do {
        _sq pushBack ([1, 2, 3, 4] apply { private _b = [[0, 0, 0, 0], [0.25, 0.6, 1, 0.95]] call _bar; _b ctrlShow false; _b });
    };
    _hud set ["sq", _sq];
    _hud set ["allies", []];
    _hud set ["nextAlly", 0];
    // Coins de cadrage et réticule.
    private _bars = [];
    private _m = _w * 0.04;
    private _mv = _h * 0.06;
    private _cl = _w * 0.05;
    private _ch = _h * 0.09;
    {
        _x params ["_cx", "_cy", "_sx", "_sy"];
        _bars pushBack ([[[_cx, _cx - _cl] select (_sx < 0), _cy, _cl, _py]] call _bar);
        _bars pushBack ([[_cx, [_cy, _cy - _ch] select (_sy < 0), _px, _ch]] call _bar);
    } forEach [[_x0 + _m, _y0 + _mv, 1, 1], [_x0 + _w - _m, _y0 + _mv, -1, 1], [_x0 + _m, _y0 + _h - _mv, 1, -1], [_x0 + _w - _m, _y0 + _h - _mv, -1, -1]];
    private _cx = _x0 + _w / 2;
    private _cy = _y0 + _h / 2;
    private _rw = _w * 0.03;
    private _rh = _h * 0.05;
    {
        _bars pushBack ([_x] call _bar);
    } forEach [
        [_cx - _rw * 1.6, _cy - _py / 2, _rw, _py], [_cx + _rw * 0.6, _cy - _py / 2, _rw, _py],
        [_cx - _px / 2, _cy - _rh * 1.6, _px, _rh], [_cx - _px / 2, _cy + _rh * 0.6, _px, _rh],
        [_cx - _px / 2, _cy - _py / 2, _px, _py]
    ];
    // Incrustations : haut gauche, haut centre, haut droite, bas gauche, bas droite.
    private _lh = _h * 0.03;
    private _tw = _w * 0.3;
    private _texts = [
        [_x0 + _m, _y0 + _mv * 0.55, 0], [_x0 + (_w - _tw) / 2, _y0 + _mv * 0.55, 1], [_x0 + _w - _m - _tw, _y0 + _mv * 0.55, 2],
        [_x0 + _m, _y0 + _h - _mv * 0.55 - _lh * 3, 0], [_x0 + _w - _m - _tw, _y0 + _h - _mv * 0.55 - _lh * 3, 2]
    ] apply {
        _x params ["_tx", "_ty", "_al"];
        private _t = ["COMSPEC_RscStructuredText", [_tx, _ty, _tw, _lh * 3]] call _mk;
        _t ctrlSetBackgroundColor [0, 0, 0, 0];
        _t setVariable ["al", ["left", "center", "right"] select _al];
        _t
    };
    // Message de perte de signal, centré, et rappel des touches (bas de l'image, discret).
    private _sig = ["COMSPEC_RscStructuredText", [_x0 + _w * 0.25, _y0 + _h * 0.4, _w * 0.5, _h * 0.2]] call _mk;
    _sig ctrlSetBackgroundColor [0, 0, 0, 0.55];
    _sig ctrlShow false;
    private _help = ["COMSPEC_RscStructuredText", [_x0 + _w * 0.2, _y0 + _h - _mv * 0.5 - _lh, _w * 0.6, _lh]] call _mk;
    _help ctrlSetBackgroundColor [0, 0, 0, 0];
    _hud set ["snowBg", _snowBg];
    _hud set ["snow", _snow];
    _hud set ["blocks", _blocks];
    _hud set ["bands", _bands];
    _hud set ["bars", _bars];
    _hud set ["texts", _texts];
    _hud set ["sig", _sig];
    _hud set ["help", _help];
    _hud set ["lastMode", -1];
    _hud set ["nextLink", 0];
    _hud set ["nextTxt", 0];
    _hud set ["nextFx", 0];
    _hud set ["deg", -1];
};

private _now = diag_tickTime;
private _d = missionNamespace getVariable ["COMSPEC_ATAK_Drone", objNull];
private _lk = _hud getOrDefault ["lk", [0, 0, true, 1, createHashMap]];

// Liaison : deux fois par seconde. Qualité du lien du drone, palier du flux adaptatif (changement noté au journal du drone).
if (_now >= (_hud getOrDefault ["nextLink", 0])) then {
    _hud set ["nextLink", _now + 0.5];
    // Vue fictive : pas de drone, la liaison est celle du téléphone (barres de fn_linkQuality).
    if (_src isEqualTo "FREE") then {
        private _bars = ([] call comspec_atak_native_fnc_linkQuality) getOrDefault ["bars", 0];
        _lk = [_bars, 0, _bars > 0, _bars / 4, createHashMap];
    } else {
        _lk = ["link"] call comspec_atak_native_fnc_droneAction;
    };
    _hud set ["lk", _lk];
    private _ok = _lk param [2, false];
    private _q = _lk param [3, 0];
    private _v = _lk param [4, createHashMap];
    private _tier = 4;
    if (_v isEqualType createHashMap && {_v getOrDefault ["active", false]}) then {
        (["adapt", ["DRONE", _v]] call comspec_atak_native_fnc_videoLink) params ["_t", "_txt"];
        _tier = _t;
        if (_txt isNotEqualTo "") then { ["log", _txt, ["#5cc76b", "#f2ab33"] select (_t < 3)] call comspec_atak_native_fnc_droneAction; };
    };
    if (_src isEqualTo "FREE") then { _tier = _lk select 0; };
    if (!_ok) then { _tier = 0; };
    // Dégradation : qualité du lien et palier du flux, le pire des deux ; 1 = plus d'image.
    private _deg = (((1 - _q) max (((4 - _tier) / 4) * 0.85)) max 0) min 1;
    if (!_ok || {_tier <= 0}) then { _deg = 1; };
    _hud set ["reason", if (_src isEqualTo "FREE") then { "AUCUN RÉSEAU : LIAISON DU TÉLÉPHONE PERDUE" } else {
        [format ["LIAISON PERDUE À %1 M", _lk param [1, 0]], "LIAISON PERDUE : AUCUN CHEMIN PAR LES RELAIS"] select (_v isEqualType createHashMap && {_v getOrDefault ["active", false]})
    }];
    _hud set ["v", _v];
    _hud set ["ok", _ok];
    _st set ["ok", _ok];
    _st set ["q", _q];
    _st set ["tier", _tier];
    _st set ["deg", _deg];
    _st set ["blank", _deg >= 0.97];
    // Grain et flou de scène : posés seulement si la dégradation a changé.
    if ((abs (_deg - (_hud getOrDefault ["deg", -1]))) > 0.02) then {
        _hud set ["deg", _deg];
        (_st getOrDefault ["pp", []]) params [["_cc", -1], ["_fg", -1], ["_bl", -1]];
        if (_fg isEqualType 0 && {_fg >= 0}) then {
            _fg ppEffectAdjust [0.04 + _deg * 0.8, 1.2, 2.2 + _deg * 2, 0.2 + _deg * 0.6, 0.2 + _deg * 0.6, true];
            _fg ppEffectCommit 0.4;
        };
        if (_bl isEqualType 0 && {_bl >= 0}) then {
            private _amt = ((_deg - 0.3) max 0) * 2.2;
            _bl ppEffectAdjust [_amt];
            _bl ppEffectCommit 0.4;
            _bl ppEffectEnable (_amt > 0.02);
        };
    };
};
private _deg = _st getOrDefault ["deg", 0];
private _blank = _st getOrDefault ["blank", false];
private _mode = _st getOrDefault ["mode", 0];

// Couleur du cadre selon le filtre (vert pâle en vision nocturne).
if (_mode isNotEqualTo (_hud getOrDefault ["lastMode", -1])) then {
    _hud set ["lastMode", _mode];
    private _c = [[0.92, 0.95, 0.93, 0.9], [1, 1, 1, 0.9], [1, 1, 1, 0.9], [0.49, 1, 0.54, 0.9]] select _mode;
    { _x ctrlSetBackgroundColor _c; } forEach (_hud getOrDefault ["bars", []]);
    _hud set ["nextTxt", 0];
};

// Neige et fond gris quand la liaison est perdue ; la neige alterne deux motifs 15 fois par seconde.
private _snowBg = _hud getOrDefault ["snowBg", controlNull];
if (_blank isNotEqualTo (ctrlShown _snowBg)) then {
    _snowBg ctrlShow _blank;
    (_hud getOrDefault ["sig", controlNull]) ctrlShow _blank;
    if (!_blank) then { { _x ctrlShow false; } forEach (_hud getOrDefault ["snow", []]); };
    _hud set ["nextTxt", 0];
};
if (_blank) then {
    private _i = (floor (_now * 15)) mod 2;
    {
        private _s = _forEachIndex isEqualTo _i;
        if (ctrlShown _x isNotEqualTo _s) then { _x ctrlShow _s; };
    } forEach (_hud getOrDefault ["snow", []]);
};

// Pixellisation par salves : macroblocs gris et bandes déchirées, de plus en plus fréquents quand la liaison faiblit.
if (_now >= (_hud getOrDefault ["nextFx", 0])) then {
    _hud set ["nextFx", _now + 0.066];
    private _blocks = _hud getOrDefault ["blocks", []];
    private _bands = _hud getOrDefault ["bands", []];
    {
        if (ctrlShown _x && {_now > (_x getVariable ["until", 0])}) then { _x ctrlShow false; };
    } forEach (_blocks + _bands);
    if (_deg > 0.25 && {!_blank}) then {
        if ((random 1) < ((_deg - 0.2) * 0.9)) then {
            private _free = _blocks select { !ctrlShown _x };
            if (_free isNotEqualTo []) then {
                private _b = selectRandom _free;
                private _g = 0.2 + random 0.55;
                private _bw = _w / 16;
                private _bh = _h / 9;
                _b ctrlSetPosition [_x0 + (floor random 16) * _bw, _y0 + (floor random 9) * _bh, _bw * (1 + floor random 3), _bh];
                _b ctrlSetBackgroundColor [_g, _g, _g, 0.35 + random 0.35];
                _b ctrlShow true;
                _b ctrlCommit 0;
                _b setVariable ["until", _now + 0.12 + random 0.35];
            };
        };
        if ((random 1) < ((_deg - 0.35) * 0.5)) then {
            private _free = _bands select { !ctrlShown _x };
            if (_free isNotEqualTo []) then {
                private _b = selectRandom _free;
                _b ctrlSetPosition [_x0, _y0 + random (_h * 0.95), _w, _h * (0.006 + random 0.02)];
                _b ctrlSetBackgroundColor [0.9, 0.9, 0.9, 0.2 + random 0.3];
                _b ctrlShow true;
                _b ctrlCommit 0;
                _b setVariable ["until", _now + 0.08 + random 0.25];
            };
        };
    };
};

// Carrés bleus : alliés que la caméra voit. Choix quatre fois par seconde (même règle de visibilité que le marquage :
// portée, dans le cadre, vue directe assez visible ; pas de carré sur un allié masqué ou hors champ), position à chaque image.
private _sq = _hud getOrDefault ["sq", []];
if (_now >= (_hud getOrDefault ["nextAlly", 0])) then {
    _hud set ["nextAlly", _now + 0.25];
    private _list = [];
    if (!_blank && {_st getOrDefault ["squares", true]}) then {
        private _me = side group player;
        private _eyeP = getPosASLVisual _cam;
        private _dirV = vectorDirVisual _cam;
        private _cand = [];
        {
            private _o = vehicle _x;
            if (alive _x && {_o isNotEqualTo (vehicle player)} && {!(_o in _cand)} && {((side group _x) getFriend _me) >= 0.6} && {(side group _x) isNotEqualTo civilian}
                && {(_o distance _cam) < 2500} && {(_dirV vectorCos ((getPosASL _o) vectorDiff _eyeP)) > 0.3}) then { _cand pushBack _o; };
        } forEach allUnits;
        if (_cand isNotEqualTo []) then {
            private _seen = ["sees", [_cand, _st getOrDefault ["asrc", "DRONE"]]] call comspec_atak_native_fnc_lockAction;
            private _ranked = [];
            { if (_seen param [_forEachIndex, false]) then { _ranked pushBack [_x distance _cam, _x]; }; } forEach _cand;
            _ranked sort true;
            _list = (_ranked select [0, 14]) apply { [_x select 1, "B"] };
        };
    };
    // Carrés partagés par les autres opérateurs du camp (réglages serveur « Predator : partage des carrés ») : posés là où
    // la caméra regarde, sans test de visibilité (c'est la caméra de l'autre qui les a vus). Reçus par XEH_postInitClient.
    private _shared = uiNamespace getVariable ["COMSPEC_ATAK_PredShared", createHashMap];
    private _gone = [];
    {
        _y params [["_until", 0], ["_objs", []]];
        if (time > _until) then { _gone pushBack _x; continue; };
        private _kind = _x select [0, 1];
        if ((missionNamespace getVariable [["comspec_atak_native_predator_share_blue", "comspec_atak_native_predator_share_red"] select (_kind isEqualTo "R"), 0]) isNotEqualTo 1) then { continue; };
        {
            private _o = _x;
            if (alive _o && {_o isNotEqualTo player} && {(count _list) < 14} && {_list findIf { (_x select 0) isEqualTo _o } < 0}) then { _list pushBack [_o, _kind]; };
        } forEach _objs;
    } forEach _shared;
    { _shared deleteAt _x; } forEach _gone;
    _hud set ["allies", _list];
    // Mes carrés envoyés au camp une fois par seconde, si le serveur les partage : bleus (alliés vus) et rouges (cibles marquées suivies).
    if (_now >= (_hud getOrDefault ["nextShare", 0])) then {
        _hud set ["nextShare", _now + 1];
        private _targets = allPlayers select { _x isNotEqualTo player && {(side group _x) isEqualTo (side group player)} };
        if (_targets isNotEqualTo []) then {
            if ((missionNamespace getVariable ["comspec_atak_native_predator_share_blue", 0]) isEqualTo 1) then {
                ["comspec_atak_native_predShare", [player, "B", (_list select { (_x select 1) isEqualTo "B" } apply { netId (_x select 0) })], _targets] call CBA_fnc_targetEvent;
            };
            if ((missionNamespace getVariable ["comspec_atak_native_predator_share_red", 0]) isEqualTo 1) then {
                private _red = [];
                { if ((_y get "state") isEqualTo "TRACK" && {!isNull (_y get "obj")}) then { _red pushBack netId (_y get "obj"); }; } forEach (missionNamespace getVariable ["COMSPEC_ATAK_Locks", createHashMap]);
                ["comspec_atak_native_predShare", [player, "R", _red select [0, 30]], _targets] call CBA_fnc_targetEvent;
            };
        };
    };
};
private _allies = _hud getOrDefault ["allies", []];
{
    private _it = _allies param [_forEachIndex, []];
    private _o = _it param [0, objNull];
    private _kind = _it param [1, "B"];
    private _fr = [];
    if (!isNull _o && {alive _o} && {!_blank}) then { _fr = ["frameOf", [_o, getPosASLVisual _o]] call comspec_atak_native_fnc_droneFlir; };
    if (_fr isEqualTo [] || {(_fr select 0) < -0.05} || {(_fr select 0) > 1.05} || {(_fr select 1) < -0.05} || {(_fr select 1) > 1.05}) then {
        if (ctrlShown (_x select 0)) then { { _x ctrlShow false; } forEach _x; };
    } else {
        private _pxs = pixelW * 2;
        private _pys = pixelH * 2;
        // Bleu : allié vu ; rouge : cible marquée par un autre opérateur du camp.
        if (((_x select 0) getVariable ["kind", ""]) isNotEqualTo _kind) then {
            private _col = [[0.25, 0.6, 1, 0.95], [0.95, 0.25, 0.2, 0.95]] select (_kind isEqualTo "R");
            { _x ctrlSetBackgroundColor _col; _x setVariable ["kind", _kind]; } forEach _x;
        };
        private _bw = ((_fr select 2) * _w * 1.2) max (_pxs * 8);
        private _bh = ((_fr select 3) * _h * 1.2) max (_pys * 8);
        private _bx = _x0 + (_fr select 0) * _w - _bw / 2;
        private _by = _y0 + (_fr select 1) * _h - _bh / 2;
        {
            _x ctrlSetPosition (switch (_forEachIndex) do {
                case 0: { [_bx, _by, _bw, _pys] };
                case 1: { [_bx, _by + _bh - _pys, _bw, _pys] };
                case 2: { [_bx, _by, _pxs, _bh] };
                default { [_bx + _bw - _pxs, _by, _pxs, _bh] };
            });
            _x ctrlShow true;
            _x ctrlCommit 0;
        } forEach _x;
    };
} forEach _sq;

// Incrustations : deux fois par seconde (calcul du point visé et de la liaison).
if (_now >= (_hud getOrDefault ["nextTxt", 0])) then {
    _hud set ["nextTxt", _now + 0.5];
    private _tier = _st getOrDefault ["tier", 4];
    private _v = _hud getOrDefault ["v", createHashMap];
    private _sh = "shadow='2' shadowColor='#000000'";
    // Cap et site de la caméra (pas ceux du drone).
    private _dir = vectorDirVisual _cam;
    private _cap = [round (((_dir select 0) atan2 (_dir select 1)) + 360) mod 360, 3] call CBA_fnc_formatNumber;
    private _site = round (asin ((_dir select 2) max -1 min 1));
    private _osd = if (_v isEqualType createHashMap) then { ["osd", [_v, _tier]] call comspec_atak_native_fnc_videoLink } else { "" };
    private _feed = if (_src isEqualTo "FREE") then {
        // Vue fictive : durée, altitude de la caméra, liaison du téléphone, point du sol sous le réticule.
        private _eyeP = getPosASLVisual _cam;
        private _hit = lineIntersectsSurfaces [_eyeP, _eyeP vectorAdd (_dir vectorMultiply 3000), player, objNull, true, 1, "VIEW", "FIRE"];
        private _under = if ((count _hit) > 0) then { format ["%1 · %2 m", [(_hit select 0) select 0, 8] call comspec_atak_native_fnc_gridRef, round (_eyeP distance ((_hit select 0) select 0))] } else { "Ciel" };
        private _rec = round (diag_tickTime - (_st getOrDefault ["openedAt", diag_tickTime]));
        [
            format ["<t size='0.8' %1><t color='#e5483a'>●</t> REC %2:%3<br/>VUE FICTIVE</t>", _sh, [floor (_rec / 60), 2] call CBA_fnc_formatNumber, [_rec mod 60, 2] call CBA_fnc_formatNumber],
            "",
            format ["<t size='0.8' align='right' %1>%2</t>", _sh, ["<t color='#e5483a'>HORS LIAISON</t>", format ["LIAISON %1/4", _lk select 0]] select (_lk select 2)],
            format ["<t size='0.8' %1>ALT %2 m</t>", _sh, round ((getPosATL _cam) select 2)],
            format ["<t size='0.8' align='right' %1>%2</t>", _sh, _under]
        ]
    } else {
        [_d, _lk, "FEED"] call comspec_atak_native_fnc_droneOsd
    };
    private _lines = [
        _feed select 0,
        format ["<t size='0.85' align='center' %1>PREDATOR · <t color='%2'>%3</t> · x%4<br/>CAP %5° · SITE %6°%7</t>", _sh, _modeHex select _mode, _modeNames select _mode, _st getOrDefault ["zoom", 1], _cap, _site,
            ["", "<br/>" + _osd] select (_osd isNotEqualTo "")],
        _feed select 2,
        _feed select 3,
        _feed select 4
    ];
    {
        private _t = format ["<t font='EtelkaMonospacePro' align='%1'>%2</t>", _x getVariable ["al", "left"], _lines select _forEachIndex];
        if ((_x getVariable ["txt", ""]) isNotEqualTo _t) then {
            _x setVariable ["txt", _t];
            _x ctrlSetStructuredText parseText (_t call comspec_atak_native_fnc_tr);
        };
    } forEach (_hud getOrDefault ["texts", []]);
    if (_blank) then {
        (_hud getOrDefault ["sig", controlNull]) ctrlSetStructuredText parseText (format ["<t align='center' size='1.6' color='#e5483a' font='COMSPEC_BarlowBold'>%1</t><br/><t align='center' size='0.9'>%2</t>", "SIGNAL PERDU" call comspec_atak_native_fnc_tr, (_hud getOrDefault ["reason", ""]) call comspec_atak_native_fnc_tr]);
    };
    private _helpTxt = format ["<t align='center' size='0.7' color='#c9d4cf' %1>%2</t>", _sh, (["V filtre · +/- zoom · flèches ou bouton droit : nacelle · T marquer · L verrouiller · U libérer · Échap : retour au téléphone",
        "V filtre · +/- zoom · ZQSD / WASD, Espace, C, Maj : déplacer · flèches ou bouton droit : regarder · T marquer · L verrouiller · U libérer · Échap : quitter"] select (_src isEqualTo "FREE")) call comspec_atak_native_fnc_tr];
    if ((_hud getOrDefault ["helpTxt", ""]) isNotEqualTo _helpTxt) then {
        _hud set ["helpTxt", _helpTxt];
        (_hud getOrDefault ["help", controlNull]) ctrlSetStructuredText parseText _helpTxt;
    };
    // Le rappel des touches s'efface après 20 s.
    (_hud getOrDefault ["help", controlNull]) ctrlShow ((_now - (_st getOrDefault ["openedAt", _now])) < 20);
};
true
