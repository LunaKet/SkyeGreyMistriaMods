#macro EMBR_PHOTOS_ADDTL_VERSION 2
#macro EMBR_PHOTOS_ADDTL_DEBUG false 

// Runtime state initialization.
function __embr_datephotos_addtl_runtime() {
    if (global[$ "__embr_datephotos_addtl"] == undefined) {
        global.__embr_datephotos_addtl = { 
            registered_hooks: undefined,
            date_history_proper: undefined,
            fool_polaroid_check: false,
            cfg: undefined
         };
    }
    return global.__embr_datephotos_addtl;
}

// Hook callback registration.
function embr_datephotos_addtl_register_callbacks() {
    var _rt = __embr_datephotos_addtl_runtime();
    if (_rt.registered_hooks != undefined) return;
    _rt.registered_hooks = true;        
    trace("__embr_datephotos_addtl runtime initialized")

    //date.begin (modify date history and run rest of date using vanilla code)
    try {
        mmapi_guard("date.begin", embr_datephotos_addtl_date_begin);
    } catch (_e) {
        mmapi_warn_rate_limited("embr_datephotos_addtl.callbacks", "embr_datephotos_addtl date.begin" + string(_e));
    }

    //items.give (rectify date history when photo is given)
    try {
        mmapi_filter("items.give", embr_datephotos_addtl_photo_given);
    } catch (_e) {
        mmapi_warn_rate_limited("embr_datephotos_addtl.callbacks", "embr_datephotos_addtl items.give" + string(_e));
    }

    //ui.item_node (display seasons)
    try {
        mmapi_filter("ui.item_node", embr_date_photos_seasons_icons_ui_node); // EVENT hook registration
    } catch (_e) {
        mmapi_warn_rate_limited("embr_date_photos_seasons_icons.callback", "embr_datephotos_addtl ui.item_node" + string(_e))
    }
}

//configuration
function embr_datephotos_addtl_config() {
    _rt = __embr_datephotos_addtl_runtime()
    if (_rt.cfg != undefined) return _rt.cfg;

    var _source = mmapi_config_read_valid("embr_date_photos", EMBR_PHOTOS_ADDTL_VERSION);

    _rt.cfg = {
        one_bath_photo:     mmapi_config_bool(_source, "one_bath_photo", true),
        photo_each_season:  mmapi_config_bool(_source, "photo_each_season", true),
        photo_each_date:    mmapi_config_bool(_source, "photo_each_date", false),
        show_seasons:       mmapi_config_bool(_source, "show_seasons", true)
    };

    mmapi_config_write("embr_datephotos_addtl", EMBR_PHOTOS_ADDTL_VERSION, {
        one_bath_photo:     _rt.cfg.one_bath_photo,
        photo_each_season:  _rt.cfg.photo_each_season,
        photo_each_date:    _rt.cfg.photo_each_date, 
        show_seasons:       _rt.cfg.show_seasons,
        __friendly_names:{
            one_bath_photo:     "Restrict To One Bath Photo (modifies Each Season/Date)",
            photo_each_season:  "Photo for Each Season",
            photo_each_date:    "Photo for Each Date (negates Each Season)", 
            show_seasons:       "Show Season in Photo Icon"
        }
    });


    if EMBR_PHOTOS_ADDTL_DEBUG{
        trace("__embr_datephotos_addtl_config vars: {}", _rt.cfg)

        var _date_data = embr_get_datephotos_datehistory_readable()
        var _date_history = _date_data._date_history
        var _date_photos = _date_data._date_photos 
        var trace_string = undefined

        trace("Date History - boot")
        for (var i = 0; i < array_length(_date_history); i++) {
            // trace_string = string("{0}: {1}", i, _date_history)
            trace("Date #{}: {}", i, _date_history[i]);
        }

        trace("Date Photos")
        for (var i = 0; i < array_length(_date_photos); i++) {
            // trace_string = string("{0}: {1}", i, _date_history)
            trace("Date #{}: {}", i,_date_photos[i]);
        }
    }

}

