/*
    Carrés de la vue Predator : bleus (alliés vus par la caméra) et rouges (cibles marquées par un autre opérateur du camp).
    Partagé par la vue plein écran (fn_dronePredatorHud) et par le calque Predator de la carte (fn_droneFlir, "pred") : une seule
    sélection, un seul partage au camp, un seul dessin. Les cadres sont posés par fn_droneFlir "frameOf" (projection de la vue
    en cours) dans le rectangle de l'image donné par l'appelant.
      ["build", [état, fabrique de barre]]    14 carrés de quatre barres ; la fabrique reçoit [position, couleur] et rend le contrôle ;
      ["frame", [état, œil ASL, direction, source des marquages, sans signal, carrés actifs, rectangle [x, y, w, h]]]
                                              à appeler à chaque image : choix quatre fois par seconde, partage une fois par seconde.
    L'état est une HashMap tenue par l'appelant (sq, allies, nextAlly, nextShare).
*/
params [["_act", "frame"], ["_arg", []]];
disableSerialization;
if !(_arg isEqualType []) exitWith { false };
private _hud = _arg param [0, createHashMap];
if !(_hud isEqualType createHashMap) exitWith { false };

switch (_act) do {
    case "build": {
        private _bar = _arg param [1, {}];
        if !(_bar isEqualType {}) exitWith { false };
        private _sq = [];
        for "_i" from 1 to 14 do {
            _sq pushBack ([1, 2, 3, 4] apply { private _b = [[0, 0, 0, 0], [0.25, 0.6, 1, 0.95]] call _bar; _b ctrlShow false; _b });
        };
        _hud set ["sq", _sq];
        _hud set ["allies", []];
        _hud set ["nextAlly", 0];
        true
    };
    case "frame": {
        _arg params ["", ["_eyeP", [0, 0, 0]], ["_dirV", [0, 1, 0]], ["_asrc", "DRONE"], ["_blank", false], ["_squares", true], ["_rect", [0, 0, 1, 1]]];
        _rect params ["_x0", "_y0", "_w", "_h"];
        private _now = diag_tickTime;
        private _sq = _hud getOrDefault ["sq", []];
        // Carrés bleus : alliés que la caméra voit. Choix quatre fois par seconde (même règle de visibilité que le marquage :
        // portée, dans le cadre, vue directe assez visible ; pas de carré sur un allié masqué ou hors champ), position à chaque image.
        if (_now >= (_hud getOrDefault ["nextAlly", 0])) then {
            _hud set ["nextAlly", _now + 0.25];
            private _list = [];
            if (!_blank && {_squares}) then {
                private _me = side group player;
                private _cand = [];
                {
                    private _o = vehicle _x;
                    if (alive _x && {_o isNotEqualTo (vehicle player)} && {!(_o in _cand)} && {((side group _x) getFriend _me) >= 0.6} && {(side group _x) isNotEqualTo civilian}
                        && {(_eyeP distance (getPosASL _o)) < 2500} && {(_dirV vectorCos ((getPosASL _o) vectorDiff _eyeP)) > 0.3}) then { _cand pushBack _o; };
                } forEach allUnits;
                if (_cand isNotEqualTo []) then {
                    private _seen = ["sees", [_cand, _asrc]] call comspec_atak_native_fnc_lockAction;
                    private _ranked = [];
                    { if (_seen param [_forEachIndex, false]) then { _ranked pushBack [_eyeP distance (getPosASL _x), _x]; }; } forEach _cand;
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
            if (!(_fr isEqualType []) || {_fr isEqualTo []} || {(_fr select 0) < -0.05} || {(_fr select 0) > 1.05} || {(_fr select 1) < -0.05} || {(_fr select 1) > 1.05}) then {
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
        true
    };
    default { false };
};
