#macro EMBR_AUTOCOLLECT_ANIMAL_DEBUG false
#macro EMBR_AUTOCOLLECT_ANIMAL_VERSION 1

// Runtime state initialization.
function __embr_autocollect_animal_runtime() {
    if (global[$ "__embr_autocollect_animal"] == undefined) {
        global.__embr_autocollect_animal = { 
            registered_hooks:   undefined,
            cfg:                undefined
        };
    }
    return global.__embr_autocollect_animal;
    trace("embr_autocollect_animal initialized")
}

// Hook callback registration.
function embr_autocollect_animal_register_callbacks() {
    var _rt = __embr_autocollect_animal_runtime();
    if (_rt.registered_hooks != undefined) return;
    _rt.registered_hooks = true;

    //runs once a day after stable.on_new_day() drops animal products
    try {
        mmapi_on("game.new_day", embr_autocollect_animal_newday); // EVENT hook registration
    } catch (e_) {
        mmapi_warn_rate_limited("ember_autocollect_animal_new_day" + string(e_));
    }
    trace("embr_autocollect_animal register")

}

function embr_autocollect_animal_config() {
    _rt = __embr_autocollect_animal_runtime()
    if (_rt.cfg != undefined) return _rt.cfg;

    var _source = mmapi_config_read_valid("embr_autocollect_animal", EMBR_AUTOCOLLECT_ANIMAL_VERSION);

    _rt.cfg = {
        send_to_chest:     mmapi_config_bool(_source, "send_to_chest", true),
        send_to_shipping:  mmapi_config_bool(_source, "send_to_shipping", false)
    };

    mmapi_config_write("embr_autocollect_animal", EMBR_AUTOCOLLECT_ANIMAL_VERSION, {
        send_to_chest:     _rt.cfg.send_to_chest,
        send_to_shipping:  _rt.cfg.send_to_shipping,
        __friendly_names:{
            send_to_chest:     "Send to permananent barn/coop chest",
            send_to_shipping:  "Send to shipping bin"
        }
    });
}

function embr_autocollect_animal_newday(_ctx) {
    if EMBR_AUTOCOLLECT_ANIMAL_DEBUG {
        trace("embr_autocollect_animal_drops running");
    }
    _rt = __embr_autocollect_animal_runtime();

    if (!_rt.cfg.send_to_chest && !_rt.cfg.send_to_shipping) return;

    if EMBR_AUTOCOLLECT_ANIMAL_DEBUG {
        trace("Dynamic Grids, listing object_id and try_string_to_object_id")
        trace("DYNAMIC_GRIDS.count(): {}", DYNAMIC_GRIDS.count());
    }

    for (var i = 0, c = DYNAMIC_GRIDS.count(); i < c; i++) {
        // only interested in valid grids with lost items
        var grid = DYNAMIC_GRIDS.get(i)
        if (grid == undefined || grid.lost_items.is_empty()) continue;

        //only interested in stables
        if (grid.location_id == LocationId.SmallBarn
            || grid.location_id == LocationId.SmallCoop
            || grid.location_id == LocationId.MediumBarn
            || grid.location_id == LocationId.MediumCoop
            || grid.location_id == LocationId.LargeBarn
            || grid.location_id == LocationId.LargeCoop
            || grid.location_id == LocationId.LargeBarnGold
            || grid.location_id == LocationId.LargeCoopGold)
        {
            if EMBR_AUTOCOLLECT_ANIMAL_DEBUG {
                var location = location_id_to_string(grid.location_id);
                trace("grid #{}, location {},  lost items: {}", i, location, grid.lost_items);
            }

            var target_stable_chest = undefined;
            var found_target_stable_chest = false;

            for (var j = 0, cg=grid.node_len; j < cg; j++) {
                grid_node = grid.node_object_id[j];
                // trace("grid node #{}: {}", j, grid_node)
                if (grid_node == undefined) continue;

                var object_string = object_id_to_string(grid_node);
                var object_category = object_category_to_string(object_id_to_object_category(grid_node));
                var node_parent = grid.node_parent[j];

                if (node_parent.prototype.interaction_chest == undefined) continue;
                // if (node_parent.prototype.interaction_chest.shipping_bin == true) continue;

                if _rt.cfg.send_to_chest {
                    if (object_string=="stable_storage_chest_gold" || object_string=="stable_storage_chest") {
                        target_stable_chest = node_parent;
                        found_target_stable_chest = true;
                        // trace("inside loop end, found target chest")
                        break; //use first available storage node that matches conditions
                    }
                } else if _rt.cfg.send_to_shipping {
                    if (object_string=="starter_shipping_box") {
                        target_stable_chest = node_parent;
                        found_target_stable_chest = true; 
                        break;                      
                    }
                    // trace("{}, {}, {}", grid_node, object_string, object_category);
                    // // trace("Found target stable chest, outside loop: {}", found_target_stable_chest)   
                }
            }

            if EMBR_AUTOCOLLECT_ANIMAL_DEBUG {
                trace("{}, {}, {}", grid_node, object_string, object_category);
                trace("Found target stable chest, outside loop: {}", found_target_stable_chest)                
            }

            try {
                embr_autocollect_animal_add_to_chest(grid, target_stable_chest)
            } catch (e_) {
                mmapi_warn_rate_limited("failed to push items" + string(e_));
            }
        }
    }
}

function embr_autocollect_animal_add_to_chest(grid, target_chest) {
    for (var k = 0, c = grid.lost_items.count(); k < c; k++) {
        var item = grid.lost_items.get(k).items.first();
        var count = grid.lost_items.get(k).items.count();
        if target_chest.inventory.can_add(item, count) {
            target_chest.inventory.add(item, count);
            grid.lost_items.remove(k);
            k -= 1;
            c -= 1;
        } else {
            mmapi_warn_rate_limited("target stable chest is full and cannot add more inventory")
        }
    }
}


// MMAPI mod declaration and hook registration.
mmapi_mod_declare("embr_autocollect_animal", "1.0");
embr_autocollect_animal_register_callbacks();
mmapi_register(embr_autocollect_animal_config);