//helper function for debugging etc.
function embr_get_datephotos_datehistory_readable() {

    var _date_history = [];
    var _date_photos = [];
    for (var i = 0; i < array_length(ARI.date_history); i++) {
        array_push(_date_history, ARI.date_history[i]);
    }

    for (var i = 0; i < array_length(DATE_PHOTOS); i++) {
        var date_photo_i = DATE_PHOTOS[i]
        array_push(_date_photos, {
            timestamp: date_photo_i.timestamp,
            date: date_photo_i.date,
            npc: date_photo_i.npc
        });
    }

    return {
        _date_history: _date_history,
        _date_photos: _date_photos
    }
}

//date.begin hook. implements logic for receiving photo (hack into date_history)
function embr_datephotos_addtl_date_begin(_ctx) {
    if (_ctx == undefined ) return undefined;
    _rt = __embr_datephotos_addtl_runtime()


    _date = _ctx.date;
    _npc = _ctx.npc;
    _timestamp = CALENDAR.time;
    _current_season = get_seasons(_timestamp); // get_seasons(time) == Season.Summer
    
    //read out key variables
    if EMBR_PHOTOS_ADDTL_DEBUG {
        trace("_date, _npc, _timestamp, _current_season")
        trace("npc: {}", _ctx.npc)
        trace("_date, string: {}, {}", _date, date_to_string(_date))
        trace("Timestamp, season: {}, {}", _timestamp, _current_season)
    }

    //if the settings only want one bath photo, run vanilla
    if (_rt.cfg.one_bath_photo) {
        if (_date == Date.Bathhouse) {
            trace("one_bath_photo=true-->running vanilla function")
            return undefined
        }
    }

    // //exit if vanilla would give photo anyway
    var ari_has_photo_for_orig = ari_has_photo_for
    if (!ari_has_photo_for_orig(_npc, _date)) {
        trace("Photo would be given with vanilla function-->running vanilla function.")
        return undefined;
    }
    trace("Vanilla will not give photo, proceeding with further logic")

    if EMBR_PHOTOS_ADDTL_DEBUG {
        var _date_data = embr_get_datephotos_datehistory_readable()
        var _date_history = _date_data._date_history

        trace("Date History - just before date.run")
        for (var i = 0; i < array_length(_date_history); i++) {
            // trace_string = string("{0}: {1}", i, _date_history)
            trace("Date #{}", i)
            trace("{}", _date_history[i]);
        }
    }

    //seasonal check
    if (_rt.cfg.photo_each_season && !_rt.cfg.photo_each_date) {
        for (var i = 0; i < array_length(ARI.date_history); i++) {
            var _hist = ARI.date_history[i];
            if _hist.npc == _npc && _hist.date == _date && get_seasons(_hist.timestamp)==_current_season {
                trace("date already has photo for this season");
                return undefined;
            }   
        }
        _rt.fool_polaroid_check = true;
    }

    //all photos
    if _rt.cfg.photo_each_date {
        _rt.fool_polaroid_check = true;      
    }

    //just as it says (this later is an input for ari_has_photo_for())
    //tbh i could probably just delete the date list since I'm replacing it later
    if _rt.fool_polaroid_check {
        // var hacked_date_list = [];
        // for (var i = 0; i < array_length(ARI.date_history); i++) {
        //     var _hist = ARI.date_history[i];
        //     if (!(_hist.npc == npc && _hist.date == date)) {
        //         array_push(hacked_date_list, _hist);
        //     }
        _rt.date_history_proper = ARI.date_history  //store original data data
        ARI.date_history = [];
        _rt.fool_polaroid_check = false
    }

    //and finally, start the date
    return undefined
}

