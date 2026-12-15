// Storage Shed
// Lets wallpaper and flooring be used inside the storage shed, and puts the
// chosen ones back every time you walk in - the same way the house rooms work.
// The game normally only allows this in the house, and treating the shed as
// part of the house would break other house-only code, so we handle just
// these two things here.

// 1. All mod state in one global, created on first use.
function __embr_expanded_house_runtime() {
    if (global[$ "__embr_expanded_house"] == undefined) {
        global.__embr_expanded_house = { 
            registered_hooks: undefined,
            custom_locations: [
               "player_home_lower_central_embr", 
               "player_home_lower_west_embr",
               "player_home_lower_east_embr"
            ]
        };
    }
    return global.__embr_expanded_house;
}

function embr_expanded_house_is_here() {
    var _rt = __embr_expanded_house_runtime();
    for (var i = 0; i < array_length(_rt.custom_locations); i++) { 
        _loc = _rt.custom_locations[i];
        if (location_id_to_string(CURRENT_LOCATION_ID) == _loc){
            return _loc;
        }
    }
    return undefined;
}

// The game keeps wallpaper/flooring per location in DECOR and saves every
// entry it holds, so adding one for the shed is all it takes to persist it.
function embr_expanded_house_seed_decor() {
    var _rt = __embr_expanded_house_runtime();
    for (var i = 0; i < array_length(_rt.custom_locations); i++) { 
        _loc = _rt.custom_locations[i];

        if (DECOR.wallpapers[$ _loc] == undefined) {
            DECOR.wallpapers[$ _loc] = {
                wallpaper: "default_v1",
                door_mold_sprite: spr_carpenter_house_f2_doorway2_spring,
                infusion: undefined,
            };
        }

        if (DECOR.floorings[$ _loc] == undefined) {
        DECOR.floorings[$ _loc] = {
            flooring: "default_v1",
            infusion: undefined,
            };
        }
    }
}

// 2.   Allow furniture in rooms, programatically (as opposed to the fiddle file like in crys' furniture anywhere)
//      An item qualifies if the game already allows it in the house (minus stairs).
//      This only ever ADDS the shed; it never rewrites a list, so every other
//      location keeps exactly the rules it had.

function embr_expanded_house_title_entered() {
    if (NODE_PROTOTYPES == undefined) return;
    trace("embr_expanded_house_title_entered, node prototypes defined")

    var _rt = __embr_expanded_house_runtime();
    for (var loc_id = 0, loc_n = array_length(_rt.custom_locations); loc_id < loc_n; loc_id++) {
        var _room_id = try_string_to_location_id(_rt.custom_locations[loc_id]);
        trace("_loc: {} {}", _rt.custom_locations[loc_id], _room_id)
        if (_room_id == undefined) return;
        trace("embr_expanded_house_title_entered, _loc defined")
        for (var i = 0, n = array_length(NODE_PROTOTYPES); i < n; i++) {
            embr_expanded_house_allow_proto(NODE_PROTOTYPES[i], _room_id);
        }
    }
}

function embr_expanded_house_allow_proto(_proto, _room) {
    if (!is_struct(_proto)) return false;
    var _locs = _proto[$ "placeable_locations"];
    if (!is_array(_locs)) return false; //if proto has an array of allowable placements
    if (array_contains(_locs, _room)) return true; //return true if we've already done this
    if (_proto[$ "house_stairs"] != undefined) return false; //do not allow stairs

    //find all in-game location ids for the house's rooms
    var _house = embr_expanded_house_ids("ids_house", ["player_home", "player_home_west", "player_home_east",
        "player_home_upper_central", "player_home_upper_west", "player_home_upper_east"]);

    //if a prototype contains a placeable location (e.g. "player_home") add my custom locations to it as well
    if (embr_expanded_house_has_any(_locs, _house)) {
        array_push(_locs, _room);
        trace(_locs)
        return true;
    }
    return false;
}

