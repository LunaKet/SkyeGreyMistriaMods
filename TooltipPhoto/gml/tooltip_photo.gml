// My First Mod
#macro EMBR_TT_DEBUG global.__ember_tt_debug
EMBR_TT_DEBUG = false

// Runtime state initialization.
function __embr_ttphoto_runtime() {
    if (global[$ "__embr_ttphoto"] == undefined) {
        global.__embr_ttphoto = { 
            registered_hooks: undefined,
            config: undefined,
            last_photo_id: undefined, // used to limit re-animation of photo immediately after viewing
        };
    }
    return global.__embr_ttphoto;
}

// Hook callback registration.
function embr_ttphoto_register_callbacks() {
    var _rt = __embr_ttphoto_runtime();
    if (_rt.registered_hooks != undefined) return;
    _rt.registered_hooks = true;

  try {
    mmapi_filter("item.display_description", embr_ttphoto_on_desc);
  } 
  catch (_e) {
    mmapi_warn_rate_limited("embr_ttphoto.callbacks", "embr_ttphoto", "failed to register item.display_description: " + string(_e));
  }

}

// Hook callback.
function embr_ttphoto_on_desc(_desc, _ctx) {

if (EMBR_TT_DEBUG) {
  trace("filter hook on_desc activated")
}

//from LiveItem.gml
try {
      //defensively make sure that _ctx return an inventory item
      if (_ctx == undefined || _ctx[$ "item"] == undefined) {
        return undefined;
      }      
      var _rt = __embr_ttphoto_runtime();
      
      //we are only concerned about the date photos, which are defined with an integer
      if _ctx.item.date_photo == undefined { //meaning any inventory that's not a photo
        _rt.last_photo_id = -1 //"reset" so player can view photo again
        return undefined;
      }
      var _date_photo = _ctx.item.date_photo;

      if (EMBR_TT_DEBUG) {
        trace("_ctx defined");
        trace("ctx_item.date_photo: " + string(_date_photo));
        trace("start of function _rt.last_photo_id: " + string(_rt.last_photo_id));
      }

      // holdovers from testing
      // var _item = _ctx.item;
      // var _item_id_str = format("{ItemId}", _ctx.item.item_id);
      // trace("ctx, date_photo, item_id and formatted item_id")
      // trace(_ctx) //_ctx = LiveItem(DatePhoto<adeline>)
      // trace(_date_photo)
      // trace(_ctx.item.item_id)
      // trace(_item_id_str)


      if (_rt.last_photo_id == _date_photo) {
        if (EMBR_TT_DEBUG) {
          trace("date photo is same as last time, do not re-animate")
        }
        return undefined //do not re-animate and exit
      }
      _rt.last_photo_id = _date_photo //define for next interaction
      
      try {
        spawn_date_photo(_date_photo);
      } catch (_e) {
          mmapi_warn_rate_limited("embr_ttphoto.on_description", "embr_ttphoto", "spawn_date_photo failed: " + string(_e));
      }
      
  } catch (_e) {
    mmapi_warn_rate_limited("embr_ttphoto.on_description", "embr_ttphoto", "on_description failed: " + string(_e));
  }

  return undefined;
}

// MMAPI mod declaration and hook registration.
mmapi_mod_declare("embr_ttphoto", "0.0.1");
embr_ttphoto_register_callbacks();