//items.give hook. restores date_history
function embr_datephotos_addtl_photo_given(_value, _ctx) {
    //only activate if date photo is about to be given
    // trace("items given callback")
    // trace("_value: {}", _value)
    if (_value == undefined || _value[$ "item"] == undefined) return undefined;

    //this is a cheap hook. after the date i'd pick up any forageable and check the date history
    if EMBR_PHOTOS_ADDTL_DEBUG {    
        trace("item_given defined: {}", _value.item)
        var _date_data = embr_get_datephotos_datehistory_readable()
        var _date_history = _date_data._date_history
        var _date_photos = _date_data._date_photos 

        trace("Date History - item given - any item")

        var n_dates = array_length(_date_history);
        if (n_dates > 2) {
            for (var i = array_length(_date_history)-3; i < array_length(_date_history); i++) {
                // trace_string = string("{0}: {1}", i, _date_history)
                trace("Date #{}: {}", i, _date_history[i]);
            }
        }
        if (n_dates < 2) {
            for (var i = 0; i < array_length(_date_history); i++) {
                // trace_string = string("{0}: {1}", i, _date_history)
                trace("Date #{}: {}", i, _date_history[i]);
            }
        }
    }

    if (_value.item.date_photo == undefined) return undefined;
    var _rt = __embr_datephotos_addtl_runtime();
      
    if EMBR_PHOTOS_ADDTL_DEBUG {
        trace("_value.item.date_photo: {}", _value.item.date_photo)
        var _date_data = embr_get_datephotos_datehistory_readable()
        var _date_history = _date_data._date_history
        var _date_photos = _date_data._date_photos 

        trace("Date History - right before photo given (before rectify)")
        for (var i = 0; i < array_length(_date_history); i++) {
            // trace_string = string("{0}: {1}", i, _date_history)
            trace("Date #{}: {}", i, _date_history[i]);
        }
    }

    if _rt.date_history_proper != undefined {
        ARI.date_history = _rt.date_history_proper;
        //the game adds a new date history immediately *after* giving the photo so i don't need to push it here
        _rt.date_history_proper = undefined
    }

}

// ui.item_node hook. displays seasons on photo icons
function embr_date_photos_seasons_icons_ui_node(_value, _ctx) {
    //only pass if it's an inventory item
    if (_value == undefined || _value[$ "item"] == undefined ) return; 

    //free the sub_icon_2 if the icon changes
    if struct_exists(_value.node, "sub_icon_2") {
        ANCHOR.free_node(_value.node.sub_icon_2)
        struct_remove(_value.node, "sub_icon_2")
    }

    if (_value.item.date_photo == undefined) return;

    var _rt = __embr_datephotos_addtl_runtime();
    if (!_rt.cfg.show_seasons) return;

    //Note to self: the game is returning every node twice with the above filters.
    //the first time sub_icon seems to be a default sprite and the second time it's the correct chibi. idk how to filter it

    var _LiveItem = _value.item;
    var _date_photo = _LiveItem.date_photo;
    var _node = _value.node

    if (EMBR_PHOTOS_ADDTL_DEBUG) {
        trace("_LiveItem, _date_photo: {}, {}", _LiveItem, _date_photo);
        trace("node, node.sub_icon: {}, {}", _node, _node.sub_icon);
        trace("item.get_ui_sub_icon(): {}", _LiveItem.get_ui_sub_icon());
        trace("running extra icon code now")
    }

    var current_season = get_seasons(DATE_PHOTOS[_date_photo].timestamp);
    var current_season_str = "";

    if (current_season == Season.Spring) current_season_str = "spring";
    else if (current_season == Season.Summer) current_season_str = "summer";
    else if (current_season == Season.Fall) current_season_str = "fall";
    else if (current_season == Season.Winter) current_season_str = "winter";
    else return; //just exit out if this doesn't work

    if (EMBR_PHOTOS_ADDTL_DEBUG) {
        trace("date photo, current season, current season str: {}, {}, {}", _date_photo, current_season, current_season_str)
    }

    _node.sub_icon_2 = ANCHOR.sprite(_node)
        .set_align(Align.RightIn, Align.TopIn)
        .set_z(0)
        .set_xy(1,-1)

    var sub_icon_2 = try_string_to_asset("spr_ui_journal_inventory_season_" + current_season_str + "_icon");//_LiveItem.get_ui_sub_icon();
    if sub_icon_2 == undefined {
        _node.sub_icon_2.disable();
        // trace("sub_icon_2 undefined")
    } else {
        _node.sub_icon_2.enable();
        _node.sub_icon_2.set_sprite(sub_icon_2);
        // trace("sub_icon_2 set: {}", sub_icon_2)
    }

    return;
}

// MMAPI mod declaration and hook registration.
mmapi_mod_declare("embr_datephotos_addtl", "1.0.0");
embr_datephotos_addtl_register_callbacks();
mmapi_register(embr_datephotos_addtl_config);