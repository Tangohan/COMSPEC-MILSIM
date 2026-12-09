/*
    Vue « Predator » : caméra du drone appairé en plein écran, façon MW3 (noir et blanc contrasté, thermique blanc ou
    noir chaud, vision nocturne), cadre HUD (fn_dronePredatorHud) et image dégradée selon la liaison.
    Le rendu est celui de la vue directe du jeu (caméra de la scène, pas une texture de rendu) : les filtres, le grain
    et le flou sont de vrais post-traitements, ce que setPiPEffect ne permet pas ; le thermique passe par setCamUseTI
    (0 blanc chaud, 1 noir chaud) et la vision nocturne par camUseNVG. La nacelle est celle de l'app Drone
    (fn_droneAction : COMSPEC_ATAK_DroneCam, cap et site, zoom) : la caméra Predator en recopie la pose chaque image.
      ["open", "AUTO" | "DRONE"]   ouvre la vue (le téléphone se range) ; renvoie vrai si elle est ouverte ;
      ["close", rouvrir]           ferme la vue ; rouvrir vrai : le téléphone revient sur l'app Drone ;
      ["state"]                    vrai si la vue est ouverte ;
      ["filter", n]                filtre 0 gris, 1 thermique blanc chaud, 2 thermique noir chaud, 3 vision nocturne
                                   (sans n : filtre suivant) ;
      ["zoom", facteur]            zoom multiplié par ce facteur (x1 à x8) ;
      ["steer", [dx, dy]]          mouvement de souris (bouton droit tenu) ou pas des flèches : la nacelle tourne ;
      ["key", [touche DIK, pressée, Maj]]   touche reçue du jeu : vrai si la vue la garde ;
      ["frame"]                    boucle par image (retirée par la fermeture).
      ["mark"] / ["lock"] / ["unlock"]   marque la cible sous le réticule (carré rouge) ; verrouille la caméra dessus (second
                                   appui : nacelle libre) ; libère la cible suivie. Perdue de vue (bâtiment, masquée) : cadre
                                   pointillé « perdue » (fn_droneFlir), puis réglage serveur comspec_atak_native_lock_lost.
    Touches : V filtre suivant (ou 1 à 4), + / - ou molette zoom, flèches ou bouton droit tenu : nacelle, T ou clic gauche
    marquer, L verrouiller, U libérer, Échap quitter.
    État : uiNamespace COMSPEC_ATAK_Pred (HashMap : active, src, cam, mode, zoom, pp, hud...).
*/
params [["_act", "state"], ["_arg", []]];
if (!hasInterface) exitWith { false };
private _st = uiNamespace getVariable ["COMSPEC_ATAK_Pred", createHashMap];
uiNamespace setVariable ["COMSPEC_ATAK_Pred", _st];
private _active = _st getOrDefault ["active", false];
private _say = { params ["_lvl", "_txt"]; [_lvl, _txt, 4, 40] call comspec_atak_native_fnc_notify; };

// Filtre choisi appliqué à la caméra : vision nocturne, thermique (blanc ou noir chaud) ou gris (correction de couleurs).
private _vision = {
    private _m = _st getOrDefault ["mode", 0];
    camUseNVG (_m isEqualTo 3);
    if (_m in [1, 2]) then { true setCamUseTI ([0, 1] select (_m isEqualTo 2)); } else { false setCamUseTI 0; };
    private _cc = (_st getOrDefault ["pp", [-1]]) param [0, -1];
    if (_cc isEqualType 0 && {_cc >= 0}) then { _cc ppEffectEnable (_m isEqualTo 0); };
};

// Source de la vue selon la demande ("AUTO", "DRONE", "FREE") et le réglage serveur comspec_atak_native_predator_source
// (0 drone réel obligatoire, 1 vue fictive autorisée). Renvoie [source, raison du refus].
private _resolve = {
    params ["_want"];
    private _fictive = (missionNamespace getVariable ["comspec_atak_native_predator_source", 0]) isEqualTo 1;
    private _d = missionNamespace getVariable ["COMSPEC_ATAK_Drone", objNull];
    private _droneWhy = "";
    if (isNull _d || {!alive _d}) then { _droneWhy = "Aucun drone appairé : appairez un drone pour ouvrir la vue Predator"; } else {
        if !((["link"] call comspec_atak_native_fnc_droneAction) select 2) then { _droneWhy = "Drone hors liaison : pas d'image"; };
    };
    private _noFree = "Vue fictive interdite sur ce serveur : un drone réel est obligatoire";
    switch (true) do {
        case (_want isEqualTo "FREE"): { if (_fictive) then { ["FREE", ""] } else { ["", _noFree] } };
        case (_droneWhy isEqualTo ""): { ["DRONE", ""] };
        case (_want isEqualTo "AUTO" && {_fictive}): { ["FREE", ""] };
        default { ["", _droneWhy] };
    }
};

