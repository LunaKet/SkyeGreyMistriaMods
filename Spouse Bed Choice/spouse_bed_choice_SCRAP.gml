

//NpcsDatabase.gml
function npcs_on_new_day(expect_early=false) {
    for (var i = 0; i < NpcId.LEN; i++) {
        if DEBUG_TOOLS && !NPC_WHITELIST[i] {
            continue;
        }

        var npc = NPCS[i];

        //
        npc.times_spoken_today = 0;
        npc.gift_flag = true;
        npc.set_animation("idle");
        npc.activity_handler.reset();
        npc.simulated_distance_traveled = 0;

        npc.wardrobe.set_outfit(npc.prototype.get_suitable_outfit_key(npc.wardrobe, CALENDAR.time));
        interrupt_npc(npc);

        //

        var schedule_end = T2R.schedule_end(i, expect_early);
        for (var k = 0, c = array_length(schedule_end.on_arrival_actions); k < c; k++) {
            process_t2_action(schedule_end.on_arrival_actions[k], i);
        }
        for (var k = 0, c = array_length(schedule_end.on_departure_actions); k < c; k++) {
            process_t2_action(schedule_end.on_departure_actions[k], i);
        }

        //
        var new_schedule_name = undefined;
        if npc.is_roommate() {
            if CALENDAR.day_type() == Day.Friday {
                new_schedule_name = "Schedules/roommate_schedule_friday";
            } else if todays_festival() != undefined {
                new_schedule_name = "Schedules/roommate_schedule_festival";
            } else {
                new_schedule_name = "Schedules/roommate_schedule";
            }
        } else {
            new_schedule_name = T2R.request_schedule(i);
        }
        var schedule_selected = T2R.schedule_start(i, new_schedule_name);

        //
        npc.location_position = trellis_point_location_position(schedule_selected.point);
        for (var k = 0, c = array_length(schedule_selected.actions); k < c; k++) {
            process_t2_action(schedule_selected.actions[k], i);
        }

        if npc.is_roommate() {
            roommate_to_sleep(npc);
            if npc.is_spouse() {
                npc.brain_dead = false;
            }
        }

        //
        T2R.write(format("is_{NpcId}_birthday", i), npc.is_birthday());
    }
}


//NpcUtils.gml
function roommate_to_sleep(npc) {
    npc.talk_flag = false;

    if npc.is_spouse() {
        npc.location_position = spouse_wake_position();
    } else {
        npc.location_position = roommate_home_position();
    }

    if npc.is_spouse() {
        npc.set_animation("sleep");
        npc.set_cardinality(Cardinal.West);
        return;
    }

    //
    var animation = undefined;
    switch npc.id {
        case NpcId.Dozy:
            animation = choose("sleep_1", "sleep_2");
            break;
        case NpcId.Henrietta:
            animation = "sleep";
            break;
        default: impossible("Unexpected NpcId: {NpcId}", npc.id);
    }
    npc.set_animation(animation);
}

function spouse_wake_position() {
    var p_bed = player_bed();

    if p_bed != undefined {
        var node = GRIDS[p_bed.location_id].node_parent[p_bed.ni];
        var offset = bed_sleep_offset(node.object_id, true);
        return new LocationPosition(
            p_bed.location_id,
            Vec2(node.top_left_x * 8 + offset.x, node.top_left_y * 8 + offset.y),
        );
    }

    warn("Couldn't find any bed for spouse! Using a random position...");
    return new LocationPosition(
        LocationId.PlayerHome,
        player_home_random_position(LocationId.PlayerHome),
    );
}

function roommate_home_position(npc) {
    var player_wake = player_wake_position();
    return LocationPosition(
        player_wake.location_id,
        player_home_random_position(player_wake.location_id),
    );
}


//AriUtils.gml
function player_wake_position() {
    var bed = player_bed();

    if bed != undefined {
        var node = GRIDS[bed.location_id].node_parent[bed.ni];
        var offset = bed_sleep_offset(node.object_id);
        return new LocationPosition(
            bed.location_id,
            Vec2(node.top_left_x * 8 + offset.x, node.top_left_y * 8 + offset.y),
        );
    } else {
        warn("Couldn't find any bed for Ari! Using a safe position...");
        return new LocationPosition(
            LocationId.PlayerHome,
            player_home_safe_position(LocationId.PlayerHome),
        );
    }
}

function player_bed() {
    if ARI.last_bed_used == undefined
        || GRIDS[ARI.last_bed_used.location_id].node_parent[ARI.last_bed_used.ni] == undefined
    {
        warn("Couldn't find Ari's last used bed! Finding a different one...");
        return all_player_beds().first();
    } else {
        return ARI.last_bed_used;
    }
}


//Interact.gml
if node.prototype.bed_kind != undefined {
    if is_home_location(CURRENT_LOCATION_ID) {
        var popup = popup_creator("misc_local/bed", "misc_local/go_to_sleep");
        popup.create_button("misc_local/cancel");
        popup.create_button("misc_local/sleep", function(node) {
            if TAXI.is_traveling() {
                return;
            }

            if CLOCK.time >= hours(25) + minutes(50) {
                T2R.write("slept_last_minute", true);
            }

            ARI.last_bed_used = {
                location_id: CURRENT_LOCATION_ID,
                ni: GRID.node_index_for_cell(node.top_left_x, node.top_left_y),
            };

            var spouse = undefined;
            with par_NPC {
                if !self.me.is_spouse() {
                    continue;
                }
                spouse = npc_id_to_string(self.npc_id);
                break;
            }

            MIST.blackboard.insert("spouse", spouse);
            MIST.blackboard.insert("spouse_is_present", spouse != undefined);
            MIST.request_scene("sleep");

        }, [node]);
        popup.spawn();
    } else {
        var p = popup_creator("misc_local/cannot_sleep_outside_home", "misc_local/cannot_sleep_outside_home_data");
        p.create_button("misc_local/close");
        p.spawn();
    }
}


//ARI.last_bed_used could be used to hack spouse bed positions.
//depends when it's set
//all_player_beds().first()