//helper function. mass-converts strings to location ids
function embr_expanded_house_ids(_key, _names) {
    var _rt = __embr_expanded_house_runtime();
    if (_rt[$ _key] == undefined) {
        var _ids = [];
        for (var i = 0; i < array_length(_names); i++) {
            var _id = try_string_to_location_id(_names[i]);
            if (_id != undefined) array_push(_ids, _id);
        }
        _rt[$ _key] = _ids;
    }
    return _rt[$ _key];
}

//if a prototype contains a placeable location (e.g. "player_home") add my custom locations to it as well
function embr_expanded_house_has_any(_locs, _ids) {
    for (var i = 0; i < array_length(_ids); i++) {
        if (array_contains(_locs, _ids[i])) return true;
    }
    return false;
}


// 3. Changing rooms: make sure furniture is allowed, then (in the shed)
//    re-apply its saved wallpaper and flooring.
function embr_expanded_house_room_changed(_ctx) {
    embr_expanded_house_seed_decor();

    _loc = embr_expanded_house_is_here();
    if ( _loc == undefined) return;
    trace("embr_expanded_house_room_changed")
    
    // embr_expanded_house_allow_furniture(_loc);
    embr_expanded_house_seed_decor();
    var _wp = DECOR.wallpapers[$ _loc];
    var _fl = DECOR.floorings[$ _loc];
    DECOR.apply_wallpaper(_wp.wallpaper, _wp.door_mold_sprite, false, _wp.infusion);
    DECOR.apply_flooring(_fl.flooring, false, _fl.infusion);
}

// // 4. Beds are blocked in the shed (see below). Using wallpaper/flooring in the shed: start the same hold-to-use action
// //    the house uses (which applies it, returns the old one, and uses up the
// //    item), then stop the game's own house-only check from refusing it.
// function embr_expanded_house_use_guard(_item) {
//     if (!embr_expanded_house_is_here()) return undefined;
//     var _use = _item.prototype.use;

//     // No beds in the shed. Sleeping somewhere that isn't part of the house
//     // saves your position inside the shed, which the game can't load back if
//     // the mod is ever removed. Beds already in a shed can still be picked up.
//     if (_use == ItemUse.PlaceObject) {
//         var _obj = _item.prototype[$ "object"];
//         if (_obj != undefined) {
//             var _proto = NODE_PROTOTYPES[_obj];
//             if (is_struct(_proto) && _proto[$ "bed_kind"] != undefined) {
//                 return false;
//             }
//             // Last-second re-check, in case another mod rebuilt this item's list.
//             var _shed = try_string_to_location_id(EMBR_BASEMENT_NORTH);
//             if (_shed != undefined) embr_expanded_house_allow_proto(_proto, _shed);
//         }
//         return undefined;
//     }

//     if (_use != ItemUse.Wallpaper && _use != ItemUse.Flooring) return undefined;

//     // Only the normal "use the item in your hand" path.
//     var _held = ARI.held_item();
//     if (_held == undefined || _held.item_id != _item.item_id) return undefined;

//     embr_expanded_house_seed_decor();
//     var _bb = obj_ari.fsm.blackboard;
//     _bb.set("target_pos", obj_ari.cell_select.clone());
//     _bb.set("execute_instantly", false);
//     _bb.set("live_item", _item);
//     _bb.set("remove_item_at", ARI.held_item_index);
//     obj_ari.fsm.change_state(PlayerState.HoldToUse);
//     return false;
// }

// 5. Register once.
function embr_expanded_house_register_callbacks() {
    var _rt = __embr_expanded_house_runtime();
    if (_rt.registered_hooks != undefined) return;
    _rt.registered_hooks = true;

    mmapi_on("game.room_changed", embr_expanded_house_room_changed);
    mmapi_on("game.title_entered", embr_expanded_house_title_entered);
    // mmapi_guard("items.use_guard", embr_expanded_house_use_guard);
    // embr_expanded_house_move_register(); // StorageShedMove.gml: "Move" on the shed's sign
}

// 6. Boot.
mmapi_mod_declare("embr_expanded_house", "0.5");
embr_expanded_house_register_callbacks();
