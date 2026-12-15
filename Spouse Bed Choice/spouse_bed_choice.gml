//settings will just be macros for now
#macro EMBR_BED_CHOICE_WPARTNER false
#macro EMBR_BED_CHOICE_NOPARTNER true




function embr_spouse_wake_position_bed_choice() {
   //this spouse always sleeps with ARI
    if EMBR_BED_CHOICE_WPARTNER {
        var p_bed = player_bed();

        if p_bed != undefined {
            var node = GRIDS[p_bed.location_id].node_parent[p_bed.ni];
            var offset = bed_sleep_offset(node.object_id, true);
            return new LocationPosition(
                p_bed.location_id,
                Vec2(node.top_left_x * 8 + offset.x, node.top_left_y * 8 + offset.y),
            );
        }
   }

   //this spouse always sleeps in any other bed
   if EMBR_BED_CHOICE_NOPARTNER {
        var p_bed = player_bed();

        if p_bed != undefined {
            var node = GRIDS[p_bed.location_id].node_parent[p_bed.ni];
            var offset = bed_sleep_offset(node.object_id, true);
            return new LocationPosition(
                p_bed.location_id,
                Vec2(node.top_left_x * 8 + offset.x, node.top_left_y * 8 + offset.y),
            );
        }
   }



    warn("Couldn't find any bed for spouse! Using a random position...");
    return new LocationPosition(
        LocationId.PlayerHome,
        player_home_random_position(LocationId.PlayerHome),
    );
}