// Effet de post-traitement créé : la priorité demandée peut être prise, on essaie les suivantes.
private _mkpp = {
    params ["_type", "_prio"];
    private _h = -1;
    for "_i" from 0 to 8 do {
        _h = ppEffectCreate [_type, _prio + _i];
        if (_h isEqualType 0 && {_h >= 0}) exitWith {};
        _h = -1;
    };
    _h
};

switch (_act) do {
    case "state": { _active };
    case "open": {
        if (_active) exitWith { ["close", false] call comspec_atak_native_fnc_dronePredator; false };
        if (!alive player) exitWith { false };
        if !([player] call comspec_atak_native_fnc_hasDevice) exitWith { ["WARNING", "Vue Predator : il faut un téléphone ATAK"] call _say; false };
        // Sans fenêtre de jeu (46), ni touche ni clic ne seraient reçus : le joueur resterait coincé en plein écran.
        if (isNull (findDisplay 46)) exitWith { ["WARNING", "Vue Predator : fenêtre de jeu introuvable, réessayez dans un instant"] call _say; false };
        if (uiNamespace getVariable ["COMSPEC_ATAK_PhotoMode", false] || {!isNull curatorCamera}) exitWith { ["WARNING", "Vue Predator indisponible pendant le mode photo ou la caméra Zeus"] call _say; false };
        if (missionNamespace getVariable ["COMSPEC_ATAK_DroneShotBusy", false]) exitWith { ["INFO", "Cliché en cours"] call _say; false };
        // Vue directe de l'app Drone ouverte : remplacée par celle-ci.
        if (!isNull (missionNamespace getVariable ["COMSPEC_ATAK_DroneDirectCam", objNull])) then { ["directEnd", false] call comspec_atak_native_fnc_droneAction; };
        ([["AUTO", _arg] select (_arg isEqualType "")] call _resolve) params ["_src", "_why"];
        if (_src isEqualTo "") exitWith { ["WARNING", _why] call _say; false };
        private _cam = objNull;
        private _zoom = [1, missionNamespace getVariable ["COMSPEC_ATAK_DroneZoom", 1]] select (_src isEqualTo "DRONE");
        if (_src isEqualTo "DRONE") then {
            // Caméra de la nacelle prête (recréée si elle avait été libérée), puis notre caméra de scène posée dessus.
            ["camBind"] call comspec_atak_native_fnc_droneAction;
            private _nc = missionNamespace getVariable ["COMSPEC_ATAK_DroneCam", objNull];
            if (!isNull _nc) then { _cam = "camera" camCreate (ASLToAGL (getPosASLVisual _nc)); };
        } else {
            // Vue fictive : caméra libre, 120 m au-dessus du joueur, regardant devant lui, penchée de 35 degrés.
            private _p = (getPosASL player) vectorAdd [0, 0, 120];
            _st set ["pos", _p];
            _st set ["yaw", getDir player];
            _st set ["pitch", -35];
            _cam = "camera" camCreate (ASLToAGL _p);
        };
        if (isNull _cam) exitWith { ["WARNING", "Caméra du drone indisponible"] call _say; false };
        _cam cameraEffect ["Internal", "Back"]; ["keep"] call comspec_atak_native_fnc_tocRtt;
        _cam camSetFov (0.7 / _zoom);
        _cam camCommit 0;
        // La boucle de la nacelle ne tourne que si une vue est à l'écran : la vue directe est son signal, et le rendu
        // dans la texture du téléphone est alors coupé (deux rendus de la scène à chaque image sinon).
        if (_src isEqualTo "DRONE") then { missionNamespace setVariable ["COMSPEC_ATAK_DroneDirectCam", _cam]; };
        // Cadres LOCK et suivi : rapport de l'écran, pas celui de la texture carrée.
        missionNamespace setVariable ["COMSPEC_ATAK_DroneCamAspect", (getResolution select 4) max 1];
        _st set ["active", true];
        _st set ["src", _src];
        // Source des marquages : le drone, ou la caméra libre (« PRED », fn_lockAction).
        _st set ["asrc", ["PRED", "DRONE"] select (_src isEqualTo "DRONE")];
        _st set ["fov", 0.7 / _zoom];
        _st set ["cam", _cam];
        _st set ["zoom", _zoom];
        _st set ["zoomApplied", _zoom];
        _st set ["mode", [0, 1] select (sunOrMoon < 0.3)];
        _st set ["held", []];
        _st set ["steer", false];
        _st set ["nextGuard", 0];
        _st set ["openedAt", diag_tickTime];
        _st set ["blank", false];
        _st set ["hud", createHashMap];
        // Post-traitements : correction de couleurs (gris contrasté), grain et flou de la dégradation de liaison.
        private _cc = ["ColorCorrections", 1590] call _mkpp;
        if (_cc >= 0) then { _cc ppEffectAdjust [1, 1.35, -0.06, [0, 0, 0, 0], [1, 1, 1, 0], [0.299, 0.587, 0.114, 0]]; _cc ppEffectCommit 0; };
        private _fg = ["FilmGrain", 2090] call _mkpp;
        if (_fg >= 0) then { _fg ppEffectAdjust [0.04, 1.2, 2.2, 0.2, 0.2, true]; _fg ppEffectCommit 0; _fg ppEffectEnable true; };
        private _bl = ["DynamicBlur", 460] call _mkpp;
        if (_bl >= 0) then { _bl ppEffectAdjust [0]; _bl ppEffectCommit 0; };
        _st set ["pp", [_cc, _fg, _bl]];
        call _vision;
        [] call comspec_atak_native_fnc_close;
        ("COMSPEC_ATAK_Predator" call BIS_fnc_rscLayer) cutRsc ["COMSPEC_RscTitlePredator", "PLAIN", 0, false];
        private _d46 = findDisplay 46;
        _st set ["eh", [
            _d46 displayAddEventHandler ["KeyDown", { params ["", "_key", "_shift"]; ["key", [_key, true, _shift]] call comspec_atak_native_fnc_dronePredator }],
            _d46 displayAddEventHandler ["KeyUp", { params ["", "_key", "_shift"]; ["key", [_key, false, _shift]] call comspec_atak_native_fnc_dronePredator }],
            _d46 displayAddEventHandler ["MouseButtonDown", { params ["", "_button"]; ["button", [_button, true]] call comspec_atak_native_fnc_dronePredator }],
            _d46 displayAddEventHandler ["MouseButtonUp", { params ["", "_button"]; ["button", [_button, false]] call comspec_atak_native_fnc_dronePredator }],
            _d46 displayAddEventHandler ["MouseZChanged", { params ["", "_z"]; if (_z isNotEqualTo 0) then { ["zoom", [1 / 1.25, 1.25] select (_z > 0)] call comspec_atak_native_fnc_dronePredator; }; false }],
            _d46 displayAddEventHandler ["MouseMoving", { params ["", "_dx", "_dy"]; ["steer", [_dx, _dy, true]] call comspec_atak_native_fnc_dronePredator; false }]
        ]];
        _st set ["pfh", [{ ["frame"] call comspec_atak_native_fnc_dronePredator; }, 0] call CBA_fnc_addPerFrameHandler];
        ["INFO", "CAMERA", format ["PREDATOR : vue ouverte (source %1, drone %2)", _src, typeOf (missionNamespace getVariable ["COMSPEC_ATAK_Drone", objNull])]] call comspec_atak_native_fnc_log;
        true
    };
    case "close": {
        if (!_active) exitWith { false };
        _st set ["active", false];
        [_st getOrDefault ["pfh", -1]] call CBA_fnc_removePerFrameHandler;
        _st set ["pfh", -1];
        private _d46 = findDisplay 46;
        if (!isNull _d46) then {
            (_st getOrDefault ["eh", []]) params [["_k", -1], ["_ku", -1], ["_md", -1], ["_mu", -1], ["_mz", -1], ["_mm", -1]];
            _d46 displayRemoveEventHandler ["KeyDown", _k];
            _d46 displayRemoveEventHandler ["KeyUp", _ku];
            _d46 displayRemoveEventHandler ["MouseButtonDown", _md];
            _d46 displayRemoveEventHandler ["MouseButtonUp", _mu];
            _d46 displayRemoveEventHandler ["MouseZChanged", _mz];
            _d46 displayRemoveEventHandler ["MouseMoving", _mm];
        };
        _st set ["eh", []];
        camUseNVG false;
        false setCamUseTI 0;
        { if (_x isEqualType 0 && {_x >= 0}) then { _x ppEffectEnable false; ppEffectDestroy _x; }; } forEach (_st getOrDefault ["pp", []]);
        _st set ["pp", []];
        private _cam = _st getOrDefault ["cam", objNull];
        // Signal de la boucle de la nacelle rendu avant la destruction de la caméra (sauf si l'app Drone l'a repris).
        if ((missionNamespace getVariable ["COMSPEC_ATAK_DroneDirectCam", objNull]) isEqualTo _cam) then { missionNamespace setVariable ["COMSPEC_ATAK_DroneDirectCam", objNull]; };
        if (!isNull _cam) then {
            _cam cameraEffect ["Terminate", "Back"]; ["keep"] call comspec_atak_native_fnc_tocRtt;
            camDestroy _cam;
        };
        _st set ["cam", objNull];
        ("COMSPEC_ATAK_Predator" call BIS_fnc_rscLayer) cutText ["", "PLAIN"];
        uiNamespace setVariable ["COMSPEC_ATAK_PredDisplay", displayNull];
        missionNamespace setVariable ["COMSPEC_ATAK_DroneCamAspect", 1];
        // Touches tenues à la sortie : le drone s'arrête au lieu de filer.
        ["stickStop"] call comspec_atak_native_fnc_droneAction;
        ["INFO", "CAMERA", "PREDATOR : vue fermée"] call comspec_atak_native_fnc_log;
        if (_arg isEqualTo true && {(_st getOrDefault ["src", "DRONE"]) isEqualTo "DRONE"} && {alive player} && {isNull (uiNamespace getVariable ["COMSPEC_ATAK_Display", displayNull])}) then {
            ["DRONE"] call comspec_atak_native_fnc_openApp;
        };
        true
    };
    case "filter": {
        if (!_active) exitWith { false };
        private _m = if (_arg isEqualType 0 && {_arg >= 0}) then { _arg min 3 } else { ((_st getOrDefault ["mode", 0]) + 1) mod 4 };
        _st set ["mode", _m];
        call _vision;
        true
    };
    case "zoom": {
        if (!_active || {!(_arg isEqualType 0)}) exitWith { false };
        private _z = (round (10 * (((_st getOrDefault ["zoom", 1]) * _arg) max 1 min 8))) / 10;
        // La nacelle de l'app Drone garde le même zoom (cadres LOCK, retour au téléphone).
        if ((_st getOrDefault ["src", "DRONE"]) isEqualTo "DRONE") then { ["zoomBy", _z / ((_st getOrDefault ["zoom", 1]) max 0.1)] call comspec_atak_native_fnc_droneAction; };
        _st set ["zoom", _z];
        _st set ["fov", 0.7 / _z];
        true
    };
    case "steer": {
        if (!_active) exitWith { false };
        _arg params [["_dx", 0], ["_dy", 0], ["_mouse", false]];
        if (!(_dx isEqualType 0) || {!(_dy isEqualType 0)}) exitWith { false };
        // Souris : seulement bouton droit tenu ; flèches : pas direct.
        if (_mouse && {!(_st getOrDefault ["steer", false])}) exitWith { false };
        private _k = [2.2 * ((0.7 / ((_st getOrDefault ["zoom", 1]) max 1)) / 0.75), 1] select !_mouse;
        if ((_st getOrDefault ["src", "DRONE"]) isEqualTo "FREE") exitWith {
            // Vue fictive : la caméra tourne sur place ; un suivi de cible s'arrête.
            _st set ["follow", ""];
            _st set ["yaw", ((_st getOrDefault ["yaw", 0]) + _dx * _k + 360) mod 360];
            _st set ["pitch", (((_st getOrDefault ["pitch", -35]) - _dy * _k) max -89) min 89];
            true
        };
        ["gimbalNudge", [_dx * _k, -_dy * _k]] call comspec_atak_native_fnc_droneAction;
        true
    };
    case "button": {
        if (!_active) exitWith { false };
        _arg params [["_b", 0], ["_down", false]];
        if (_b isEqualTo 1) then { _st set ["steer", _down]; };
        // Clic gauche : marque la cible sous le réticule (carré rouge).
        if (_b isEqualTo 0 && {_down}) then { ["mark"] call comspec_atak_native_fnc_dronePredator; };
        false
    };
    // Marque la cible sous le réticule (carré rouge LOCK, suivi par fn_lockAction) ; renvoie la clé ou "".
    case "mark": {
        if (!_active || {_st getOrDefault ["blank", false]}) exitWith { "" };
        ["mark", _st getOrDefault ["asrc", "DRONE"]] call comspec_atak_native_fnc_lockAction
    };
    // Verrouille la caméra sur la cible sous le réticule (marquée au besoin) : la nacelle la suit ; un second appui rend la nacelle libre.
    case "lock": {
        if (!_active) exitWith { false };
        private _drone = (_st getOrDefault ["src", "DRONE"]) isEqualTo "DRONE";
        if ((_st getOrDefault ["follow", ""]) isNotEqualTo "") exitWith {
            _st set ["follow", ""];
            if (_drone) then { ["gimbal", _st getOrDefault ["lastGimbal", [0, -37]]] call comspec_atak_native_fnc_droneAction; };
            true
        };
        private _src = _st getOrDefault ["asrc", "DRONE"];
        private _o = ["aimed", _src] call comspec_atak_native_fnc_lockAction;
        if (isNull _o) exitWith { ["WARNING", "Rien sous le réticule : placez le viseur sur la cible (assez visible) et recommencez"] call _say; false };
        private _key = hashValue _o;
        private _e = (missionNamespace getVariable ["COMSPEC_ATAK_Locks", createHashMap]) getOrDefault [_key, createHashMap];
        if ((count _e) isEqualTo 0 || {(_e get "state") isNotEqualTo "TRACK"}) then { _key = ["mark", _src, _o] call comspec_atak_native_fnc_lockAction; };
        if (_key isEqualTo "") exitWith { false };
        _st set ["follow", _key];
        if (_drone) then { missionNamespace setVariable ["COMSPEC_ATAK_DroneCamTgt", format ["LOCK:%1", _key]]; };
        true
    };
    // Libère la cible suivie par la caméra (marqueur et carré retirés).
    case "unlock": {
        if (!_active) exitWith { false };
        private _fk = _st getOrDefault ["follow", ""];
        if (_fk isEqualTo "") exitWith { false };
        _st set ["follow", ""];
        if ((_st getOrDefault ["src", "DRONE"]) isEqualTo "DRONE") then { ["gimbal", _st getOrDefault ["lastGimbal", [0, -37]]] call comspec_atak_native_fnc_droneAction; };
        ["release", _fk] call comspec_atak_native_fnc_lockAction;
        true
    };
    case "key": {
        if (!_active) exitWith { false };
        _arg params [["_key", -1], ["_down", true], ["_shift", false]];
        private _src = _st getOrDefault ["src", "DRONE"];
        // Manette : en vue plein écran, les touches de vol pilotent le drone (mode manette du téléphone).
        if (_src isEqualTo "DRONE" && {["stickKey", [_key, _down]] call comspec_atak_native_fnc_droneAction}) exitWith { true };
        // Échap : retour au téléphone (sortie à l'image suivante, hors du gestionnaire de touche).
        if (_key isEqualTo 0x01) exitWith {
            if (_down) then { [{ ["close", true] call comspec_atak_native_fnc_dronePredator; }] call comspec_atak_native_fnc_nextFrame; };
            true
        };
        // Vue fictive : touches de déplacement tenues (ZQSD / WASD, Espace, C, Maj) suivies à la pression et au relâchement.
        if (_src isEqualTo "FREE" && {_key in [0x11, 0x1F, 0x1E, 0x20, 0x39, 0x2E, 0x2A, 0x36]}) exitWith {
            private _held = _st getOrDefault ["held", []];
            if (_down) then { _held pushBackUnique _key; } else { _held = _held - [_key]; };
            _st set ["held", _held];
            !(_key in [0x2A, 0x36])
        };
        if !(_down) exitWith { false };
        private _step = [3 / ((_st getOrDefault ["zoom", 1]) max 1), 0.7 / ((_st getOrDefault ["zoom", 1]) max 1)] select _shift;
        switch (true) do {
            case (_key isEqualTo 0x2F): { ["filter", -1] call comspec_atak_native_fnc_dronePredator; true };
            case (_key in [0x02, 0x03, 0x04, 0x05]): { ["filter", _key - 2] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0x14): { ["mark"] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0x26): { ["lock"] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0x16): { ["unlock"] call comspec_atak_native_fnc_dronePredator; true };
            case (_key in [0x0D, 0x4E]): { ["zoom", 1.25] call comspec_atak_native_fnc_dronePredator; true };
            case (_key in [0x0C, 0x4A]): { ["zoom", 1 / 1.25] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0xCB): { ["steer", [-_step, 0]] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0xCD): { ["steer", [_step, 0]] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0xC8): { ["steer", [0, -_step]] call comspec_atak_native_fnc_dronePredator; true };
            case (_key isEqualTo 0xD0): { ["steer", [0, _step]] call comspec_atak_native_fnc_dronePredator; true };
            default { false };
        }
    };
    case "frame": {
        if (!_active) exitWith {};
        private _cam = _st getOrDefault ["cam", objNull];
        private _src = _st getOrDefault ["src", "DRONE"];
        private _d = missionNamespace getVariable ["COMSPEC_ATAK_Drone", objNull];
        // Quatre fois par seconde : la vue doit-elle se fermer ?
        if (diag_tickTime >= (_st getOrDefault ["nextGuard", 0])) then {
            _st set ["nextGuard", diag_tickTime + 0.25];
            private _why = switch (true) do {
                case (!alive player): { "joueur mort" };
                case (isNull _cam): { "caméra perdue" };
                case (!isNull (uiNamespace getVariable ["COMSPEC_ATAK_Display", displayNull])): { "téléphone ouvert" };
                case (isNull (findDisplay 46)): { "fenêtre de jeu fermée" };
                case (!isNull curatorCamera): { "caméra Zeus ouverte" };
                case (_src isEqualTo "DRONE" && {isNull _d || {!alive _d}}): { "drone perdu" };
                case (_src isEqualTo "DRONE" && {isNull (missionNamespace getVariable ["COMSPEC_ATAK_DroneCam", objNull])}): { "caméra du drone fermée" };
                case (_src isEqualTo "DRONE" && {(missionNamespace getVariable ["COMSPEC_ATAK_DroneDirectCam", objNull]) isNotEqualTo _cam}): { "vue directe reprise par l'app Drone" };
                case (_src isEqualTo "FREE" && {(missionNamespace getVariable ["comspec_atak_native_predator_source", 0]) isNotEqualTo 1}): { "vue fictive désactivée par le serveur" };
                default { "" };
            };
            if (_why isNotEqualTo "") then {
                ["INFO", "CAMERA", format ["PREDATOR : vue fermée (%1)", _why]] call comspec_atak_native_fnc_log;
                ["close", false] call comspec_atak_native_fnc_dronePredator;
                if (_why in ["drone perdu", "caméra du drone fermée"]) then { ["WARNING", "Vue Predator fermée : " + _why] call _say; };
            };
        };
        if !(_st getOrDefault ["active", false]) exitWith {};
        // Pose : celle de la nacelle (la boucle de fn_droneAction l'oriente chaque image) ; vue fictive : caméra libre.
        private _nc = missionNamespace getVariable ["COMSPEC_ATAK_DroneCam", objNull];
        private _free = _src isEqualTo "FREE";
        if (!_free && {isNull _nc}) exitWith {};
        if (_free) then {
            private _held = _st getOrDefault ["held", []];
            private _yaw = _st getOrDefault ["yaw", 0];
            private _pitch = _st getOrDefault ["pitch", -35];
            // Cible verrouillée : la caméra la regarde (reste à sa place) ; position de la dernière vue si elle est perdue.
            private _fk0 = _st getOrDefault ["follow", ""];
            if (_fk0 isNotEqualTo "") then {
                private _e0 = (missionNamespace getVariable ["COMSPEC_ATAK_Locks", createHashMap]) getOrDefault [_fk0, createHashMap];
                if ((count _e0) isEqualTo 0) then { _st set ["follow", ""]; ["INFO", "Cible libérée : la caméra reste en place"] call _say; } else {
                    private _o0 = _e0 get "obj";
                    private _tp = [_e0 get "pos", aimPos _o0] select ((_e0 get "state") isEqualTo "TRACK" && {!isNull _o0} && {alive _o0});
                    private _v0 = _tp vectorDiff (_st get "pos");
                    _yaw = ((_v0 select 0) atan2 (_v0 select 1) + 360) mod 360;
                    _pitch = asin (((_v0 select 2) / ((vectorMagnitude _v0) max 0.1)) max -1 min 1);
                    _st set ["yaw", _yaw];
                    _st set ["pitch", _pitch];
                };
            };
            private _dir = [(sin _yaw) * (cos _pitch), (cos _yaw) * (cos _pitch), sin _pitch];
            private _side = [cos _yaw, -(sin _yaw), 0];
            private _mv = [0, 0, 0];
            // Avant / arrière / côtés / monter / descendre : ZQSD ou WASD (positions physiques), Espace, C ; Maj : quatre fois plus vite.
            if (0x11 in _held) then { _mv = _mv vectorAdd _dir; };
            if (0x1F in _held) then { _mv = _mv vectorDiff _dir; };
            if (0x20 in _held) then { _mv = _mv vectorAdd _side; };
            if (0x1E in _held) then { _mv = _mv vectorDiff _side; };
            if (0x39 in _held) then { _mv = _mv vectorAdd [0, 0, 1]; };
            if (0x2E in _held) then { _mv = _mv vectorDiff [0, 0, 1]; };
            if (_mv isNotEqualTo [0, 0, 0]) then {
                private _spd = 40 * ([1, 4] select ((0x2A in _held) || {0x36 in _held})) * (diag_deltaTime min 0.1);
                private _np = (_st get "pos") vectorAdd ((vectorNormalized _mv) vectorMultiply _spd);
                // Reste à 3 km du joueur et à 5 m au moins du sol.
                if ((_np distance2D (getPosASL player)) > 3000) then { _np = _st get "pos"; };
                _np set [2, (_np select 2) max ((getTerrainHeightASL _np) + 5)];
                _st set ["pos", _np];
                if ((_st getOrDefault ["follow", ""]) isNotEqualTo "") then { _st set ["follow", ""]; };
            };
            _cam setPosASL (_st get "pos");
            _cam setVectorDirAndUp [_dir, vectorNormalized (_side vectorCrossProduct _dir)];
        } else {
            _cam setPosASL (getPosASLVisual _nc);
            _cam setVectorDirAndUp [vectorDirVisual _nc, vectorUpVisual _nc];
        };
        // Cible verrouillée : la nacelle la suit (CamTgt « LOCK:clé », fn_droneAction). Cible libérée par le réglage « Cible perdue »
        // (ou à la main) : la nacelle reste où elle était. Nacelle tournée à la main : le suivi s'arrête.
        private _fk = _st getOrDefault ["follow", ""];
        if (_fk isNotEqualTo "" && {!_free}) then {
            if ((count ((missionNamespace getVariable ["COMSPEC_ATAK_Locks", createHashMap]) getOrDefault [_fk, createHashMap])) isEqualTo 0) then {
                _st set ["follow", ""];
                ["gimbal", _st getOrDefault ["lastGimbal", [0, -37]]] call comspec_atak_native_fnc_droneAction;
                ["INFO", "Cible libérée : la caméra reste en place"] call _say;
            } else {
                if ((missionNamespace getVariable ["COMSPEC_ATAK_DroneCamTgt", ""]) isNotEqualTo format ["LOCK:%1", _fk]) then { _st set ["follow", ""]; } else {
                    if (diag_tickTime >= (_st getOrDefault ["nextGim", 0])) then {
                        _st set ["nextGim", diag_tickTime + 0.2];
                        _st set ["lastGimbal", ["gimbalGet"] call comspec_atak_native_fnc_droneAction];
                    };
                };
            };
        };
        // Zoom appliqué quand il change (position remise à jour avant le camCommit, sinon la caméra revient à son ancien point).
        if ((_st getOrDefault ["zoomApplied", 1]) isNotEqualTo (_st getOrDefault ["zoom", 1])) then {
            _st set ["zoomApplied", _st getOrDefault ["zoom", 1]];
            _cam camSetPos (ASLToAGL (getPosASL _cam));
            _cam camSetFov (0.7 / ((_st getOrDefault ["zoom", 1]) max 1));
            _cam camCommit 0;
            if (!_free) then {
                _cam setPosASL (getPosASLVisual _nc);
                _cam setVectorDirAndUp [vectorDirVisual _nc, vectorUpVisual _nc];
            } else {
                _cam setPosASL (_st get "pos");
            };
        };
        ["frame"] call comspec_atak_native_fnc_dronePredatorHud;
    };
    default { false };
};
